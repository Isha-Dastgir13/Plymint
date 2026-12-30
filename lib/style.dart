import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'planner.dart';

const pine = Color(0xff104c43),
    ink = Color(0xff122f2b),
    muted = Color(0xff546e68),
    base = Color(0xfff5f7f3),
    lime = Color(0xffd6f588),
    edge = Color(0xffdae4dd),
    mint = Color(0xffe6f3eb),
    paper = Colors.white;
const colors = [
  Color(0xffa3e1c1),
  Color(0xffffd697),
  Color(0xffb2d6f7),
  Color(0xffd8c8f8),
  Color(0xfff5bdb2),
  Color(0xffdded91),
];
const gap = SizedBox(height: 14);
const tiny = SizedBox(height: 7);
const space = SizedBox(width: 10);
const strong = TextStyle(
  fontFamily: 'Roboto',
  fontFamilyFallback: ['sans-serif'],
  fontWeight: FontWeight.w700,
  color: ink,
  fontSize: 16,
);
const note = TextStyle(fontSize: 13, color: muted, height: 1.45);
const titleStyle = TextStyle(
  fontFamily: 'Roboto',
  fontFamilyFallback: ['sans-serif'],
  fontSize: 23,
  fontWeight: FontWeight.w800,
  color: ink,
  letterSpacing: -.45,
);
bool isUr(BuildContext c) => Localizations.localeOf(c).languageCode == 'ur';
String tr(BuildContext c, String a, String b, String english) => isUr(c)
    ? b
    : Localizations.localeOf(c).countryCode == 'PK'
    ? english
    : a;
ThemeData theme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: pine,
    primary: pine,
    surface: paper,
    onSurface: ink,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: edge),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: base,
    appBarTheme: const AppBarTheme(
      backgroundColor: base,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: titleStyle,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paper,
      enabledBorder: border,
      border: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: pine, width: 1.8),
      ),
      hintStyle: const TextStyle(color: Color(0xff79918b)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 53),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontFamilyFallback: ['sans-serif'],
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
    ),
    dividerColor: edge,
    dividerTheme: const DividerThemeData(color: edge, space: 24),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: paper,
      indicatorColor: mint,
      height: 71,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink),
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = 16,
    this.color = paper,
  });
  final Widget child;
  final double padding;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: edge),
    ),
    child: child,
  );
}

class Bounds extends StatelessWidget {
  const Bounds(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: child,
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 35,
          height: 35,
          decoration: BoxDecoration(
            color: pine,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const CustomPaint(painter: Mark()),
        ),
        space,
        const Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Plymint',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: ink,
                fontSize: 24,
                letterSpacing: -1,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class Mark extends CustomPainter {
  const Mark();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36, size.height / 36);
    for (var i = 2; i >= 0; i--) {
      final y = 11.0 + i * 5.6;
      final p = Path()
        ..moveTo(5, y)
        ..lineTo(18, y - 6)
        ..lineTo(31, y)
        ..lineTo(18, y + 6)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..color = pine
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      canvas.drawPath(
        p,
        Paint()
          ..color = [lime, const Color(0xff98d7b4), const Color(0xff5aaa94)][i],
      );
    }
  }

  @override
  bool shouldRepaint(Mark old) => false;
}

class VoiceBanner extends StatelessWidget {
  const VoiceBanner({super.key, required this.talk, required this.busy});
  final VoidCallback talk;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    String t(String a, String b, String en) => tr(context, a, b, en);
    return Material(
      clipBehavior: Clip.antiAlias,
      color: pine,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        onTap: busy ? null : talk,
        child: Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            const PositionedDirectional(
              end: -22,
              top: -2,
              bottom: -2,
              width: 136,
              child: IgnorePointer(child: CustomPaint(painter: Wave())),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t(
                            'Urdu mein bolein',
                            'اردو میں بولیں',
                            'Speak in English',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 21,
                            color: paper,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t(
                            '“Do darwaze, chhe foot by do foot”',
                            '”دو دروازے چھ فٹ بائی دو فٹ“',
                            '“Two doors, six feet by two feet”',
                          ),
                          style: const TextStyle(
                            color: Color(0xffd6ece1),
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  space,
                  Container(
                    height: 58,
                    width: 58,
                    decoration: const BoxDecoration(
                      color: lime,
                      shape: BoxShape.circle,
                    ),
                    child: busy
                        ? const Padding(
                            padding: EdgeInsets.all(17),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.mic_rounded, color: pine, size: 31),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Wave extends CustomPainter {
  const Wave();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0x32e4ffb9);
    for (int i = 0; i < 6; i++) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        37 + i * 9,
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(Wave old) => false;
}

class LayoutPainter extends CustomPainter {
  final Sheet sheet;
  final Stock stock;
  final int? active;
  LayoutPainter(this.sheet, this.stock, {this.active});
  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / stock.l, size.height / stock.w);
    final w = scale * stock.l, h = scale * stock.w;
    canvas.translate((size.width - w) / 2, (size.height - h) / 2);
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xffe5eae5),
    );
    final hatch = Paint()
      ..color = const Color(0xffcbd5cf)
      ..strokeWidth = .9;
    for (double x = -h; x < w; x += 8) {
      canvas.drawLine(Offset(x, h), Offset(x + h, 0), hatch);
    }
    for (final b in sheet.placed) {
      final rect = Rect.fromLTWH(
        b.x * scale,
        b.y * scale,
        b.l * scale,
        b.w * scale,
      );
      canvas.drawRect(rect, Paint()..color = colors[b.row % colors.length]);
      canvas.drawRect(
        rect,
        Paint()
          ..color = pine
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8,
      );
      final text = TextPainter(
        text: TextSpan(
          text: '${b.row + 1}${b.turned ? " ↻" : ""}',
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 13,
            color: ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      if (rect.width >= text.width + 4 && rect.height >= text.height + 1) {
        text.paint(
          canvas,
          rect.center - Offset(text.width / 2, text.height / 2),
        );
      }
      text.dispose();
    }
    if (active != null) {
      final cut = sheet.cuts[active!];
      final a = Offset(
        (cut.x + (cut.along ? cut.distance : 0)) * scale,
        (cut.y + (cut.along ? 0 : cut.distance)) * scale,
      );
      final end =
          a +
          Offset(cut.along ? 0 : cut.l * scale, cut.along ? cut.w * scale : 0);
      canvas.drawLine(
        a,
        end,
        Paint()
          ..color = paper
          ..strokeWidth = 6,
      );
      canvas.drawLine(
        a,
        end,
        Paint()
          ..color = const Color(0xffca3923)
          ..strokeWidth = 3,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..color = pine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(LayoutPainter old) =>
      old.sheet != sheet || old.active != active;
}
