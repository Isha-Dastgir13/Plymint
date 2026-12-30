import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:plymint/main.dart';
import 'package:plymint/device.dart';
import 'package:plymint/measure.dart';
import 'package:plymint/quote.dart';
import 'package:plymint/planner.dart';
import 'package:plymint/style.dart';
import 'package:plymint/rates.dart';
import 'package:plymint/rate_review.dart';

void main() {
  testWidgets('Review phone appearance', (tester) async {
    final fonts =
        Platform.environment['FLUTTER_ROOT'] ??
        File(
          Platform.resolvedExecutable,
        ).parent.parent.parent.parent.parent.parent.path;
    final textFont =
        Platform.environment['PLYMINT_PREVIEW_FONT'] ??
        r'C:\Windows\Fonts\segoeui.ttf';
    await tester.runAsync(() async {
      Future<void> readFont(String family, String path) async {
        final loader = FontLoader(family);
        loader.addFont(
          File(path).readAsBytes().then((s) => ByteData.sublistView(s)),
        );
        await loader.load();
      }

      await readFont(
        'Roboto',
        '$fonts/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
      );
      await readFont(
        'MaterialIcons',
        '$fonts/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
      );
      await readFont('Segoe', textFont);
      await readFont('sans-serif', textFont);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    final key = GlobalKey();
    Future<void> render(
      String name,
      Widget home, {
      bool ur = false,
      bool english = false,
    }) async {
      final app = MaterialApp(
        theme: theme().copyWith(
          textTheme: theme().textTheme.apply(
            fontFamily: ur ? 'Segoe' : 'Roboto',
            fontFamilyFallback: const ['Segoe', 'Roboto'],
          ),
        ),
        debugShowCheckedModeBanner: false,
        locale: english ? const Locale('en', 'PK') : Locale(ur ? 'ur' : 'en'),
        supportedLocales: const [
          Locale('en'),
          Locale('ur'),
          Locale('en', 'PK'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      );
      await tester.pumpWidget(RepaintBoundary(key: key, child: app));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final area =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await area.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('docs/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }

    await render('home', Workshop(Library(), () {}));
    await render(
      'urdu',
      Workshop(Library()..ur = true, () {}, key: const ValueKey(2)),
      ur: true,
    );
    final lib = Library()..language = 'en';
    await render(
      'english',
      Workshop(lib, () {}, key: const ValueKey('english')),
      english: true,
    );
    final preview = previewRates((
      bytes: File('samples/Plymint-rates.xlsx').readAsBytesSync(),
      raw: demoEn,
      rotate: false,
      labour: '500',
    ));
    await render('rates', RateReview(preview, 0), english: true);
    await render(
      'plan',
      Quote(
        calculate(
          const Job(demoEn, Stock(price: 350000, fee: 5000), labor: 50000),
        ),
        lib,
        (_) async {},
      ),
      english: true,
    );
  });
}
