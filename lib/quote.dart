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
  bool get english => widget.lib.english;
  String t(String a, String b, String en) => english
      ? en
      : ur
      ? b
      : a;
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
            t(
              'Doosri sheet ka hisaab',
              'دوسری شیٹ کا حساب',
              'Compare another sheet',
            ),
            style: titleStyle,
          ),
          tiny,
          Text(
            t(
              'Naap aur mazdoori wahi rahenge.',
              'ناپ اور مزدوری وہی رہیں گے۔',
              'Measurements and labour stay the same.',
            ),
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
            child: Text(
              t('Khud rate daalein', 'خود ریٹ ڈالیں', 'Enter a different rate'),
            ),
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
              '${alt.sheets.length} ${t("sheet", "شیٹ", alt.sheets.length == 1 ? 'sheet' : 'sheets')} · ${alt.cuts} ${t("cut", "کٹ", alt.cuts == 1 ? 'cut' : 'cuts')}',
              style: note,
            ),
            gap,
            Panel(
              child: Column(
                children: [
                  if (p.priced)
                    line(
                      t('Pehla andaza', 'پہلا تخمینہ', 'Original estimate'),
                      money(p.total),
                    ),
                  line(
                    t('Naya andaza', 'نیا تخمینہ', 'New estimate'),
                    money(alt.total),
                  ),
                  if (p.priced) ...[
                    const Divider(),
                    Text(
                      diff == 0
                          ? t('Rate barabar hai', 'قیمت برابر ہے', 'Same total')
                          : '${money(diff.abs())} ${diff < 0 ? t("kam", "کم", 'less') : t("zyada", "زیادہ", 'more')}',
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
                'Check the material and thickness before switching.',
              ),
              style: note,
            ),
            gap,
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                t('Ye rate lagayein', 'یہ ریٹ لگائیں', 'Use this rate'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('Wapas', 'واپس', 'Back')),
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
                ? t('Kul andaza', 'کل تخمینہ', 'Estimated total')
                : t('Sheet ka istemal', 'شیٹ کا استعمال', 'Sheet utilisation'),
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
              stat(
                p.sheets.length,
                t('Sheet', 'شیٹ', p.sheets.length == 1 ? 'Sheet' : 'Sheets'),
              ),
              stat(
                p.quantity,
                t('Tukray', 'ٹکڑے', p.quantity == 1 ? 'Piece' : 'Pieces'),
              ),
              stat(p.cuts, t('Cuts', 'کٹ', p.cuts == 1 ? 'Cut' : 'Cuts')),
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
                    'Sheet ${index + 1} / ${p.sheets.length}',
                  ),
                  style: strong,
                ),
              ),
              IconButton(
                tooltip: t('Pichli sheet', 'پچھلی شیٹ', 'Previous sheet'),
                onPressed: index > 0 ? () => page(index - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: t('Agli sheet', 'اگلی شیٹ', 'Next sheet'),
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
              'The striped area is unused. Pinch to zoom.',
            ),
            style: note,
          ),
          if (count > 0 && step == null)
            TextButton.icon(
              onPressed: () => setState(() => cut = 0),
              icon: const Icon(Icons.straighten),
              label: Text(
                t(
                  'Cut ki tarteeb dekhein',
                  'کٹ کی ترتیب دیکھیں',
                  'Show cutting steps',
                ),
              ),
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
                          '${t("Cut", "کٹ", 'Cut')} ${cut! + 1} / $count',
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
                    '${t("Tukra", "ٹکڑا", 'Add piece')} ${dim(step.l, ur)} × ${dim(step.w, ur)}',
                    style: note,
                  ),
                  Text(
                    '${step.along ? t("Baayein se", "بائیں سے", 'From left') : t("Oopar se", "اوپر سے", 'From top')} ${dim(step.distance, ur)}',
                    style: strong,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: cut! > 0
                            ? () => setState(() => cut = cut! - 1)
                            : null,
                        child: Text(t('Pichla', 'پچھلا', 'Previous')),
                      ),
                      TextButton(
                        onPressed: cut! + 1 < count
                            ? () => setState(() => cut = cut! + 1)
                            : null,
                        child: Text(t('Agla', 'اگلا', 'Next')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const Divider(),
          Text(t('Saare tukray', 'تمام ٹکڑے', 'All pieces'), style: strong),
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
              'Blade ${decimal(s.kerf, mm)} mm · Edge trim ${decimal(s.trim, mm)} mm. Check sizes and orientation before cutting.',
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
            t('Aap ka hisaab', 'آپ کا حساب', 'Your estimate'),
            style: strong.copyWith(fontSize: 19),
          ),
          actions: [
            TextButton(
              onPressed: () => widget.saveJob(p.job),
              child: Text(t('Save', 'محفوظ کریں', 'Save')),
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
                                  '${t("Sheet", "شیٹ", 'Sheet')} × ${p.sheets.length}',
                                  money(s.price * p.sheets.length),
                                ),
                                line(
                                  '${t("Cut", "کٹ", 'Cut')} × ${p.cuts}',
                                  money(p.cuts * s.fee),
                                ),
                                line(
                                  t('Mazdoori', 'مزدوری', 'Labour'),
                                  money(p.job.labor),
                                ),
                                const Divider(),
                                Text(
                                  t(
                                    'Tax, delivery aur finishing alag hain.',
                                    'ٹیکس، ڈیلیوری اور فنشنگ الگ ہیں۔',
                                    'Tax, delivery and finishing are extra.',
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
                              'Enter a sheet price to calculate the total and share on WhatsApp.',
                            ),
                            style: note,
                          ),
                        TextButton.icon(
                          onPressed: compare,
                          icon: const Icon(Icons.compare_arrows),
                          label: Text(
                            t(
                              'Doosri sheet ka hisaab',
                              'دوسری شیٹ کا حساب',
                              'Compare another sheet',
                            ),
                          ),
                        ),
                        layout(),
                        gap,
                        OutlinedButton.icon(
                          onPressed: () => Navigator.pop(context, s),
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(
                            t('Naap badlein', 'ناپ بدلیں', 'Edit measurements'),
                          ),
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
                          ? () => sheet(
                              context,
                              Draft(p.message(ur, english: english)),
                            )
                          : compare,
                      icon: Icon(
                        p.priced
                            ? Icons.chat_bubble_outline_rounded
                            : Icons.sell_outlined,
                      ),
                      label: Text(
                        p.priced
                            ? t(
                                'WhatsApp ka paigham',
                                'واٹس ایپ پیغام',
                                'WhatsApp draft',
                              )
                            : t('Rate daalein', 'ریٹ ڈالیں', 'Add a price'),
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
  String t(String a, String b, String en) => tr(context, a, b, en);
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
            'WhatsApp is unavailable. Copy the message to share it.',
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
      Text(
        t('Paigham check karein', 'پیغام چیک کریں', 'Review your message'),
        style: titleStyle,
      ),
      gap,
      Panel(child: SelectableText(widget.text)),
      tiny,
      Text(
        status ??
            t(
              'WhatsApp mein aap khud contact chunein aur bhejein.',
              'واٹس ایپ میں آپ خود رابطہ چنیں اور بھیجیں۔',
              'Choose the contact and send the message yourself in WhatsApp.',
            ),
        style: note,
      ),
      gap,
      FilledButton.icon(
        onPressed: busy ? null : send,
        icon: const Icon(Icons.open_in_new),
        label: Text(t('WhatsApp kholein', 'واٹس ایپ کھولیں', 'Open WhatsApp')),
      ),
      TextButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: widget.text));
          if (mounted) {
            setState(
              () => status = t('Copy ho gaya.', 'کاپی ہو گیا۔', 'Copied.'),
            );
          }
        },
        icon: const Icon(Icons.copy),
        label: Text(t('Copy karein', 'کاپی کریں', 'Copy')),
      ),
    ],
  );
}
