import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'planner.dart';
import 'measure.dart';
import 'style.dart';
import 'dialogs.dart';
import 'device.dart';

class Quote extends StatefulWidget {
  const Quote(this.plan, this.lib, this.saveJob, {super.key});
  final Plan plan;
  final Library lib;
  final Future<void> Function(Job) saveJob;
  @override
  State<Quote> createState() => _QuoteState();
}

class _QuoteState extends State<Quote> {
  late Plan p = widget.plan;
  int index = 0;
  int? cut;
  bool get ur => widget.lib.ur;
  String t(String a, String b) => ur ? b : a;
  Stock get s => p.job.stock;
  void page(int to) => setState(() {
    index = to;
    cut = null;
  });
  Future<void> compare() async {
    final other = await sheet<Stock>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('Doosri sheet ka hisaab', 'دوسری شیٹ کا حساب'),
            style: titleStyle,
          ),
          tiny,
          Text(
            t('Naap aur mazdoori wahi rahenge.', 'ناپ اور مزدوری وہی رہیں گے۔'),
            style: note,
          ),
          gap,
          for (final item in widget.lib.rates.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.key),
              subtitle: Text(
                '${item.value.title(ur)} · ${money(item.value.price)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, item.value),
            ),
          OutlinedButton(
            onPressed: () async {
              final value = await stockEditor(context, s, saving: true);
              if (value != null &&
                  mounted &&
                  ModalRoute.of(context)?.isCurrent == false) {
                Navigator.pop(context, value);
              }
            },
            child: Text(t('Khud rate daalein', 'خود ریٹ ڈالیں')),
          ),
        ],
      ),
    );
    if (other == null || !mounted) return;
    try {
      final alt = await compute(calculate, p.job.change(other));
      if (!mounted) return;
      final diff = alt.total - p.total;
      final apply = await sheet<bool>(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(other.title(ur), style: titleStyle),
            tiny,
            Text(
              '${alt.sheets.length} ${t("sheet", "شیٹ")} · ${alt.cuts} ${t("cut", "کٹ")}',
              style: note,
            ),
            gap,
            Panel(
              child: Column(
                children: [
                  if (p.priced)
                    line(t('Pehla andaza', 'پہلا تخمینہ'), money(p.total)),
                  line(t('Naya andaza', 'نیا تخمینہ'), money(alt.total)),
                  if (p.priced) ...[
                    const Divider(),
                    Text(
                      diff == 0
                          ? t('Rate barabar hai', 'قیمت برابر ہے')
                          : '${money(diff.abs())} ${diff < 0 ? t("kam", "کم") : t("zyada", "زیادہ")}',
                      style: strong,
                    ),
                  ],
                ],
              ),
            ),
            gap,
            Text(
              t(
                'Material aur motai zaroor check karein.',
                'میٹریل اور موٹائی ضرور چیک کریں۔',
              ),
              style: note,
            ),
            gap,
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('Ye rate lagayein', 'یہ ریٹ لگائیں')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('Wapas', 'واپس')),
            ),
          ],
        ),
      );
      if (mounted && apply == true) {
        setState(() {
          p = alt;
          index = 0;
          cut = null;
        });
      }
    } on Problem catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.local(t))));
      }
    }
  }

  Widget line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        space,
        Flexible(
          child: Text(value, style: strong, textDirection: TextDirection.ltr),
        ),
      ],
    ),
  );
  Widget summary() {
    Widget stat(int n, String label) => Expanded(
      child: Column(
        children: [
          Text(
            '$n',
            style: const TextStyle(
              color: paper,
              fontSize: 23,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Color(0xffdbede3), fontSize: 14),
          ),
        ],
      ),
    );
    return Panel(
      color: pine,
      padding: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.priced
                ? t('Kul andaza', 'کل تخمینہ')
                : t('Sheet ka istemal', 'شیٹ کا استعمال'),
            style: const TextStyle(color: paper),
          ),
          Text(
            p.priced
                ? money(p.total)
                : '${(p.efficiency * 100).toStringAsFixed(1)}%',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: lime,
              fontSize: 30,
            ),
          ),
          const Divider(color: Color(0x44ffffff), height: 28),
          Row(
            children: [
              stat(p.sheets.length, t('Sheet', 'شیٹ')),
              stat(p.quantity, t('Tukray', 'ٹکڑے')),
              stat(p.cuts, t('Cuts', 'کٹ')),
            ],
          ),
        ],
      ),
    );
  }

  Widget layout() {
    final current = p.sheets[index];
    final count = current.cuts.length;
    final step = cut == null ? null : current.cuts[cut!];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t(
                    'Sheet ${index + 1} / ${p.sheets.length}',
                    'شیٹ ${index + 1} / ${p.sheets.length}',
                  ),
                  style: strong,
                ),
              ),
              IconButton(
                tooltip: t('Pichli sheet', 'پچھلی شیٹ'),
                onPressed: index > 0 ? () => page(index - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: t('Agli sheet', 'اگلی شیٹ'),
                onPressed: index + 1 < p.sheets.length
                    ? () => page(index + 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          Text(s.title(ur), style: note),
          gap,
          Directionality(
            textDirection: TextDirection.ltr,
            child: AspectRatio(
              aspectRatio: (s.l / s.w).clamp(.75, 3),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                key: ValueKey((index, s)),
                child: CustomPaint(
                  painter: LayoutPainter(current, s, active: cut),
                ),
              ),
            ),
          ),
          tiny,
          Text(
            t(
              'Dhaariyon wala hissa bach gaya. Naqsha zoom kar sakte hain.',
              'دھاریوں والا حصہ بچ گیا۔ نقشہ زوم کر سکتے ہیں۔',
            ),
            style: note,
          ),
          if (count > 0 && step == null)
            TextButton.icon(
              onPressed: () => setState(() => cut = 0),
              icon: const Icon(Icons.straighten),
              label: Text(t('Cut ki tarteeb dekhein', 'کٹ کی ترتیب دیکھیں')),
            ),
          if (step != null) ...[
            tiny,
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: base,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${t("Cut", "کٹ")} ${cut! + 1} / $count',
                          style: strong,
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => cut = null),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    '${t("Tukra", "ٹکڑا")} ${dim(step.l, ur)} × ${dim(step.w, ur)}',
                    style: note,
                  ),
                  Text(
                    '${step.along ? t("Baayein se", "بائیں سے") : t("Oopar se", "اوپر سے")} ${dim(step.distance, ur)}',
                    style: strong,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: cut! > 0
                            ? () => setState(() => cut = cut! - 1)
                            : null,
                        child: Text(t('Pichla', 'پچھلا')),
                      ),
                      TextButton(
                        onPressed: cut! + 1 < count
                            ? () => setState(() => cut = cut! + 1)
                            : null,
                        child: Text(t('Agla', 'اگلا')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const Divider(),
          Text(t('Saare tukray', 'تمام ٹکڑے'), style: strong),
          tiny,
          for (final (i, part) in p.parts.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 31,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors[i % colors.length],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  space,
                  Expanded(child: Text('${part.name} × ${part.qty}')),
                  space,
                  Flexible(
                    child: Text(
                      part.label(ur),
                      style: note,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
          tiny,
          Text(
            t(
              'Blade ${decimal(s.kerf, mm)} mm · Kinara ${decimal(s.trim, mm)} mm. Cutting se pehle naap aur rukh check karein.',
              'بلیڈ ${decimal(s.kerf, mm)} ملی میٹر · کنارہ ${decimal(s.trim, mm)} ملی میٹر۔ کٹائی سے پہلے ناپ اور رخ چیک کریں۔',
            ),
            style: note,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Stock>(
      canPop: identical(s, widget.plan.job.stock),
      onPopInvokedWithResult: (didPop, value) {
        if (!didPop) Navigator.pop(context, s);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            t('Aap ka hisaab', 'آپ کا حساب'),
            style: strong.copyWith(fontSize: 19),
          ),
          actions: [
            TextButton(
              onPressed: () => widget.saveJob(p.job),
              child: Text(t('Save', 'محفوظ کریں')),
            ),
          ],
        ),
        body: SafeArea(
          child: Bounds(
            Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        summary(),
                        gap,
                        if (p.priced)
                          Panel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                line(
                                  '${t("Sheet", "شیٹ")} × ${p.sheets.length}',
                                  money(s.price * p.sheets.length),
                                ),
                                line(
                                  '${t("Cut", "کٹ")} × ${p.cuts}',
                                  money(p.cuts * s.fee),
                                ),
                                line(
                                  t('Mazdoori', 'مزدوری'),
                                  money(p.job.labor),
                                ),
                                const Divider(),
                                Text(
                                  t(
                                    'Tax, delivery aur finishing alag hain.',
                                    'ٹیکس، ڈیلیوری اور فنشنگ الگ ہیں۔',
                                  ),
                                  style: note,
                                ),
                              ],
                            ),
                          )
                        else
                          Text(
                            t(
                              'Qeemat aur WhatsApp ke liye sheet ka rate daalein.',
                              'قیمت اور واٹس ایپ کے لیے شیٹ کا ریٹ ڈالیں۔',
                            ),
                            style: note,
                          ),
                        TextButton.icon(
                          onPressed: compare,
                          icon: const Icon(Icons.compare_arrows),
                          label: Text(
                            t('Doosri sheet ka hisaab', 'دوسری شیٹ کا حساب'),
                          ),
                        ),
                        layout(),
                        gap,
                        OutlinedButton.icon(
                          onPressed: () => Navigator.pop(context, s),
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(t('Naap badlein', 'ناپ بدلیں')),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: p.priced
                          ? () => sheet(context, Draft(p.message(ur)))
                          : compare,
                      icon: Icon(
                        p.priced
                            ? Icons.chat_bubble_outline_rounded
                            : Icons.sell_outlined,
                      ),
                      label: Text(
                        p.priced
                            ? t('WhatsApp ka paigham', 'واٹس ایپ پیغام')
                            : t('Rate daalein', 'ریٹ ڈالیں'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Draft extends StatefulWidget {
  const Draft(this.text, {super.key});
  final String text;
  @override
  State<Draft> createState() => _DraftState();
}

class _DraftState extends State<Draft> {
  String? status;
  bool busy = false;
  String t(String a, String b) => tr(context, a, b);
  Future<void> send() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await Device.share(widget.text);
      if (mounted) Navigator.pop(context);
    } on PlatformException {
      if (mounted) {
        setState(
          () => status = t(
            'WhatsApp nahi khula. Paigham copy karke bhejein.',
            'واٹس ایپ نہیں کھلا۔ پیغام کاپی کر کے بھیجیں۔',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(t('Paigham check karein', 'پیغام چیک کریں'), style: titleStyle),
      gap,
      Panel(child: SelectableText(widget.text)),
      tiny,
      Text(
        status ??
            t(
              'WhatsApp mein aap khud contact chunein aur bhejein.',
              'واٹس ایپ میں آپ خود رابطہ چنیں اور بھیجیں۔',
            ),
        style: note,
      ),
      gap,
      FilledButton.icon(
        onPressed: busy ? null : send,
        icon: const Icon(Icons.open_in_new),
        label: Text(t('WhatsApp kholein', 'واٹس ایپ کھولیں')),
      ),
      TextButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: widget.text));
          if (mounted) {
            setState(() => status = t('Copy ho gaya.', 'کاپی ہو گیا۔'));
          }
        },
        icon: const Icon(Icons.copy),
        label: Text(t('Copy karein', 'کاپی کریں')),
      ),
    ],
  );
}
