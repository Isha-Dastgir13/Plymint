import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'device.dart';
import 'dialogs.dart';
import 'measure.dart';
import 'planner.dart';
import 'quote.dart';
import 'rate_file.dart';
import 'rates.dart';
import 'rate_review.dart';
import 'style.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final library = Library();
  await library.load();
  runApp(Plymint(library));
}

class Plymint extends StatefulWidget {
  const Plymint(this.library, {super.key});
  final Library library;
  @override
  State<Plymint> createState() => _PlymintState();
}

class _PlymintState extends State<Plymint> {
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Plymint',
    debugShowCheckedModeBanner: false,
    theme: theme(),
    locale: widget.library.locale,
    supportedLocales: const [Locale('en'), Locale('ur'), Locale('en', 'PK')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Workshop(widget.library, () => setState(() {})),
  );
}

class Workshop extends StatefulWidget {
  const Workshop(this.library, this.rebuild, {super.key});
  final Library library;
  final VoidCallback rebuild;
  @override
  State<Workshop> createState() => _WorkshopState();
}

class _WorkshopState extends State<Workshop> {
  final input = TextEditingController(),
      labor = TextEditingController(),
      scroll = ScrollController();
  Stock stock = const Stock();
  bool rotate = false, recording = false, busy = false, importing = false;
  int page = 0;
  String? error;
  Library get lib => widget.library;
  bool get ur => lib.ur;
  bool get english => lib.english;
  String t(String a, String b, String en) => english
      ? en
      : ur
      ? b
      : a;
  @override
  void dispose() {
    input.dispose();
    labor.dispose();
    scroll.dispose();
    super.dispose();
  }

  void info(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void go(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      page = i;
      error = null;
    });
  }

  Future<void> store([String? success]) async {
    final ok = await lib.store();
    if (!mounted) return;
    if (!ok) {
      info(
        t(
          'Phone par save nahi hua. Abhi sirf is session mein hai.',
          'فون پر محفوظ نہیں ہوا۔ ابھی صرف اس سیشن میں ہے۔',
          'Could not save to this phone. Changes will last for this session only.',
        ),
      );
    } else if (success != null) {
      info(success);
    }
  }

  Future<void> speak() async {
    if (recording) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => recording = true);
    try {
      final text = await Device.listen(english: english);
      if (!mounted || text == null) return;
      setState(() => recording = false);
      append(await reviewVoice(context, text));
    } on PlatformException catch (e) {
      if (!mounted) return;
      info(
        e.code == 'NO_TEXT'
            ? t(
                'Awaaz samajh nahi aayi. Dobara bolein.',
                'آواز سمجھ نہیں آئی۔ دوبارہ بولیں۔',
                'Could not hear that. Try again.',
              )
            : t(
                'Phone ka Urdu voice input nahi khula. Keyboard ya + Tukra use karein.',
                'فون کا اردو وائس ان پٹ نہیں کھلا۔ کی بورڈ سے لکھیں یا ٹکڑا شامل کریں۔',
                'Voice input is unavailable. Type your measurements or tap Add piece.',
              ),
      );
    } finally {
      if (mounted) setState(() => recording = false);
    }
  }

  void append(String? value) {
    if (!mounted || value == null) return;
    final next = [
      if (input.text.trim().isNotEmpty) input.text.trim(),
      value,
    ].join('\n');
    if (next.length > 24000) {
      info(
        t(
          'List bohat lambi hai.',
          'فہرست بہت لمبی ہے۔',
          'The list is too long.',
        ),
      );
      return;
    }
    setState(() {
      input.text = next;
      error = null;
    });
  }

  Future<void> reset({bool example = false}) async {
    if (input.text.trim().isNotEmpty || labor.text.trim().isNotEmpty) {
      final ok = await confirm(
        context,
        t(
          'Maujooda naap aur mazdoori hata dein?',
          'موجودہ ناپ اور مزدوری ہٹا دیں؟',
          'Clear the current measurements and labour charge?',
        ),
        t('Haan', 'ہاں', 'Yes'),
      );
      if (!mounted || !ok) return;
    }
    setState(() {
      input.text = example
          ? (english
                ? demoEn
                : ur
                ? demoUr
                : demo)
          : '';
      labor.clear();
      rotate = false;
      error = null;
    });
  }

  Future<void> editStock() async {
    final result = await stockEditor(context, stock);
    if (mounted && result != null) {
      setState(() {
        stock = result;
        error = null;
      });
    }
  }

  Future<void> saveEntry<T>(
    Map<String, T> entries,
    String title,
    String proposed,
    T item,
  ) async {
    final name = await askName(context, title, proposed);
    if (name == null || !mounted) return;
    if (entries.containsKey(name)) {
      final ok = await confirm(
        context,
        t('“$name” ko badal dein؟', '”$name“ بدل دیں؟', 'Replace “$name”?'),
        t('Badlein', 'بدلیں', 'Replace'),
      );
      if (!ok || !mounted) return;
    } else if (entries.length >= 50) {
      info(
        t(
          'Pehle ek purani entry hata dein.',
          'پہلے ایک پرانی اندراج ہٹا دیں۔',
          'Remove an old entry first.',
        ),
      );
      return;
    }
    setState(() {
      entries.remove(name);
      entries[name] = item;
    });
    await store(t('Save ho gaya.', 'محفوظ ہو گیا۔', 'Saved on this phone.'));
  }

  Future<void> saveRate() async {
    final s = await stockEditor(context, stock, saving: true);
    if (s == null || !mounted) return;
    await saveEntry(
      lib.rates,
      t('Rate ka naam', 'ریٹ کا نام', 'Name this rate'),
      s.title(ur),
      s,
    );
  }

  Future<void> downloadSample() async {
    try {
      if (await Device.saveTemplate(templateCsv)) {
        info(
          t(
            'Sample file save ho gayi.',
            'مثال کی فائل محفوظ ہو گئی۔',
            'Sample CSV saved.',
          ),
        );
      }
    } on PlatformException {
      info(
        t(
          'File save nahi hui.',
          'فائل محفوظ نہیں ہوئی۔',
          'Could not save the sample file.',
        ),
      );
    }
  }

  Future<void> importFile() async {
    if (importing || busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => importing = true);
    try {
      final bytes = await Device.pickRates();
      if (bytes == null || !mounted) return;
      final preview = await compute(previewRates, (
        bytes: bytes,
        raw: input.text,
        rotate: rotate,
        labour: labor.text,
      ));
      if (!mounted) return;
      final merged = mergeRates(lib.rates, preview.options);
      final replaced =
          lib.rates.length + preview.options.length - merged.length;
      final which = await Navigator.of(context).push<int>(
        MaterialPageRoute(builder: (_) => RateReview(preview, replaced)),
      );
      if (which == null || !mounted) return;
      if (replaced > 0) {
        final ok = await confirm(
          context,
          t(
            '$replaced purane rate badal dein?',
            '$replaced پرانے ریٹ بدل دیں؟',
            'Replace $replaced matching saved ${replaced == 1 ? "rate" : "rates"}?',
          ),
          t('Badlein', 'بدلیں', 'Replace'),
        );
        if (!mounted || !ok) return;
      }
      final old = lib.rates;
      lib.rates = merged;
      if (!await lib.store()) {
        lib.rates = old;
        throw const Problem(
          'Rate save nahi hue. Purani list wahi hai.',
          'ریٹ محفوظ نہیں ہوئے۔ پرانی فہرست تبدیل نہیں ہوئی۔',
          'Could not save. Your previous rates are unchanged.',
        );
      }
      if (!mounted) return;
      setState(() {
        error = null;
      });
      if (which == -1) {
        go(1);
        info(
          t(
            'Rate save ho gaye.',
            'ریٹ محفوظ ہو گئے۔',
            'Rates saved on this phone.',
          ),
        );
      } else {
        final choice = preview.options[which];
        stock = choice.row.stock;
        go(0);
        if (choice.total != null) {
          await run();
        } else {
          info(t('Rate laga diya.', 'ریٹ لگا دیا۔', 'Rate applied.'));
        }
      }
    } on PlatformException catch (e) {
      info(
        e.code == 'SIZE'
            ? bigFile.local(t)
            : t(
                'File nahi khuli. Doosri file chunein.',
                'فائل نہیں کھلی۔ دوسری فائل منتخب کریں۔',
                'Unable to open the document. Choose another file.',
              ),
      );
    } on Problem catch (e) {
      info(e.local(t));
    } catch (_) {
      info(invalidFile.local(t));
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Widget importPanel() => Panel(
    color: mint,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.table_chart_outlined, color: pine),
            space,
            Expanded(
              child: Text(
                t('Excel ya CSV', 'ایکسل یا CSV', 'Excel or CSV'),
                style: strong,
              ),
            ),
          ],
        ),
        tiny,
        Text(
          t(
            'Pehli sheet par Material aur Sheet_price likhein. Rate_per_sqft bhi chalega. 50 rate tak.',
            'پہلی شیٹ پر Material اور Sheet_price لکھیں۔ Rate_per_sqft بھی استعمال کر سکتے ہیں۔ 50 ریٹ تک۔',
            'Use Material and Sheet_price or Rate_per_sqft on the first sheet. Up to 50 rates.',
          ),
          style: note,
        ),
        tiny,
        Text(
          t(
            'Size na ho to 8 × 4 ft, blade 3 mm, kinara aur cut fee 0. File phone par hi parhi jayegi.',
            'سائز نہ ہو تو 8 × 4 فٹ، بلیڈ 3 ملی میٹر، کنارہ اور کٹ فیس صفر۔ فائل فون پر پڑھی جائے گی۔',
            'Defaults are 8 × 4 ft, a 3 mm blade, zero trim and no cutting fee. Processing stays on this phone.',
          ),
          style: note,
        ),
        gap,
        FilledButton.icon(
          onPressed: importing ? null : importFile,
          icon: importing
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.file_open_outlined),
          label: Text(
            t('Rate sheet kholein', 'ریٹ شیٹ کھولیں', 'Import rate sheet'),
          ),
        ),
        TextButton.icon(
          onPressed: importing ? null : downloadSample,
          icon: const Icon(Icons.download_outlined),
          label: Text(t('Sample CSV lein', 'نمونہ CSV لیں', 'Save sample CSV')),
        ),
      ],
    ),
  );

  Future<void> saveJob(Job job) async {
    await saveEntry(
      lib.jobs,
      t('Kaam save karein', 'کام محفوظ کریں', 'Save job'),
      '',
      job,
    );
  }

  Future<void> remove<T>(Map<String, T> entries, String key) async {
    if (!await confirm(
          context,
          t('“$key” hata dein?', '”$key“ ہٹا دیں؟', 'Remove “$key”?'),
          t('Hata dein', 'ہٹا دیں', 'Remove'),
        ) ||
        !mounted) {
      return;
    }
    setState(() => entries.remove(key));
    await store();
  }

  Future<void> openJob(Job j) async {
    if (input.text.trim().isNotEmpty || labor.text.trim().isNotEmpty) {
      if (!await confirm(
            context,
            t(
              'Is kaam ki jagah saved kaam kholein?',
              'اس کام کی جگہ محفوظ کام کھولیں؟',
              'Replace your current measurements with this saved job?',
            ),
            t('Kholein', 'کھولیں', 'Open'),
          ) ||
          !mounted) {
        return;
      }
    }
    input.text = j.raw;
    stock = j.stock;
    rotate = j.rotate;
    labor.text = rateField(j.labor);
    go(0);
  }

  Future<void> run() async {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final job = Job(
        input.text.trim(),
        stock,
        rotate: rotate,
        labor: amount(labor.text),
      );
      final plan = await compute(calculate, job);
      if (!mounted) return;
      final chosen = await Navigator.of(context).push<Stock>(
        MaterialPageRoute(builder: (_) => Quote(plan, lib, saveJob)),
      );
      if (mounted && chosen != null) setState(() => stock = chosen);
    } on Problem catch (e) {
      if (mounted) setState(() => error = e.local(t));
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Naap aur rate check karein.',
            'ناپ اور ریٹ چیک کریں۔',
            'Check the measurements and rates.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget editor() {
    final hasText = input.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VoiceBanner(talk: speak, busy: recording),
        tiny,
        Text(
          t(
            'Awaaz phone ka speech service sunta hai. Internet lag sakta hai.',
            'آواز فون کی اسپیچ سروس سنتی ہے۔ انٹرنیٹ درکار ہو سکتا ہے۔',
            'Your phone handles speech recognition and may need internet access.',
          ),
          style: note,
        ),
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t('Tukron ke naap', 'ٹکڑوں کے ناپ', 'Measurements'),
                      style: strong,
                    ),
                  ),
                  TextButton(
                    onPressed: () => reset(example: true),
                    child: Text(t('Misaal', 'مثال', 'Example')),
                  ),
                ],
              ),
              TextField(
                key: const ValueKey('parts'),
                controller: input,
                minLines: 3,
                maxLines: 7,
                maxLength: 24000,
                keyboardType: TextInputType.multiline,
                textDirection: RegExp('[ا-ے]').hasMatch(input.text)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                textAlign: ur && !hasText ? TextAlign.right : TextAlign.start,
                onChanged: (_) => setState(() => error = null),
                decoration: InputDecoration(
                  hintText: english
                      ? demoEn
                      : ur
                      ? demoUr
                      : demo,
                  counterText: '',
                  fillColor: base,
                ),
              ),
              tiny,
              Text(
                t(
                  'Har line mein tadaad, naam aur naap likhein.',
                  'ہر سطر میں تعداد، نام اور ناپ لکھیں۔',
                  'Enter quantity, name and dimensions on each line.',
                ),
                style: note,
              ),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () async => append(await addPart(context)),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(t('Tukra', 'ٹکڑا شامل کریں', 'Add piece')),
                      ),
                    ),
                  ),
                  if (hasText)
                    IconButton(
                      tooltip: t('Saaf karein', 'صاف کریں', 'Clear job'),
                      onPressed: reset,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: muted,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t('Sheet aur rate', 'شیٹ اور ریٹ', 'Sheet and rates'),
                      style: strong,
                    ),
                  ),
                  TextButton(
                    onPressed: () => go(1),
                    child: Text(t('Mere rate', 'میرے ریٹ', 'My rates')),
                  ),
                ],
              ),
              InkWell(
                onTap: editStock,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.layers_outlined, color: pine),
                      ),
                      space,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stock.title(ur),
                              style: strong.copyWith(fontSize: 15),
                            ),
                            Text(
                              '${t("Blade", "بلیڈ", 'Blade')} ${decimal(stock.kerf, mm)} mm  ·  ${t("Kinara", "کنارہ", 'Trim')} ${decimal(stock.trim, mm)} mm',
                              style: note,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit_outlined, size: 21, color: pine),
                    ],
                  ),
                ),
              ),
              const Divider(),
              InkWell(
                onTap: editStock,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        stock.price == 0
                            ? t(
                                'Rate daalein (optional)',
                                'ریٹ لکھیں (اختیاری)',
                                'Enter prices (optional)',
                              )
                            : '${money(stock.price)} / ${t("sheet", "شیٹ", 'sheet')}   ·   ${money(stock.fee)} / ${t("cut", "کٹ", 'cut')}',
                        style: const TextStyle(
                          color: pine,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: pine),
                  ],
                ),
              ),
              gap,
              TextField(
                controller: labor,
                textDirection: TextDirection.ltr,
                maxLength: 15,
                decoration: InputDecoration(
                  labelText: t(
                    'Kul mazdoori (Rs)',
                    'کل مزدوری (روپے)',
                    'Total labour (Rs)',
                  ),
                  counterText: '',
                  hintText: '0',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() => error = null),
              ),
              tiny,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  t(
                    'Tukray 90° ghuma sakte hain',
                    'ٹکڑے ۹۰ درجے گھما سکتے ہیں',
                    'Allow pieces to rotate 90°',
                  ),
                  style: note.copyWith(color: ink, fontSize: 14),
                ),
                value: rotate,
                onChanged: (v) => setState(() {
                  rotate = v;
                  error = null;
                }),
              ),
            ],
          ),
        ),
        gap,
        Text(
          t(
            'Rate khaali hon to sirf cutting plan milega.',
            'ریٹ خالی ہوں تو صرف کٹنگ پلان ملے گا۔',
            'Leave prices blank for a cutting plan only.',
          ),
          style: note,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget saved() {
    final rates = page == 1;
    final empty = rates ? lib.rates.isEmpty : lib.jobs.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          rates
              ? t('Mere rate', 'میرے ریٹ', 'My rates')
              : t('Mere kaam', 'میرے کام', 'My jobs'),
          style: titleStyle,
        ),
        tiny,
        Text(
          rates
              ? t(
                  'Apne rate yahan rakhein. Hisaab ke baad doosri sheet ka kharcha bhi dekh sakte hain.',
                  'اپنے ریٹ یہاں رکھیں۔ حساب کے بعد دوسری شیٹ کا خرچہ بھی دیکھ سکتے ہیں۔',
                  'Import your price list or save a single rate. Compare costs for the same measurements.',
                )
              : t(
                  'Save kiye hue kaam isi phone par milenge.',
                  'محفوظ کیے ہوئے کام اسی فون پر ملیں گے۔',
                  'Jobs you save are stored on this phone.',
                ),
          style: note,
        ),
        gap,
        if (rates) ...[
          importPanel(),
          gap,
          OutlinedButton.icon(
            onPressed: saveRate,
            icon: const Icon(Icons.add),
            label: Text(t('Rate save karein', 'ریٹ محفوظ کریں', 'Save rate')),
          ),
        ],
        if (empty) ...[
          gap,
          Panel(
            padding: 28,
            child: Column(
              children: [
                Icon(
                  rates ? Icons.layers_outlined : Icons.folder_open_outlined,
                  size: 45,
                  color: pine,
                ),
                gap,
                Text(
                  rates
                      ? t(
                          'Abhi koi rate save nahi hua.',
                          'ابھی کوئی ریٹ محفوظ نہیں ہوا۔',
                          'No saved rates yet.',
                        )
                      : t(
                          'Hisaab ke baad Save dabayein.',
                          'حساب کے بعد محفوظ کریں دبائیں۔',
                          'Tap Save after calculating a job.',
                        ),
                  style: strong,
                  textAlign: TextAlign.center,
                ),
                tiny,
                TextButton(
                  onPressed: () => go(0),
                  child: Text(t('Naya kaam', 'نیا کام', 'New job')),
                ),
              ],
            ),
          ),
        ],
        if (rates)
          for (final e in lib.rates.entries.toList().reversed) ...[
            gap,
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(e.key, style: strong)),
                      IconButton(
                        tooltip: t('Hata dein', 'ہٹا دیں', 'Remove'),
                        onPressed: () => remove(lib.rates, e.key),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  Text(e.value.title(ur), style: note),
                  Text(
                    '${money(e.value.price)} / ${t("sheet", "شیٹ", 'sheet')}    ${money(e.value.fee)} / ${t("cut", "کٹ", 'cut')}',
                  ),
                  TextButton(
                    onPressed: () {
                      stock = e.value;
                      go(0);
                    },
                    child: Text(
                      t('Ye rate lagayein', 'یہ ریٹ لگائیں', 'Use this rate'),
                    ),
                  ),
                ],
              ),
            ),
          ]
        else
          for (final e in lib.jobs.entries.toList().reversed) ...[
            gap,
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(e.key, style: strong)),
                      IconButton(
                        tooltip: t('Hata dein', 'ہٹا دیں', 'Remove'),
                        onPressed: () => remove(lib.jobs, e.key),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  Text(e.value.stock.title(ur), style: note),
                  tiny,
                  Text(
                    e.value.raw,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  TextButton(
                    onPressed: () => openJob(e.value),
                    child: Text(t('Kaam kholein', 'کام کھولیں', 'Open job')),
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        title: const Brand(),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 14),
            child: PopupMenuButton<String>(
              tooltip: 'Language / زبان',
              onSelected: (code) {
                lib.language = code;
                error = null;
                widget.rebuild();
                store();
              },
              initialValue: lib.language,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'roman', child: Text('Roman Urdu')),
                PopupMenuItem(value: 'ur', child: Text('اردو')),
                PopupMenuItem(value: 'en', child: Text('English')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: paper,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: edge),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.language_rounded, size: 18, color: pine),
                    const SizedBox(width: 6),
                    Text(
                      t('Roman Urdu', 'اردو', 'English'),
                      style: const TextStyle(
                        color: pine,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Icon(
                      Icons.arrow_drop_down_rounded,
                      color: pine,
                      size: 19,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Bounds(
          Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: page == 0 ? editor() : saved(),
                ),
              ),
              if (page == 0)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null) ...[
                        Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        tiny,
                      ],
                      FilledButton.icon(
                        onPressed: busy ? null : run,
                        icon: busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.grid_view_rounded),
                        label: Text(
                          t('Hisaab lagayein', 'حساب لگائیں', 'Calculate'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: typing
          ? null
          : NavigationBar(
              selectedIndex: page,
              onDestinationSelected: go,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.space_dashboard_outlined),
                  selectedIcon: const Icon(
                    Icons.space_dashboard_rounded,
                    color: pine,
                  ),
                  label: t('Naya kaam', 'نیا کام', 'New job'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.layers_outlined),
                  selectedIcon: const Icon(Icons.layers_rounded, color: pine),
                  label: t('Mere rate', 'میرے ریٹ', 'My rates'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.folder_outlined),
                  selectedIcon: const Icon(Icons.folder_rounded, color: pine),
                  label: t('Mere kaam', 'میرے کام', 'My jobs'),
                ),
              ],
            ),
    );
  }
}
