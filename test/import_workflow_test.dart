import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plymint/device.dart';
import 'package:plymint/main.dart';
import 'package:plymint/rate_file.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? stored, locale, shared;
  Uint8List? sheet;
  setUp(() {
    stored = null;
    locale = null;
    shared = null;
    sheet = File('samples/Plymint-rates.xlsx').readAsBytesSync();
    messenger.setMockMethodCallHandler(Device.channel, (call) async {
      switch (call.method) {
        case 'listen':
          locale = call.arguments;
          return ['Two doors six feet by two feet'];
        case 'pickRates':
          return sheet;
        case 'saveTemplate':
          expect(call.arguments, templateCsv);
          return true;
        case 'save':
          stored = call.arguments;
          return null;
        case 'load':
          return stored;
        case 'whatsapp':
          shared = call.arguments;
          return null;
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(Device.channel, null));
  Future<void> tap(WidgetTester tester, String label, {String? waitFor}) async {
    final f = find.text(label).last;
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    if (waitFor != null) {
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.text(waitFor).evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }
      expect(find.text(waitFor), findsWidgets);
    }
    await tester.pumpAndSettle();
  }

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  testWidgets('English persists and uses the English voice prompt', (t) async {
    phone(t);
    await t.pumpWidget(Plymint(Library()));
    await t.pumpAndSettle();
    await tap(t, 'Roman Urdu');
    await tap(t, 'English');
    expect(find.text('Speak in English'), findsOneWidget);
    final next = Library();
    await next.load();
    expect(next.english, true);
    await tap(t, 'Speak in English');
    expect(locale, 'en-PK');
    expect(find.text('Check the measurements'), findsOneWidget);
    await tap(t, 'Add to list');
    expect(shared, isNull);
  });
  testWidgets(
    'Excel preview, explicit rate selection, fresh job total, WhatsApp draft',
    (t) async {
      phone(t);
      final lib = Library()..language = 'en';
      await t.pumpWidget(Plymint(lib));
      await t.pumpAndSettle();
      await tap(t, 'Example');
      await t.enterText(find.byType(TextField).last, '500');
      await t.pumpAndSettle();
      await tap(t, 'My rates');
      await tap(t, 'Import rate sheet', waitFor: 'Review rates');
      expect(find.text('Rs 5,500'), findsOneWidget);
      expect(lib.rates, isEmpty);
      expect(find.text('1 sheet · 8 cuts'), findsOneWidget);
      expect(find.text('2 sheets · 10 cuts'), findsWidgets);
      await tap(t, 'Rs 5,500');
      await tap(t, 'Save all and calculate', waitFor: 'Your estimate');
      expect(lib.rates.length, 3);
      expect(find.text('Rs 5,500'), findsOneWidget);
      expect(jsonDecode(stored!)['rates'].length, 3);
      expect(shared, isNull);
      await tap(t, 'WhatsApp draft');
      expect(shared, isNull);
      await tap(t, 'Open WhatsApp');
      expect(shared, contains('Estimated total · Rs 5,500'));
      expect(shared, contains('Labour · Rs 500'));
    },
  );
  testWidgets(
    'Cancelled picker, rejected file and old language preferences are safe',
    (t) async {
      phone(t);
      stored = '{"ur":true,"jobs":{},"rates":{}}';
      final lib = Library();
      await lib.load();
      expect(lib.ur, true);
      lib.language = 'en';
      await t.pumpWidget(Plymint(lib));
      await t.pumpAndSettle();
      await tap(t, 'My rates');
      sheet = null;
      await tap(t, 'Import rate sheet');
      expect(lib.rates, isEmpty);
      sheet = Uint8List.fromList(utf8.encode('Material,Rate\nMDF,0'));
      await tap(
        t,
        'Import rate sheet',
        waitFor: 'Row 2 · Enter a price in rupees, for example 3500.',
      );
      expect(lib.rates, isEmpty);
      expect(shared, isNull);
    },
  );
}
