import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plymint/device.dart';
import 'package:plymint/main.dart';
import 'package:plymint/measure.dart';
import 'package:plymint/planner.dart';
import 'package:plymint/quote.dart';
import 'package:plymint/style.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const stock = Stock(price: 350000, fee: 5000);
  String? shared, stored;
  var unavailable = false;
  setUp(() {
    shared = null;
    stored = null;
    unavailable = false;
    messenger.setMockMethodCallHandler(Device.channel, (call) async {
      switch (call.method) {
        case 'listen':
          if (unavailable) throw PlatformException(code: 'NO_VOICE');
          return ['نامکمل', 'دو دروازے چھ فٹ بائی دو فٹ'];
        case 'save':
          stored = call.arguments;
          return null;
        case 'load':
          return stored;
        case 'whatsapp':
          if (unavailable) throw PlatformException(code: 'NO_WHATSAPP');
          shared = call.arguments;
          return null;
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(Device.channel, null));
  Future<void> tap(WidgetTester tester, String label) async {
    final f = find.text(label).first;
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  void phone(WidgetTester tester, {double width = 360}) {
    tester.view.physicalSize = Size(width, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'Urdu recognition can be checked before adding. No automatic share.',
    (tester) async {
      phone(tester);
      await tester.pumpWidget(Plymint(Library()));
      await tester.pumpAndSettle();
      await tap(tester, 'Urdu mein bolein');
      expect(find.text('Naap check karein'), findsOneWidget);
      await tap(tester, 'List mein daalein');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('parts')))
            .controller!
            .text,
        contains('دو دروازے'),
      );
      expect(shared, isNull);
      await tap(tester, 'Roman Urdu');
      await tap(tester, 'اردو');
      expect(find.text('حساب لگائیں'), findsOneWidget);
      expect(jsonDecode(stored!)['ur'], true);
      expect(stored, isNot(contains('دروازے')));
    },
  );
  testWidgets(
    'Manual entry and voice unavailable fallback on a narrow screen',
    (tester) async {
      phone(tester, width: 320);
      unavailable = true;
      await tester.pumpWidget(Plymint(Library()));
      await tester.pumpAndSettle();
      await tap(tester, 'Urdu mein bolein');
      expect(find.textContaining('Keyboard'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tap(tester, 'Tukra');
      final inputs = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      expect(inputs, findsNWidgets(4));
      await tester.enterText(inputs.at(0), 'Darwaza');
      await tester.enterText(inputs.at(2), '6');
      await tester.enterText(inputs.at(3), '2');
      await tap(tester, 'List mein daalein');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('parts')))
            .controller!
            .text,
        '1 Darwaza 6 x 2 ft',
      );
    },
  );
  for (final ur in [true, false]) {
    testWidgets(
      'Quote, cut sequence and explicit WhatsApp handoff in ${ur ? "Urdu" : "Roman Urdu"}',
      (tester) async {
        phone(tester);
        final lib = Library()..ur = ur;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme(),
            locale: Locale(ur ? 'ur' : 'en'),
            supportedLocales: const [Locale('en'), Locale('ur')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Quote(
              calculate(Job(ur ? demoUr : demo, stock, labor: 50000)),
              lib,
              (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Rs 8,000'), findsOneWidget);
        await tap(tester, ur ? 'کٹ کی ترتیب دیکھیں' : 'Cut ki tarteeb dekhein');
        await tap(tester, ur ? 'اگلا' : 'Agla');
        await tap(tester, ur ? 'واٹس ایپ پیغام' : 'WhatsApp ka paigham');
        expect(shared, isNull);
        unavailable = true;
        await tap(tester, ur ? 'واٹس ایپ کھولیں' : 'WhatsApp kholein');
        expect(
          find.textContaining(ur ? 'نہیں کھلا' : 'nahi khula'),
          findsOneWidget,
        );
        unavailable = false;
        await tap(tester, ur ? 'واٹس ایپ کھولیں' : 'WhatsApp kholein');
        expect(shared, contains('Rs 8,000'));
        expect(shared, contains(ur ? 'کل تخمینہ' : 'Kul andaza'));
      },
    );
  }
  test(
    'Local saved jobs retain stock and prices across app launches',
    () async {
      final lib = Library()..ur = true;
      lib.rates['Sheet'] = stock;
      lib.jobs['Kitchen'] = const Job(demo, stock, labor: 50000);
      expect(await lib.store(), true);
      final again = Library();
      await again.load();
      expect(again.ur, true);
      expect(again.rates['Sheet']!.price, 350000);
      expect(calculate(again.jobs['Kitchen']!).total, 800000);
      expect(jsonDecode(stored!)['rates']['Sheet'].containsKey('labor'), false);
    },
  );
}
