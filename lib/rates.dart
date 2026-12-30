import 'dart:typed_data';
import 'measure.dart';
import 'planner.dart';
import 'rate_file.dart';

const missingColumns = Problem(
  'Pehli line mein Material aur Sheet_price likhein. Sample file dekh lein.',
  'پہلی سطر میں Material اور Sheet_price لکھیں۔ مثال والی فائل دیکھیں۔',
  'Include Material and Sheet_price in the first row. See the sample file.',
);
const ambiguous = Problem(
  'Ek hi size ya rate ke do column hain. Sirf ek rakhein.',
  'ایک ہی سائز یا ریٹ کے دو کالم ہیں۔ صرف ایک رکھیں۔',
  'Conflicting columns. Use one price basis and one set of dimensions.',
);
const _keys = <String, List<String>>{
  'material': [
    'material',
    'item',
    'product',
    'sheetname',
    'name',
    'materialname',
    'board',
    'materialtype',
    'sheettype',
    'میٹریل',
    'نام',
    'شیٹکانام',
  ],
  'price': [
    'sheetprice',
    'price',
    'sheetcost',
    'persheet',
    'rate',
    'sheetrate',
    'pricepersheet',
    'ratepersheet',
    'costpersheet',
    'fullsheetprice',
    'قیمت',
    'ریٹ',
    'شیٹکیقیمت',
    'شیٹکاریٹ',
  ],
  'sqft': [
    'sqft',
    'sqftrate',
    'ratesqft',
    'pricesqft',
    'pricepersqft',
    'ratepersqft',
    'persqft',
    'persquarefoot',
    'فیمر بعفٹ',
    'فیمربعفٹ',
  ],
  'length': [
    'lengthft',
    'lengthfeet',
    'lengthfoot',
    'length',
    'lft',
    'lambai',
    'لمبائی',
    'لمبائیفٹ',
  ],
  'width': [
    'widthft',
    'widthfeet',
    'widthfoot',
    'width',
    'wft',
    'chaurai',
    'چوڑائی',
    'چوڑائیفٹ',
  ],
  'lengthmm': ['lengthmm', 'lmm'],
  'widthmm': ['widthmm', 'wmm'],
  'lengthin': ['lengthin', 'lengthinches'],
  'widthin': ['widthin', 'widthinches'],
  'size': ['size', 'sheetsize', 'sizeft', 'sheetsizeft', 'سائز'],
  'kerf': ['kerfmm', 'blademm', 'kerf', 'blade', 'bladewidthmm', 'بلیڈ'],
  'trim': ['trimmm', 'trim', 'edgetrimmm', 'edgetrim', 'کنارہ'],
  'cut': [
    'cut',
    'cutfee',
    'cutprice',
    'percut',
    'pricepercut',
    'cutrate',
    'ratepercut',
    'cutting',
    'cuttingrate',
    'cuttingpercut',
    'cuttingcharges',
    'harcut',
    'فیکٹ',
    'ہرکٹ',
  ],
  'thickness': ['thicknessmm', 'thickness', 'motai', 'موٹائی'],
};
String _normalize(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[\s_./()\-]'), '')
    .replaceFirst(RegExp('^(pkr|rs)'), '')
    .replaceFirst(RegExp(r'(pkr|rs)$'), '');
String stockKey(String name) =>
    name.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

class RateRow {
  final String name;
  final Stock stock;
  final bool squareFoot;
  final int basis;
  final bool defaultDimensions;
  const RateRow(
    this.name,
    this.stock,
    this.squareFoot,
    this.basis,
    this.defaultDimensions,
  );
}

class Option {
  final RateRow row;
  final int? total;
  final int? sheets, cuts;
  final Problem? issue;
  const Option(this.row, {this.total, this.sheets, this.cuts, this.issue});
}

class RatePreview {
  final List<Option> options;
  final Problem? jobError;
  const RatePreview(this.options, this.jobError);
}

List<RateRow> importRates(Uint8List file) {
  final table = readRateFile(file);
  if (table.length < 2) throw missingColumns;
  final header = table.first.cells;
  final columns = <String, int>{};
  for (final (index, cell) in header.indexed) {
    final col = _normalize(cell);
    for (final field in _keys.entries) {
      if (!field.value.contains(col)) continue;
      if (columns.containsKey(field.key)) throw ambiguous;
      columns[field.key] = index;
    }
  }
  bool has(String key) => columns.containsKey(key);
  if (!has('material') || (!has('price') && !has('sqft'))) throw missingColumns;
  if (has('price') && has('sqft')) throw ambiguous;
  final variants = [
    '',
    'mm',
    'in',
  ].where((u) => has('length$u') || has('width$u')).toList();
  if (variants.length > 1 || variants.isNotEmpty && has('size')) {
    throw ambiguous;
  }
  final suffix = variants.firstOrNull ?? '';
  if (has('length$suffix') != has('width$suffix')) throw ambiguous;
  final scale = suffix == 'mm'
      ? mm
      : suffix == 'in'
      ? inch
      : foot;
  final useDefault = variants.isEmpty && !has('size');
  final seen = <String>{};
  final rates = <RateRow>[];
  for (final record in table.skip(1)) {
    final n = record.n;
    final cells = record.cells;
    String get(String key, [String fallback = '']) {
      final i = columns[key];
      if (i == null || i >= cells.length || cells[i].trim().isEmpty) {
        return fallback;
      }
      return cells[i].trim();
    }

    try {
      if (cells.skip(header.length).any((c) => c.isNotEmpty)) throw invalidFile;
      var material = get('material').replaceAll(RegExp(r'\s+'), ' ');
      if (material.isEmpty || RegExp(r'^[=+@\-]').hasMatch(material)) {
        throw invalidFile;
      }
      if (get('thickness').isNotEmpty) {
        final thickness = size(
          get(
            'thickness',
          ).replaceFirst(RegExp(r'\s*mm$', caseSensitive: false), ''),
          mm,
        );
        material += ' ${decimal(thickness, mm)} mm';
      }
      int l = 8 * foot, w = 4 * foot;
      if (has('size')) {
        final dims = digits(get('size'))
            .toLowerCase()
            .replaceAll(RegExp(r"ft|feet|foot|فٹ|'|′"), '')
            .split(RegExp(r'[x×*]|by|بائی'));
        if (dims.length != 2) throw badSize;
        l = size(dims[0], foot);
        w = size(dims[1], foot);
      } else if (!useDefault) {
        l = size(get('length$suffix'), scale);
        w = size(get('width$suffix'), scale);
      }
      final sqft = has('sqft');
      final basis = amount(get(sqft ? 'sqft' : 'price'));
      if (basis <= 0) throw badPrice;
      final price = sqft ? (basis * (l / foot) * (w / foot)).round() : basis;
      final stock = Stock(
        material: material,
        l: l,
        w: w,
        price: price,
        fee: amount(get('cut')),
        kerf: size(get('kerf', '3'), mm, zero: true),
        trim: size(get('trim', '0'), mm, zero: true),
      );
      stock.validate();
      if (price <= 0) throw badPrice;
      final name = stock.title(false);
      if (!seen.add(stockKey(name))) {
        throw const Problem(
          'Yeh material aur size dobara hai. Naam mein motai ya brand likhein.',
          'یہ میٹریل اور سائز دوبارہ ہے۔ نام میں موٹائی یا برانڈ لکھیں۔',
          'Repeated material and size. Include thickness or brand in the material name.',
        );
      }
      rates.add(RateRow(name, stock, sqft, basis, useDefault));
    } on Problem catch (e) {
      final fail = e == invalidFile ? missingColumns : e;
      throw Problem(
        'Line $n · ${fail.roman}',
        'سطر $n · ${fail.urdu}',
        'Row $n · ${fail.english}',
      );
    }
  }
  return rates;
}

typedef ImportInput = ({
  Uint8List bytes,
  String raw,
  bool rotate,
  String labour,
});
RatePreview previewRates(ImportInput data) {
  final rates = importRates(data.bytes);
  Job? active;
  Problem? error;
  if (data.raw.trim().isNotEmpty) {
    try {
      parse(data.raw);
      active = Job(
        data.raw,
        rates.first.stock,
        rotate: data.rotate,
        labor: amount(data.labour),
      );
    } on Problem catch (e) {
      error = e;
    }
  }
  final options = <Option>[];
  for (final row in rates) {
    if (active == null) {
      options.add(Option(row));
      continue;
    }
    try {
      final plan = calculate(active.change(row.stock));
      options.add(
        Option(
          row,
          total: plan.total,
          sheets: plan.sheets.length,
          cuts: plan.cuts,
        ),
      );
    } on Problem catch (e) {
      options.add(Option(row, issue: e));
    }
  }
  if (active != null) {
    options.sort((a, b) {
      final byPrice = (a.total ?? 1 << 52).compareTo(b.total ?? 1 << 52);
      return byPrice == 0 ? a.row.name.compareTo(b.row.name) : byPrice;
    });
  }
  return RatePreview(options, error);
}

Map<String, Stock> mergeRates(Map<String, Stock> before, List<Option> rows) {
  final incoming = {
    for (final item in rows) stockKey(item.row.name): item.row.stock,
  };
  final merged = Map<String, Stock>.of(before);
  for (final name in before.keys) {
    final fresh = incoming.remove(stockKey(name));
    if (fresh != null) merged[name] = fresh;
  }
  for (final item in rows) {
    final fresh = incoming.remove(stockKey(item.row.name));
    if (fresh != null) merged[item.row.name] = fresh;
  }
  if (merged.length > 50) {
    throw const Problem(
      '50 rate tak rakh sakte hain. Pehle purane rate hataein.',
      'صرف 50 ریٹ رکھ سکتے ہیں۔ پہلے پرانے ریٹ ہٹائیں۔',
      'This would exceed 50 saved rates. Remove old rates or import a smaller file.',
    );
  }
  return merged;
}
