import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plymint/rate_file.dart';
import 'package:plymint/rates.dart';
import 'package:plymint/measure.dart';
import 'package:plymint/planner.dart';

Uint8List data(String s) => Uint8List.fromList(utf8.encode(s));
void main() {
  test('English voice, feet and inches, draft and validation', () {
    const raw =
        'Two doors six feet by two feet and four shelves twenty-four by twelve inches';
    final result = calculate(
      const Job(raw, Stock(price: 350000, fee: 5000), labor: 50000),
    );
    expect(result.total, 800000);
    expect(
      result.message(false, english: true),
      contains('Estimated total · Rs 8,000'),
    );
    expect(result.message(false, english: true), isNot(contains('Mazdoori')));
    expect(
      () => parse('Three doors by five'),
      throwsA(
        isA<Problem>().having((e) => e.english, 'message', contains('Line 1')),
      ),
    );
  });
  test(
    'Excel inline text, blank columns, first tab order and cached formulas',
    () {
      Uint8List excel(String price) {
        final book = Archive();
        void part(String name, String xml) {
          final bytes = data(xml);
          book.addFile(ArchiveFile(name, bytes.length, bytes));
        }

        part('xl/workbook.xml', '''
        <workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <sheets><sheet name="Wood" r:id="rId2"/><sheet name="Extras" r:id="rId1"/></sheets>
        </workbook>''');
        part('xl/_rels/workbook.xml.rels', '''
        <Relationships>
        <Relationship Id="rId1" Target="worksheets/sheet1.xml"/>
        <Relationship Id="rId2" Target="/xl/worksheets/sheet2.xml"/>
        </Relationships>''');
        part('xl/worksheets/sheet1.xml', '<worksheet/>');
        part('xl/worksheets/sheet2.xml', '''
        <worksheet><sheetData>
        <row r="1">
          <c r="A1" t="inlineStr"><is><t>Material</t></is></c>
          <c r="C1" t="inlineStr"><is><t>Rate_per_sqft</t></is></c>
        </row>
        <row r="4">
          <c r="A4" t="inlineStr"><is><t>Plywood</t></is></c>
          <c r="C4" t="n">$price</c>
        </row>
        </sheetData></worksheet>''');
        return Uint8List.fromList(ZipEncoder().encode(book)!);
      }

      final row = importRates(excel('<v>100</v>')).single;
      expect(row.stock.material, 'Plywood');
      expect(row.stock.price, 320000);
      expect(row.defaultDimensions, isTrue);
      expect(
        () => importRates(excel('<f>200+100</f><v>100</v>')),
        throwsA(same(invalidFile)),
      );
    },
  );
  for (final type in ['xlsx', 'csv']) {
    test(
      'Real $type template matches job estimates and compares every stock',
      () {
        final bytes = File('samples/Plymint-rates.$type').readAsBytesSync();
        final rates = importRates(bytes);
        expect(rates.length, 3);
        expect(rates.first.stock.price, 350000);
        expect(rates.first.stock.kerf, 3 * mm);
        final report = previewRates((
          bytes: bytes,
          raw: demoEn,
          rotate: false,
          labour: '500',
        ));
        expect(report.options.map((o) => o.total), [550000, 690000, 800000]);
        expect(report.options.first.sheets, 1);
        expect(report.options.last.cuts, 10);
        expect(report.options.first.row.stock.l, 10 * foot);
      },
    );
  }
  test(
    'PKR, comma quotes, aliases, Urdu, trim, square foot and metric dimensions',
    () {
      var r = importRates(
        data('Name,Rate,Size,Cut rate\n"MDF, 18 mm","Rs 3,500.50",8x4,25'),
      ).single;
      expect(r.stock.material, 'MDF, 18 mm');
      expect(r.stock.price, 350050);
      expect(r.stock.fee, 2500);
      r = importRates(data('میٹریل;قیمت;لمبائی;چوڑائی\nپلائی;۳۵۰۰;۸;۴')).single;
      expect(r.stock.price, 350000);
      r = importRates(
        data(
          'Product,Rate per sq ft,Length_in,Width_in,Thickness_mm,Trim_mm\nBirch,110.50,96,48,18,4',
        ),
      ).single;
      expect(r.stock.price, 353600);
      expect(r.stock.material, 'Birch 18 mm');
      expect(r.stock.trim, 4 * mm);
      r = importRates(
        data('Material\tPrice\tLength_mm\tWidth_mm\nMDF\t4500\t2440\t1220'),
      ).single;
      expect(r.stock.l, 2440 * mm);
      expect(r.stock.w, 1220 * mm);
      expect(
        importRates(data('Item,Rate\nPlywood,100')).single.defaultDimensions,
        true,
      );
    },
  );
  test(
    'Infeasible stock stays unquoted. Invalid input does not hide an import',
    () {
      final file = data('Name,Size,Rate\nSmall,3x2,10\nLarge,8x4,3500');
      final options = previewRates((
        bytes: file,
        raw: demoUr,
        rotate: false,
        labour: '',
      )).options;
      expect(options.first.total, 700000);
      expect(options.last.total, isNull);
      expect(options.last.issue, isA<Problem>());
      final bad = previewRates((
        bytes: file,
        raw: 'incomplete',
        rotate: false,
        labour: '',
      ));
      expect(bad.jobError, isA<Problem>());
      expect(bad.options.first.total, isNull);
    },
  );
  test('No silent recalculation from malformed or ambiguous sheets', () {
    for (final bad in [
      '',
      'Material,Rate',
      'Name,Price\nPlywood,-50',
      'Name,Rate\nMDF,0',
      'Name,Rate\nMDF,3500\nmdf,5000',
      'Name,Rate\nMDF,=1+2',
      'Name,Rate\nMDF,3,500',
      'Name,Price,Rate_per_sqft\nMDF,3500,100',
      'Name,Rate,Length_ft\nMDF,90,8',
      'Name,Rate\n"MDF,4500',
      'Name,Size,Rate\nMDF,5 x 0,250',
      'Name,Rate\n${List.generate(51, (i) => "Sheet $i,100").join("\n")}',
    ]) {
      expect(
        () => importRates(data(bad)),
        throwsA(isA<Problem>()),
        reason: bad,
      );
    }
    expect(() => importRates(Uint8List(2097153)), throwsA(isA<Problem>()));
  });
  test(
    'Merge leaves existing data unchanged until commit and enforces capacity',
    () {
      final rows = previewRates((
        bytes: data(templateCsv),
        raw: '',
        rotate: false,
        labour: '',
      )).options;
      final before = {
        rows.first.row.name: const Stock(price: 100),
        'Other': const Stock(price: 350),
      };
      final merged = mergeRates(before, rows);
      expect(merged.length, 4);
      expect(merged[rows.first.row.name]!.price, 350000);
      expect(before[rows.first.row.name]!.price, 100);
      expect(
        () => mergeRates({
          for (var i = 0; i < 50; i++) 'Old $i': const Stock(),
        }, rows),
        throwsA(isA<Problem>()),
      );
    },
  );
}
