import 'dart:math' as math;
import 'measure.dart';

/// Linear dimensions are stored in 0.00001 mm, prices in paise.
class Stock {
  final String material;
  final int l, w, kerf, trim, price, fee;
  const Stock({
    this.material = 'Plywood',
    this.l = 8 * foot,
    this.w = 4 * foot,
    this.kerf = 3 * mm,
    this.trim = 0,
    this.price = 0,
    this.fee = 0,
  });
  factory Stock.from(Map j) => Stock(
    material: j['material'],
    l: j['l'],
    w: j['w'],
    kerf: j['kerf'],
    trim: j['trim'],
    price: j['price'],
    fee: j['fee'],
  );
  Map<String, dynamic> json() => {
    'material': material,
    'l': l,
    'w': w,
    'kerf': kerf,
    'trim': trim,
    'price': price,
    'fee': fee,
  };
  String title(bool ur) => '$material · ${dim(l, ur)} × ${dim(w, ur)}';
  void validate() {
    if (material.trim().isEmpty ||
        material.length > 60 ||
        l < 100 ||
        w < 100 ||
        l > 20000 * mm ||
        w > 20000 * mm ||
        kerf < 0 ||
        trim < 0 ||
        2 * trim >= math.min(l, w) ||
        kerf >= math.min(l, w)) {
      throw const Problem(
        'Sheet ka size, blade aur kinare check karein.',
        'شیٹ کا سائز، بلیڈ اور کنارے چیک کریں۔',
        'Check the sheet size, blade width and edge trim.',
      );
    }
    if (price < 0 || fee < 0 || price > 999999999 || fee > 999999999) {
      throw badPrice;
    }
  }
}

class Job {
  final String raw;
  final Stock stock;
  final int labor;
  final bool rotate;
  const Job(this.raw, this.stock, {this.labor = 0, this.rotate = false});
  Job change(Stock s) => Job(raw, s, labor: labor, rotate: rotate);
  factory Job.from(Map j) => Job(
    j['raw'],
    Stock.from(j['stock']),
    labor: j['labor'],
    rotate: j['rotate'],
  );
  Map<String, dynamic> json() => {
    'raw': raw,
    'stock': stock.json(),
    'labor': labor,
    'rotate': rotate,
  };
}

class Block {
  final int x, y, l, w;
  Block(this.x, this.y, this.l, this.w);
  int get area => l * w;
  bool fits(int a, int b, int k) =>
      (l == a || l - a >= k) && (w == b || w - b >= k);
  int row = -1;
  bool turned = false;
  Block? first, rest;
  bool along = false;
  int distance = 0;

  Block split(bool length, int d, int k, List<Block> free) {
    final room = length ? l : w;
    if (room == d) return this;
    final tail = room - d - k;
    assert(tail >= 0);
    distance = d;
    along = length;
    first = Block(x, y, length ? d : l, length ? w : d);
    if (tail > 0) {
      rest = length
          ? Block(x + d + k, y, tail, w)
          : Block(x, y + d + k, l, tail);
      free.add(rest!);
    }
    return first!;
  }
}

class Sheet {
  final placed = <Block>[], cuts = <Block>[], scraps = <Block>[];
  final Block root;
  final List<Block> free;
  Sheet(this.root) : free = [root];
  void finish(Block b) {
    if (b.first != null) {
      cuts.add(b);
      finish(b.first!);
      if (b.rest != null) finish(b.rest!);
    } else if (b.row >= 0) {
      placed.add(b);
    } else {
      scraps.add(b);
    }
  }
}

class Plan {
  final Job job;
  final List<Part> parts;
  final List<Sheet> sheets;
  final int cuts;
  final double shape;
  Plan(this.job, this.parts, this.sheets, this.cuts, this.shape);
  int get quantity => parts.fold(0, (sum, p) => sum + p.qty);
  int get total =>
      job.stock.price * sheets.length + job.stock.fee * cuts + job.labor;
  bool get priced => job.stock.price > 0;
  double get efficiency =>
      parts.fold(0.0, (sum, p) => sum + p.l.toDouble() * p.w * p.qty) /
      (job.stock.l.toDouble() * job.stock.w * sheets.length);
  String message(bool ur, {bool english = false}) {
    String t(String a, String b, String en) => english
        ? en
        : ur
        ? b
        : a;
    if (!priced) throw badPrice;
    final stock = job.stock;
    return [
      t(
        'Assalam o Alaikum! Aap ke kaam ka andaza',
        'السلام علیکم! آپ کے کام کا تخمینہ',
        'Hello! Here is your estimate.',
      ),
      stock.title(ur),
      '',
      for (final p in parts) '${p.qty} × ${p.name} · ${p.label(ur)}',
      '',
      '${t("Sheet", "شیٹ", 'Sheet')} · ${sheets.length} × ${money(stock.price)} = ${money(stock.price * sheets.length)}',
      '${t("Cutting", "کٹائی", 'Cutting')} · $cuts × ${money(stock.fee)} = ${money(stock.fee * cuts)}',
      '${t("Mazdoori", "مزدوری", 'Labour')} · ${money(job.labor)}',
      '${t("Kul andaza", "کل تخمینہ", 'Estimated total')} · ${money(total)}',
      '',
      t(
        'Tax, delivery aur finishing alag hain. Naap aur rate check karne ke baad qeemat final hogi.',
        'ٹیکس، ڈیلیوری اور فنشنگ الگ ہیں۔ ناپ اور ریٹ کی تصدیق کے بعد قیمت حتمی ہوگی۔',
        'Tax, delivery and finishing are extra. The final price depends on confirmed dimensions and rates.',
      ),
    ].join('\n');
  }
}

// Each cut divides the full current blank. Kerf is taken out of the remainder.
Plan _pack(Job job, List<Part> parts, List<int> order, int mode, int style) {
  final s = job.stock, k = s.kerf;
  final sheets = <Sheet>[];
  for (final row in order) {
    final p = parts[row];
    Sheet? chosen;
    Block? blank;
    int best = -1, tie = -1;
    var rotate = false;
    void inspect(Sheet sheet) {
      for (final b in sheet.free) {
        for (var r = 0; r < (job.rotate && p.l != p.w ? 2 : 1); r++) {
          final l = r == 0 ? p.l : p.w, w = r == 0 ? p.w : p.l;
          if (!b.fits(l, w, k)) continue;
          final dx = b.l - l, dy = b.w - w, area = b.area - l * w;
          final short = math.min(dx, dy);
          final a = mode == 0
              ? area
              : mode == 1
              ? short
              : math.max(dx, dy);
          final z = mode == 0 ? short : area;
          if (best < 0 || a < best || a == best && z < tie) {
            best = a;
            tie = z;
            chosen = sheet;
            blank = b;
            rotate = r == 1;
          }
        }
      }
    }

    for (final sheet in sheets) {
      inspect(sheet);
    }
    if (chosen == null) {
      sheets.add(
        Sheet(Block(s.trim, s.trim, s.l - 2 * s.trim, s.w - 2 * s.trim)),
      );
      inspect(sheets.last);
    }
    final free = chosen!.free, b = blank!;
    free.remove(b);
    final l = rotate ? p.w : p.l,
        w = rotate ? p.l : p.w,
        dx = b.l - l,
        dy = b.w - w;
    final firstL = switch (style) {
      0 => dx >= dy,
      1 => dx * b.w >= dy * b.l,
      2 => true,
      3 => false,
      _ => dx < dy,
    };
    final leaf = firstL
        ? b.split(true, l, k, free).split(false, w, k, free)
        : b.split(false, w, k, free).split(true, l, k, free);
    leaf.row = row;
    leaf.turned = rotate;
  }
  int cuts = 0;
  double shape = 0;
  for (final sheet in sheets) {
    sheet.finish(sheet.root);
    cuts += sheet.cuts.length;
    for (final b in sheet.scraps) {
      shape += math.pow(b.area / (s.l * s.w), 1.6);
    }
  }
  return Plan(job, parts, sheets, cuts, shape);
}

Plan calculate(Job job) {
  final parts = parse(job.raw), s = job.stock;
  s.validate();
  if (job.labor < 0 || job.labor > 999999999) throw badPrice;
  if (s.price == 0 && (s.fee > 0 || job.labor > 0)) {
    throw const Problem(
      'Pehle ek sheet ka rate daalein.',
      'پہلے ایک شیٹ کا ریٹ ڈالیں۔',
      'Enter a sheet price first.',
    );
  }
  final stock = Block(0, 0, s.l - 2 * s.trim, s.w - 2 * s.trim);
  final queue = <int>[];
  for (final (row, p) in parts.indexed) {
    if (!stock.fits(p.l, p.w, s.kerf) &&
        (!job.rotate || !stock.fits(p.w, p.l, s.kerf))) {
      throw Problem(
        '“${p.name}” fit nahi hota. Sheet, rukh aur blade check karein.',
        '“${p.name}” فٹ نہیں ہوتا۔ شیٹ، رخ اور بلیڈ چیک کریں۔',
        '“${p.name}” does not fit. Check the sheet size, rotation and blade width.',
      );
    }
    queue.addAll(List.filled(p.qty, row));
  }
  final n = queue.length;
  final orders = <int Function(Part)>[
    (p) => p.l * p.w,
    (p) => math.max(p.l, p.w),
    (p) => p.l,
    (p) => p.w,
    (p) => math.min(p.l, p.w),
    (p) => p.l + p.w,
  ];
  Plan? winner;
  final seen = <String>{};
  for (final key in orders) {
    final q = queue.toList()
      ..sort((i, j) {
        final a = parts[i], b = parts[j];
        final diff = key(b) - key(a), area = b.l * b.w - a.l * a.w;
        return diff != 0
            ? diff
            : area != 0
            ? area
            : i - j;
      });
    if (!seen.add(q.join(','))) continue;
    for (
      var mode = 0;
      mode <
          (n > 160
              ? 1
              : n > 80
              ? 2
              : 3);
      mode++
    ) {
      for (var style = 0; style < (n > 160 ? 2 : 5); style++) {
        final c = _pack(job, parts, q, mode, style);
        if (winner == null ||
            c.sheets.length < winner.sheets.length ||
            c.sheets.length == winner.sheets.length &&
                (c.cuts < winner.cuts ||
                    c.cuts == winner.cuts && c.shape > winner.shape + 1e-7)) {
          winner = c;
        }
      }
    }
  }
  return winner!;
}
