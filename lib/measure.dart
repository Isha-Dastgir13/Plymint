const mm = 100000;
const inch = 2540000;
const foot = 12 * inch;
const demo = '2 Darwaze 6 x 2 foot\n4 Shelf 24 x 12 inch';
const demoEn = '2 Doors 6 x 2 feet\n4 Shelves 24 x 12 inches';
const demoUr = '۲ دروازے ۶ فٹ بائی ۲ فٹ\n۴ شیلف ۲۴ بائی ۱۲ انچ';
typedef Say = String Function(String roman, String urdu, String english);

class Problem implements Exception {
  final String roman, urdu, english;
  const Problem(this.roman, this.urdu, this.english);
  String local(Say t) => t(roman, urdu, english);
  @override
  String toString() => roman;
}

const badSize = Problem(
  'Naap check karein. Misal 24 ya 24 1/2.',
  'ناپ چیک کریں۔ مثال 24 یا 24 1/2۔',
  'Check the dimension. Try 24 or 24 1/2.',
);
const badPrice = Problem(
  'Rate rupay mein likhein, jaise 3500.',
  'ریٹ روپے میں لکھیں، جیسے 3500۔',
  'Enter a price in rupees, for example 3500.',
);
const badRow = Problem(
  'Tadaad, naam aur naap likhein. Misal 2 shelf 24 x 12 inch.',
  'تعداد، نام اور ناپ لکھیں۔ مثال دو شیلف ۲۴ بائی ۱۲ انچ۔',
  'Enter quantity, name and size, for example 2 shelves 24 x 12 inches.',
);

String digits(String v) => v
    .replaceAllMapped(
      RegExp('[۰-۹٠-٩]'),
      (m) => (m[0]!.codeUnitAt(0) % 16).toString(),
    )
    .replaceAll('٫', '.')
    .replaceAll('٬', ',');
final _numbers = <String, String>{
  for (final e
      in 'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty'
          .split(' ')
          .indexed)
    e.$2: e.$1.toString(),
  'thirty': '30',
  'forty': '40',
  'fifty': '50',
  'sixty': '60',
  'seventy': '70',
  'eighty': '80',
  'ninety': '90',
  for (final pair in <String, String>{
    'ek aik ایک': '1',
    'do دو': '2',
    'teen tin تین': '3',
    'chaar char چار': '4',
    'paanch panch پانچ': '5',
    'chhay chhe chay chah chha cheh che چھ چھے': '6',
    'saat sat سات': '7',
    'aath ath آٹھ': '8',
    'nau نو': '9',
    'das دس': '10',
    'gyarah gyara گیارہ': '11',
    'barah bara بارہ': '12',
    'terah تیرہ': '13',
    'chaudah چودہ': '14',
    'pandrah پندرہ': '15',
    'solah سولہ': '16',
    'satrah سترہ': '17',
    'atharah اٹھارہ': '18',
    'unnis انیس': '19',
    'bees بیس': '20',
    'اکیس': '21',
    'بائیس': '22',
    'تئیس': '23',
    'chobis chobees chaubees چوبیس': '24',
    'پچیس': '25',
    'چھبیس': '26',
    'ستائیس': '27',
    'اٹھائیس': '28',
    'انتیس': '29',
    'tees تیس': '30',
    'بتیس': '32',
    'چونتیس': '34',
    'chhattis چھتیس': '36',
    'چالیس': '40',
    'بیالیس': '42',
    'پینتالیس': '45',
    'artalees اڑتالیس': '48',
    'پچاس': '50',
    'ساٹھ': '60',
    'derh ڈیڑھ': '1.5',
    'dhai ڈھائی': '2.5',
    'aadha adha آدھا آدھی': '0.5',
  }.entries)
    for (final key in pair.key.split(' ')) key: pair.value,
};
String decimal(int v, int scale) =>
    (v / scale).toStringAsFixed(7).replaceFirst(RegExp(r'\.?0+$'), '');
String dim(int n, bool ur) {
  if (n % foot == 0) return '${n ~/ foot} ${ur ? "فٹ" : "ft"}';
  if (n % inch == 0) return '${n ~/ inch} ${ur ? "انچ" : "in"}';
  if (n % mm == 0) return '${n ~/ mm} ${ur ? "ملی میٹر" : "mm"}';
  if (n % (inch ~/ 16) == 0) {
    final count = n % inch ~/ (inch ~/ 16);
    final div = count.gcd(16);
    final whole = n >= inch ? '${n ~/ inch} ' : '';
    return '$whole${count ~/ div}/${16 ~/ div} ${ur ? "انچ" : "in"}';
  }
  return '${decimal(n, mm)} ${ur ? "ملی میٹر" : "mm"}';
}

String money(int v) {
  final whole = (v ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return 'Rs $whole${v % 100 == 0 ? '' : '.${(v % 100).toString().padLeft(2, '0')}'}';
}

int amount(String s) {
  final raw = digits(s).trim().replaceFirst(
    RegExp(r'^(rs\.?|pkr|روپے)\s*', caseSensitive: false),
    '',
  );
  if (raw.isEmpty && s.trim().isEmpty) return 0;
  if (!RegExp(r'^(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?$').hasMatch(raw)) {
    throw badPrice;
  }
  final clean = raw.replaceAll(',', '').split('.');
  if (clean.first.length > 7) throw badPrice;
  return int.parse(clean.first) * 100 +
      (clean.length == 2 ? int.parse(clean.last.padRight(2, '0')) : 0);
}

int size(String input, int unit, {bool zero = false}) {
  final s = digits(input).trim();
  final f = RegExp(r'^(?:(\d+)[ -])?(\d+)/(\d+)$').firstMatch(s);
  double n;
  if (f != null) {
    n = double.parse(f[1] ?? '0') + double.parse(f[2]!) / double.parse(f[3]!);
  } else if (RegExp(r'^(?:\d+\.?\d*|\.\d+)$').hasMatch(s)) {
    n = double.parse(s);
  } else {
    throw badSize;
  }
  if (!n.isFinite ||
      n * unit > 20000 * mm ||
      n * unit < 100 && !(zero && n == 0)) {
    throw badSize;
  }
  return (n * unit).round();
}

class Part {
  final String name;
  final int qty, l, w;
  const Part(this.name, this.qty, this.l, this.w);
  String label(bool ur) => '${dim(l, ur)} × ${dim(w, ur)}';
}

const _ft = r"ft|feet|foot|fut|فٹ|فُٹ|فیٹ|فٹوں|'|′";
const _in = r'inches|inch|in|انچ|انچی|″|"';
const _mm = r'mm|millimet(?:er|re)s?|ملی میٹر';
const _num = r'(?:\d+\s+\d+/\d+|\d+/\d+|\d+(?:\.\d+)?|\.\d+)';
final _side = RegExp(
  '^($_num)\\s*($_ft|$_in|$_mm)?'
  r'$',
  caseSensitive: false,
);
final _both = RegExp(
  '^(\\d+)\\s*(?:$_ft)\\s*($_num)\\s*(?:$_in)'
  r'$',
  caseSensitive: false,
);
bool _isUnit(String s, String pattern) => RegExp(
  '^(?:$pattern)'
  r'$',
  caseSensitive: false,
).hasMatch(s);
({String val, int? unit, int? exact}) _readSide(String raw) {
  final pair = _both.firstMatch(raw);
  if (pair != null) {
    final extra = size(pair[2]!, inch, zero: true);
    if (extra >= foot) throw badSize;
    return (
      val: '',
      unit: foot,
      exact: size(pair[1]!, foot, zero: true) + extra,
    );
  }
  final m = _side.firstMatch(raw);
  if (m == null) throw badSize;
  final u = m[2];
  return (
    val: m[1]!,
    unit: u == null
        ? null
        : _isUnit(u, _ft)
        ? foot
        : _isUnit(u, _in)
        ? inch
        : mm,
    exact: null,
  );
}

Part _readPart(String desc, String left, String right) {
  final words = desc
      .trim()
      .replaceFirst(
        RegExp(
          r'^(ke|ki|ka|کے|کی|کا)\s+|\s+(ka|ki|ke|کا|کی|کے)$',
          caseSensitive: false,
        ),
        '',
      )
      .split(' ');
  if (words.length < 2) throw badRow;
  final q = int.tryParse(words.first) != null
      ? words.removeAt(0)
      : words.removeLast();
  final count = int.tryParse(q) ?? 0;
  final name = words.join(' ');
  if (count < 1 ||
      count > 300 ||
      name.length > 40 ||
      !RegExp(
        r"^[\p{L}\p{M}][\p{L}\p{M} .&'-]*$",
        unicode: true,
      ).hasMatch(name) ||
      words.any((s) => _isUnit(s, '$_ft|$_in|$_mm|aur|and|اور|by|بائی|x'))) {
    throw badRow;
  }
  final a = _readSide(left), b = _readSide(right);
  if (a.unit == null && b.unit == null) throw badRow;
  final l = a.exact ?? size(a.val, a.unit ?? b.unit!);
  final w = b.exact ?? size(b.val, b.unit ?? a.unit!);
  if (l <= 0 || w <= 0 || l > 20000 * mm || w > 20000 * mm) throw badSize;
  return Part(name, count, l, w);
}

Part _line(String raw) {
  var line =
      digits(
            raw.replaceAllMapped(
              RegExp(
                r'\b(twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)[ -](one|two|three|four|five|six|seven|eight|nine)\b',
                caseSensitive: false,
              ),
              (m) =>
                  (int.parse(_numbers[m[1]!.toLowerCase()]!) +
                          int.parse(_numbers[m[2]!.toLowerCase()]!))
                      .toString(),
            ),
          )
          .trim()
          .replaceAll(RegExp('[’‘]'), "'")
          .replaceAll(RegExp('[“”]'), '"')
          .replaceFirst(RegExp(r'[.!۔]+$'), '')
          .replaceFirst(
            RegExp(r'^(mujhe|mujhy|mujhay|مجھے)\s+', caseSensitive: false),
            '',
          )
          .replaceFirst(
            RegExp(
              r'\s+(chahiye|chahiyen|chahye|chahiyain|چاہیے|چاہئیں)(\s+(hain|ہیں))?$',
              caseSensitive: false,
            ),
            '',
          )
          .replaceAll(RegExp(r'[:=]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim()
          .split(' ')
          .map((s) => _numbers[s.toLowerCase()] ?? s)
          .join(' ');
  line = line
      .replaceAllMapped(
        RegExp(
          r'(ساڑھے|saarhe|sarhe|saadhe)\s+(\d+)(?=\s|$)',
          caseSensitive: false,
        ),
        (m) => '${m[2]}.5',
      )
      .replaceAllMapped(
        RegExp(r'(\d+)\s+(نقطہ|اعشاریہ|point)\s+(\d+)', caseSensitive: false),
        (m) => '${m[1]}.${m[3]}',
      )
      .replaceAllMapped(
        RegExp(
          r'(ft|foot|feet|inch|inches|in|mm|فٹ|انچ)\s*[xX]\s*(?=\d)',
          caseSensitive: false,
        ),
        (m) => '${m[1]} x ',
      );
  final sides = line.split(
    RegExp(
      r'''\s+(?:by|bai|baye|بائی|بای|بائے|ضرب|x)\s+|(?<=[\d'″"′])\s*[xX×*]\s*(?=[\d.])|\s*[×*]\s*|(?<=\d)\s*بائی\s*(?=\d)''',
      caseSensitive: false,
    ),
  );
  if (sides.length != 2) throw badRow;
  final left = sides[0].trim().split(' '), right = sides[1].trim().split(' ');
  for (var i = 2; i < left.length; i++) {
    try {
      return _readPart(
        left.take(i).join(' '),
        left.skip(i).join(' '),
        right.join(' '),
      );
    } on Problem {
      continue;
    }
  }
  for (var i = 1; i < right.length - 1; i++) {
    try {
      return _readPart(
        right.skip(i).join(' '),
        left.join(' '),
        right.take(i).join(' '),
      );
    } on Problem {
      continue;
    }
  }
  throw badRow;
}

List<Part> parse(String raw) {
  if (raw.trim().isEmpty) {
    throw const Problem(
      'Naap likhein ya mic dabayein.',
      'ناپ لکھیں یا مائیک دبائیں۔',
      'Type measurements or tap the microphone.',
    );
  }
  if (raw.length > 24000) throw badRow;
  // A recognizer may punctuate a pause immediately after the part name.
  final prepared = raw.replaceAllMapped(
    RegExp(
      r'^([^\s,،;]{1,12}[ ]+[\p{L}\p{M} -]{1,40})[,،][ ]*',
      multiLine: true,
      unicode: true,
    ),
    (m) {
      final prefix = m[1]!.trim();
      final words = prefix.split(' ');
      final first = digits(words.first.toLowerCase());
      final qty = int.tryParse(_numbers[first] ?? first);
      if (qty == null ||
          words
              .skip(1)
              .any(
                (w) =>
                    _numbers.containsKey(w.toLowerCase()) ||
                    _isUnit(w, '$_ft|$_in|$_mm|by|بائی|بائے|x'),
              )) {
        return m[0]!;
      }
      return '$prefix ';
    },
  );
  final rows = prepared
      .split(
        RegExp(r'[\r\n;,،؛۔]+|\s+(?:aur|and|اور)\s+', caseSensitive: false),
      )
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty);
  final parts = <Part>[];
  int count = 0;
  for (final line in rows) {
    if (line.length > 180) throw badRow;
    try {
      parts.add(_line(line));
    } on Problem {
      final n = parts.length + 1;
      throw Problem(
        'Line $n · ${badRow.roman}',
        'سطر $n · ${badRow.urdu}',
        'Line $n · ${badRow.english}',
      );
    }
    count += parts.last.qty;
    if (count > 300) {
      throw const Problem(
        'Ek kaam mein 300 tukray tak.',
        'ایک کام میں ۳۰۰ ٹکڑے تک۔',
        'Use up to 300 pieces per job.',
      );
    }
  }
  if (parts.isEmpty) throw badRow;
  return parts;
}
