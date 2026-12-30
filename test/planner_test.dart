import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:plymint/measure.dart';
import 'package:plymint/planner.dart';

void main() {
  const stock = Stock(price: 350000, fee: 5000);
  test('Pakistan sample and Urdu voice transcripts', () {
    for (final line in [
      demo,
      demoUr,
      'Do darwaze, chhe foot by do foot\n4 shelf, 24x12 inch',
      'دو دروازے، چھ فٹ بائی دو فٹ اور چار شیلف چوبیس بائی بارہ انچ',
      'دو دروازے چھ فٹ بائی دو فٹ اور چار شیلف چوبیس بائی بارہ انچ',
      'دو دروازے 6 فٹ بائے 2 فٹ، 4 شیلف 24 انچ بائی 12 انچ',
      'do darwaze 6ftx2ft aur char shelf 24x12in',
      '6 x 2 foot ke 2 darwaze; 4 shelf 24 x 12 inch',
      '2 door 6 ft x 24 inch\n4 shelf 609.6 x 304.8 mm',
    ]) {
      final plan = calculate(Job(line, stock, labor: 50000));
      expect(plan.sheets.length, 2);
      expect(plan.cuts, 10);
      expect(plan.total, 800000);
      expect(plan.quantity, 6);
      expect(plan.message(true), contains('Rs 8,000'));
      expect(plan.message(false), contains('Kul andaza'));
      final bigger = calculate(
        plan.job.change(
          const Stock(l: 10 * foot, w: 5 * foot, price: 460000, fee: 5000),
        ),
      );
      expect(bigger.sheets.length, 1);
      expect(bigger.cuts, 8);
      expect(bigger.total, 550000);
      expect(plan.total, 800000);
    }
  });
  test('Flexible measurements, local punctuation, paise, rotation', () {
    expect(parse('1 side 6 ft 3 in x 2 ft').single.l, 75 * inch);
    expect(parse('1 side 30 1/2 x 12 inch').single.l, 30 * inch + inch ~/ 2);
    expect(parse('ایک دروازہ ساڑھے چھ فٹ بائی ڈھائی فٹ').single.l, 78 * inch);
    expect(dim(30 * inch + inch ~/ 2, false), '30 1/2 in');
    expect(amount('۳٬۵۰۰٫۵۰'), 350050);
    expect(money(350050), 'Rs 3,500.50');
    expect(decimal(0, mm), '0');
    expect(decimal(30, 1), '30');
    expect(
      calculate(
        const Job('1 panel 3 x 6 ft', stock, rotate: true),
      ).sheets.first.placed.first.turned,
      true,
    );
    expect(
      calculate(const Job('2 door 6 x 2 ft', Stock(kerf: 0))).sheets.length,
      1,
    );
    expect(calculate(const Job('2 door 6 x 2 ft', stock)).sheets.length, 2);
    expect(calculate(const Job('300 shelf 30 x 15 mm', stock)).quantity, 300);
  });
  test('Reject unsafe or incomplete rows and fees without sheet rate', () {
    for (final raw in [
      '',
      '2 darwaze 6 x 2',
      '300 panel 6 x 2 ft\n1 shelf 3x2 ft',
      '2 shelf 15 x 24 inch\n2 door',
      '1 panel 5 by 4 meter',
      '1 door 7 ft 15 in x 2 ft',
      '1 shelf 0 x 2 ft',
      '1 shelf 9 x 2 ft',
      '1 door 3 x 6 ft',
      '1 shelf 1/0 x 2 ft',
      '1 shelf 95.99 x 12 in',
    ]) {
      expect(
        () => calculate(Job(raw, stock)),
        throwsA(isA<Problem>()),
        reason: raw,
      );
    }
    expect(
      () => calculate(const Job(demo, Stock(), labor: 1)),
      throwsA(isA<Problem>()),
    );
    expect(() => amount('3,50'), throwsA(isA<Problem>()));
    expect(() => amount('-4'), throwsA(isA<Problem>()));
  });
  test('300 varied jobs conserve material and respect all bounds', () {
    final rng = Random(749);
    for (var i = 0; i < 300; i++) {
      final s = Stock(
        kerf: rng.nextInt(7) * mm,
        trim: rng.nextInt(11) * mm,
        price: 410000,
        fee: 3700,
      );
      final lines = List.generate(
        1 + rng.nextInt(6),
        (r) =>
            '${rng.nextInt(6) + 1} Shelf ${100 + rng.nextInt(1200)} x ${40 + rng.nextInt(800)} mm',
      );
      final p = calculate(
        Job(lines.join('\n'), s, rotate: i.isEven, labor: 35000),
      );
      final counts = List.filled(p.parts.length, 0);
      expect(p.total, p.sheets.length * s.price + p.cuts * s.fee + 35000);
      for (final sheet in p.sheets) {
        var area = 0;
        for (final b in [...sheet.placed, ...sheet.scraps]) {
          expect(
            b.x >= s.trim &&
                b.y >= s.trim &&
                b.x + b.l <= s.l - s.trim &&
                b.y + b.w <= s.w - s.trim,
            true,
          );
          area += b.area;
          if (b.row >= 0) {
            counts[b.row]++;
            final original = p.parts[b.row];
            expect(b.l, b.turned ? original.w : original.l);
            expect(b.w, b.turned ? original.l : original.w);
            if (!p.job.rotate) expect(b.turned, false);
          }
        }
        for (final cut in sheet.cuts) {
          area += (cut.along ? cut.w : cut.l) * s.kerf;
        }
        expect(area, sheet.root.area);
      }
      expect(counts, p.parts.map((p) => p.qty).toList());
    }
  });
}
