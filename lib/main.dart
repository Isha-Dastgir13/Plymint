import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'device.dart';
import 'dialogs.dart';
import 'measure.dart';
import 'planner.dart';
import 'quote.dart';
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
    locale: Locale(widget.library.ur ? 'ur' : 'en'),
    supportedLocales: const [Locale('en'), Locale('ur')],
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
  bool rotate = false, recording = false, busy = false;
  int page = 0;
  String? error;
  Library get lib => widget.library;
  bool get ur => lib.ur;
  String t(String a, String b) => ur ? b : a;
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
      final text = await Device.listen();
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
              )
            : t(
                'Phone ka Urdu voice input nahi khula. Keyboard ya + Tukra use karein.',
                'فون کا اردو وائس ان پٹ نہیں کھلا۔ کی بورڈ سے لکھیں یا ٹکڑا شامل کریں۔',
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
      info(t('List bohat lambi hai.', 'فہرست بہت لمبی ہے۔'));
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
        ),
        t('Haan', 'ہاں'),
      );
      if (!mounted || !ok) return;
    }
    setState(() {
      input.text = example ? (ur ? demoUr : demo) : '';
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
        t('“$name” ko badal dein؟', '”$name“ بدل دیں؟'),
        t('Badlein', 'بدلیں'),
      );
      if (!ok || !mounted) return;
    } else if (entries.length >= 50) {
      info(
        t('Pehle ek purani entry hata dein.', 'پہلے ایک پرانی اندراج ہٹا دیں۔'),
      );
      return;
    }
    setState(() {
      entries.remove(name);
      entries[name] = item;
    });
    await store(t('Save ho gaya.', 'محفوظ ہو گیا۔'));
  }

  Future<void> saveRate() async {
    final s = await stockEditor(context, stock, saving: true);
    if (s == null || !mounted) return;
    await saveEntry(lib.rates, t('Rate ka naam', 'ریٹ کا نام'), s.title(ur), s);
  }

  Future<void> saveJob(Job job) async {
    await saveEntry(lib.jobs, t('Kaam save karein', 'کام محفوظ کریں'), '', job);
  }

  Future<void> remove<T>(Map<String, T> entries, String key) async {
    if (!await confirm(
          context,
          t('“$key” hata dein?', '”$key“ ہٹا دیں؟'),
          t('Hata dein', 'ہٹا دیں'),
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
            ),
            t('Kholein', 'کھولیں'),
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
          () =>
              error = t('Naap aur rate check karein.', 'ناپ اور ریٹ چیک کریں۔'),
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
                      t('Tukron ke naap', 'ٹکڑوں کے ناپ'),
                      style: strong,
                    ),
                  ),
                  TextButton(
                    onPressed: () => reset(example: true),
                    child: Text(t('Misaal', 'مثال')),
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
                  hintText: ur ? demoUr : demo,
                  counterText: '',
                  fillColor: base,
                ),
              ),
              tiny,
              Text(
                t(
                  'Har line mein tadaad, naam aur naap likhein.',
                  'ہر سطر میں تعداد، نام اور ناپ لکھیں۔',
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
                        label: Text(t('Tukra', 'ٹکڑا شامل کریں')),
                      ),
                    ),
                  ),
                  if (hasText)
                    IconButton(
                      tooltip: t('Saaf karein', 'صاف کریں'),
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
                      t('Sheet aur rate', 'شیٹ اور ریٹ'),
                      style: strong,
                    ),
                  ),
                  TextButton(
                    onPressed: () => go(1),
                    child: Text(t('Mere rate', 'میرے ریٹ')),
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
                              '${t("Blade", "بلیڈ")} ${decimal(stock.kerf, mm)} mm  ·  ${t("Kinara", "کنارہ")} ${decimal(stock.trim, mm)} mm',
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
                              )
                            : '${money(stock.price)} / ${t("sheet", "شیٹ")}   ·   ${money(stock.fee)} / ${t("cut", "کٹ")}',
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
                  labelText: t('Kul mazdoori (Rs)', 'کل مزدوری (روپے)'),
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
          rates ? t('Mere rate', 'میرے ریٹ') : t('Mere kaam', 'میرے کام'),
          style: titleStyle,
        ),
        tiny,
        Text(
          rates
              ? t(
                  'Apne rate yahan rakhein. Hisaab ke baad doosri sheet ka kharcha bhi dekh sakte hain.',
                  'اپنے ریٹ یہاں رکھیں۔ حساب کے بعد دوسری شیٹ کا خرچہ بھی دیکھ سکتے ہیں۔',
                )
              : t(
                  'Save kiye hue kaam isi phone par milenge.',
                  'محفوظ کیے ہوئے کام اسی فون پر ملیں گے۔',
                ),
          style: note,
        ),
        gap,
        if (rates)
          FilledButton.icon(
            onPressed: saveRate,
            icon: const Icon(Icons.add),
            label: Text(t('Rate save karein', 'ریٹ محفوظ کریں')),
          ),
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
                        )
                      : t(
                          'Hisaab ke baad Save dabayein.',
                          'حساب کے بعد محفوظ کریں دبائیں۔',
                        ),
                  style: strong,
                  textAlign: TextAlign.center,
                ),
                tiny,
                TextButton(
                  onPressed: () => go(0),
                  child: Text(t('Naya kaam', 'نیا کام')),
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
                        tooltip: t('Hata dein', 'ہٹا دیں'),
                        onPressed: () => remove(lib.rates, e.key),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  Text(e.value.title(ur), style: note),
                  Text(
                    '${money(e.value.price)} / ${t("sheet", "شیٹ")}    ${money(e.value.fee)} / ${t("cut", "کٹ")}',
                  ),
                  TextButton(
                    onPressed: () {
                      stock = e.value;
                      go(0);
                    },
                    child: Text(t('Ye rate lagayein', 'یہ ریٹ لگائیں')),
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
                        tooltip: t('Hata dein', 'ہٹا دیں'),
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
                    child: Text(t('Kaam kholein', 'کام کھولیں')),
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
            child: OutlinedButton(
              onPressed: () {
                lib.ur = !ur;
                error = null;
                widget.rebuild();
                store();
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: edge),
                backgroundColor: paper,
              ),
              child: Text(
                t('اردو', 'Roman Urdu'),
                style: const TextStyle(fontSize: 16),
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
                        label: Text(t('Hisaab lagayein', 'حساب لگائیں')),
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
                  label: t('Naya kaam', 'نیا کام'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.layers_outlined),
                  selectedIcon: const Icon(Icons.layers_rounded, color: pine),
                  label: t('Mere rate', 'میرے ریٹ'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.folder_outlined),
                  selectedIcon: const Icon(Icons.folder_rounded, color: pine),
                  label: t('Mere kaam', 'میرے کام'),
                ),
              ],
            ),
    );
  }
}
