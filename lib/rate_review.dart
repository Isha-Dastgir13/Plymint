import 'package:flutter/material.dart';
import 'measure.dart';
import 'rates.dart';
import 'style.dart';

class RateReview extends StatefulWidget {
  const RateReview(this.preview, this.replaceCount, {super.key});
  final RatePreview preview;
  final int replaceCount;
  @override
  State<RateReview> createState() => _ReviewState();
}

class _ReviewState extends State<RateReview> {
  int? chosen;
  String t(String a, String b, String en) => tr(context, a, b, en);
  @override
  Widget build(BuildContext context) {
    final data = widget.preview;
    final list = data.options;
    final comparison = list.any((v) => v.total != null || v.issue != null);
    final n = list.length, changes = widget.replaceCount;
    final ur = isUr(context);
    final noFit = comparison && list.every((v) => v.issue != null);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Rate check karein', 'ریٹ چیک کریں', 'Review rates')),
      ),
      body: SafeArea(
        child: Bounds(
          Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                  itemCount: n + 1,
                  itemBuilder: (c, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Panel(
                          color: mint,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t(
                                  '$n rate mile',
                                  '$n ریٹ ملے',
                                  '$n ${n == 1 ? "rate" : "rates"} found',
                                ),
                                style: titleStyle,
                              ),
                              tiny,
                              Text(
                                noFit
                                    ? t(
                                        'Koi sheet fit nahi hoti. Rate save karke naap check karein.',
                                        'کوئی شیٹ موزوں نہیں۔ ریٹ محفوظ کر کے ناپ دیکھیں۔',
                                        'No sheet fits the job. Save the rates and check dimensions.',
                                      )
                                    : comparison
                                    ? t(
                                        'Kam kharcha pehle hai. Motai aur material check karke ek rate chunein. Mazdoori shamil hai.',
                                        'کم خرچ پہلے ہے۔ موٹائی اور میٹریل چیک کر کے ریٹ چنیں۔ مزدوری شامل ہے۔',
                                        'Sorted by job total including labour. Check grade and thickness before choosing a rate.',
                                      )
                                    : t(
                                        'Ek rate chunein ya saari list save karein.',
                                        'ایک ریٹ منتخب کریں یا تمام ریٹ محفوظ کریں۔',
                                        'Pick a rate for your next job or save the full list.',
                                      ),
                                style: note,
                              ),
                              if (data.jobError != null) ...[
                                tiny,
                                Text(data.jobError!.local(t)),
                              ],
                              if (list.any((r) => r.row.defaultDimensions)) ...[
                                tiny,
                                Text(
                                  t(
                                    'Size nahi tha. Har sheet 8 × 4 ft rakhi hai.',
                                    'سائز نہیں تھا۔ ہر شیٹ 8 × 4 فٹ رکھی ہے۔',
                                    'Sheet size was missing. All rows use 8 × 4 ft.',
                                  ),
                                  style: strong,
                                ),
                              ],
                              if (changes > 0) ...[
                                tiny,
                                Text(
                                  t(
                                    '$changes purane rate badlenge.',
                                    '$changes پرانے ریٹ بدلیں گے۔',
                                    '$changes matching saved ${changes == 1 ? "rate" : "rates"} will be replaced.',
                                  ),
                                  style: strong,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }
                    final v = list[i - 1], stock = v.row.stock;
                    final selected = chosen == i - 1;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Semantics(
                        selected: selected,
                        button: true,
                        child: Material(
                          color: selected ? mint : paper,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            side: BorderSide(
                              color: selected ? pine : edge,
                              width: selected ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: InkWell(
                            onTap: v.issue == null
                                ? () => setState(
                                    () => chosen = selected ? null : i - 1,
                                  )
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          stock.title(ur),
                                          style: strong,
                                        ),
                                      ),
                                      space,
                                      Icon(
                                        v.issue != null
                                            ? Icons.info_outline
                                            : selected
                                            ? Icons.check_circle
                                            : Icons.radio_button_off,
                                        color: selected ? pine : muted,
                                      ),
                                    ],
                                  ),
                                  tiny,
                                  Text(
                                    '${money(stock.price)} / ${t("sheet", "شیٹ", "sheet")}   ·   ${money(stock.fee)} / ${t("cut", "کٹ", "cut")}',
                                  ),
                                  if (v.row.squareFoot)
                                    Text(
                                      '${money(v.row.basis)} / ${t("sq ft", "مربع فٹ", "sq ft")}',
                                      style: note,
                                    ),
                                  Text(
                                    '${t("Blade", "بلیڈ", "Blade")} ${decimal(stock.kerf, mm)} mm · ${t("Kinara", "کنارہ", "Trim")} ${decimal(stock.trim, mm)} mm',
                                    style: note,
                                  ),
                                  if (v.total != null) ...[
                                    const Divider(),
                                    Wrap(
                                      spacing: 12,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          money(v.total!),
                                          style: strong.copyWith(
                                            color: pine,
                                            fontSize: 20,
                                          ),
                                          textDirection: TextDirection.ltr,
                                        ),
                                        Text(
                                          '${v.sheets} ${t("sheet", "شیٹ", v.sheets == 1 ? "sheet" : "sheets")} · ${v.cuts} ${t("cut", "کٹ", v.cuts == 1 ? "cut" : "cuts")}',
                                          style: note,
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (v.issue != null) ...[
                                    tiny,
                                    Text(
                                      v.issue!.local(t),
                                      style: TextStyle(
                                        color: Theme.of(c).colorScheme.error,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: () => Navigator.pop(context, chosen ?? -1),
                      child: Text(
                        chosen == null
                            ? t(
                                'Saare rate save karein',
                                'تمام ریٹ محفوظ کریں',
                                'Save all rates',
                              )
                            : comparison
                            ? t(
                                'Save aur hisaab',
                                'محفوظ کریں اور حساب لگائیں',
                                'Save all and calculate',
                              )
                            : t(
                                'Save aur istemal karein',
                                'محفوظ کر کے لگائیں',
                                'Save all and use selection',
                              ),
                      ),
                    ),
                    if (chosen != null)
                      TextButton(
                        onPressed: () => Navigator.pop(context, -1),
                        child: Text(
                          t(
                            'Sirf rate save karein',
                            'صرف ریٹ محفوظ کریں',
                            'Save rates only',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
