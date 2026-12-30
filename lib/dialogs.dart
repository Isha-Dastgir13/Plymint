import 'package:flutter/material.dart';
import 'planner.dart';
import 'measure.dart';
import 'style.dart';

Future<bool> confirm(BuildContext c, String text, String yes) =>
    showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(text, style: strong),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr(ctx, 'Wapas', 'واپس', 'Back')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    ).then((v) => v ?? false);

Future<T?> sheet<T>(BuildContext c, Widget body) => showModalBottomSheet<T>(
  context: c,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: base,
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        child: body,
      ),
    ),
  ),
);

class Editor<T> extends StatefulWidget {
  const Editor({
    super.key,
    required this.title,
    required this.fields,
    required this.accept,
    required this.parseFields,
    this.words = const {},
    this.units = false,
    this.hint,
  });
  final String title, accept;
  final Map<String, String> fields;
  final Set<int> words;
  final bool units;
  final String? hint;
  final T Function(List<String>, String) parseFields;
  @override
  State<Editor<T>> createState() => _EditorState<T>();
}

class _EditorState<T> extends State<Editor<T>> {
  late final fields = widget.fields.values
      .map((v) => TextEditingController(text: v))
      .toList();
  String unit = 'ft';
  String? error;
  @override
  void dispose() {
    for (final c in fields) {
      c.dispose();
    }
    super.dispose();
  }

  void done() {
    try {
      final result = widget.parseFields(
        fields.map((v) => v.text.trim()).toList(),
        unit,
      );
      Navigator.pop(context, result);
    } on Problem catch (e) {
      setState(() => error = tr(context, e.roman, e.urdu, e.english));
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b, String en) => tr(context, a, b, en);
    Widget field(int i) {
      final words = widget.words.contains(i);
      return TextField(
        controller: fields[i],
        decoration: InputDecoration(
          labelText: widget.fields.keys.elementAt(i),
          counterText: '',
        ),
        maxLength: words ? 60 : 16,
        textDirection: words ? null : TextDirection.ltr,
        textInputAction: i == fields.length - 1
            ? TextInputAction.done
            : TextInputAction.next,
        keyboardType: words || widget.units
            ? TextInputType.text
            : const TextInputType.numberWithOptions(decimal: true),
        onSubmitted: i == fields.length - 1 ? (_) => done() : null,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: titleStyle),
        if (widget.hint != null) ...[tiny, Text(widget.hint!, style: note)],
        gap,
        for (int i = 0; i < fields.length; i++)
          if (i == 0 ||
              fields.length.isOdd && i.isOdd ||
              fields.length.isEven && i >= 2 && i.isEven ||
              fields.length.isEven && i == 1) ...[
            if (i != 0 &&
                (fields.length.isOdd || i >= 2) &&
                i + 1 < fields.length)
              Row(
                children: [
                  Expanded(child: field(i)),
                  space,
                  Expanded(child: field(i + 1)),
                ],
              )
            else
              field(i),
            gap,
          ],
        if (widget.units) ...[
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'ft', label: Text(t('Foot', 'فٹ', 'Feet'))),
              ButtonSegment(
                value: 'in',
                label: Text(t('Inch', 'انچ', 'Inches')),
              ),
              ButtonSegment(
                value: 'mm',
                label: Text(t('mm', 'ملی میٹر', 'mm')),
              ),
            ],
            selected: {unit},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => unit = s.first),
          ),
          gap,
        ],
        if (error != null) ...[
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          gap,
        ],
        FilledButton(onPressed: done, child: Text(widget.accept)),
      ],
    );
  }
}

Future<String?> addPart(BuildContext c) {
  String t(String a, String b, String en) => tr(c, a, b, en);
  return sheet(
    c,
    Editor<String>(
      title: t('Tukra daalein', 'ٹکڑا شامل کریں', 'Add a piece'),
      accept: t('List mein daalein', 'فہرست میں شامل کریں', 'Add to list'),
      words: const {0},
      units: true,
      fields: {
        t('Naam', 'نام', 'Name'): '',
        t('Tadaad', 'تعداد', 'Quantity'): '1',
        t('Lambai', 'لمبائی', 'Length'): '',
        t('Chaurai', 'چوڑائی', 'Width'): '',
      },
      parseFields: (p, u) {
        if (!RegExp(r'^\d+$').hasMatch(digits(p[1])) ||
            !RegExp(r"^[\p{L}\p{M} .&'-]+$", unicode: true).hasMatch(p[0])) {
          throw badRow;
        }
        size(p[2], inch);
        size(p[3], inch);
        final raw = '${p[1]} ${p[0]} ${p[2]} x ${p[3]} $u';
        if (parse(raw).length != 1) throw badRow;
        return raw;
      },
    ),
  );
}

String rateField(int n) => n == 0 ? '' : decimal(n, 100);
Future<Stock?> stockEditor(BuildContext c, Stock s, {bool saving = false}) {
  String t(String a, String b, String en) => tr(c, a, b, en);
  return sheet(
    c,
    Editor<Stock>(
      title: saving
          ? t('Naya rate', 'نیا ریٹ', 'New rate')
          : t('Sheet aur cutting', 'شیٹ اور کٹائی', 'Sheet and cutting'),
      accept: saving
          ? t('Rate save karein', 'ریٹ محفوظ کریں', 'Save rate')
          : t('Laga dein', 'لگا دیں', 'Apply'),
      words: const {0},
      hint: t(
        'Naam mein motai bhi likh sakte hain, jaise MDF 18 mm.',
        'نام کے ساتھ موٹائی بھی لکھ سکتے ہیں، جیسے MDF 18 mm۔',
        'Include the thickness in the name, for example MDF 18 mm.',
      ),
      fields: {
        t('Material', 'میٹریل', 'Material'): s.material,
        t('Lambai (ft)', 'لمبائی (فٹ)', 'Length (ft)'): decimal(s.l, foot),
        t('Chaurai (ft)', 'چوڑائی (فٹ)', 'Width (ft)'): decimal(s.w, foot),
        t('Blade (mm)', 'بلیڈ (ملی میٹر)', 'Blade (mm)'): decimal(s.kerf, mm),
        t('Kinara (mm)', 'کنارہ (ملی میٹر)', 'Edge trim (mm)'): decimal(
          s.trim,
          mm,
        ),
        t('Sheet (Rs)', 'شیٹ (روپے)', 'Sheet (Rs)'): rateField(s.price),
        t('Har cut (Rs)', 'ہر کٹ (روپے)', 'Per cut (Rs)'): rateField(s.fee),
      },
      parseFields: (v, _) {
        final result = Stock(
          material: v[0],
          l: size(v[1], foot),
          w: size(v[2], foot),
          kerf: size(v[3], mm, zero: true),
          trim: size(v[4], mm, zero: true),
          price: amount(v[5]),
          fee: amount(v[6]),
        );
        result.validate();
        if (result.price == 0 &&
            (saving || v[5].isNotEmpty || result.fee > 0)) {
          throw const Problem(
            'Ek sheet ka rate daalein.',
            'ایک شیٹ کا ریٹ ڈالیں۔',
            'Enter a price per sheet.',
          );
        }
        return result;
      },
    ),
  );
}

Future<String?> askName(BuildContext c, String title, String value) {
  String t(String a, String b, String en) => tr(c, a, b, en);
  return sheet(
    c,
    Editor<String>(
      title: title,
      accept: t('Save karein', 'محفوظ کریں', 'Save'),
      words: const {0},
      fields: {
        t('Naam', 'نام', 'Name'): value.length > 60
            ? value.substring(0, 60)
            : value,
      },
      parseFields: (v, _) {
        if (v.first.isEmpty) {
          throw const Problem('Naam daalein.', 'نام لکھیں۔', 'Enter a name.');
        }
        return v.first;
      },
    ),
  );
}

Future<String?> reviewVoice(BuildContext c, String text) {
  String t(String a, String b, String en) => tr(c, a, b, en);
  return sheet(
    c,
    _VoiceEditor(
      text,
      t('Naap check karein', 'ناپ چیک کریں', 'Check the measurements'),
    ),
  );
}

class _VoiceEditor extends StatefulWidget {
  const _VoiceEditor(this.initial, this.title);
  final String initial, title;
  @override
  State<_VoiceEditor> createState() => _VoiceEditorState();
}

class _VoiceEditorState extends State<_VoiceEditor> {
  late final input = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b, String en) => tr(context, a, b, en);
    List<Part>? parts;
    try {
      parts = parse(input.text);
    } on Problem {
      parts = null;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: titleStyle),
        gap,
        TextField(
          controller: input,
          minLines: 2,
          maxLines: 6,
          maxLength: 24000,
          decoration: const InputDecoration(counterText: ''),
          textDirection: RegExp('[ا-ے]').hasMatch(input.text)
              ? TextDirection.rtl
              : TextDirection.ltr,
          onChanged: (_) => setState(() {}),
        ),
        gap,
        if (parts == null)
          Text(
            t(
              'Tadaad, naam, lambai aur chaurai bolein. Misal 2 shelf 24 x 12 inch.',
              'تعداد، نام، لمبائی اور چوڑائی بولیں۔ مثال دو شیلف چوبیس بائی بارہ انچ۔',
              'Say the quantity, name, length and width. For example, two shelves 24 by 12 inches.',
            ),
            style: note,
          )
        else
          for (final p in parts)
            Text(
              '${p.name} × ${p.qty}   ·   ${p.label(isUr(context))}',
              style: strong,
            ),
        gap,
        FilledButton(
          onPressed: parts == null
              ? null
              : () => Navigator.pop(context, input.text.trim()),
          child: Text(
            t('List mein daalein', 'فہرست میں شامل کریں', 'Add to list'),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Wapas', 'واپس', 'Back')),
        ),
      ],
    );
  }
}
