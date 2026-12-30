import 'dart:convert';
import 'dart:ui' show Locale;
import 'package:flutter/services.dart';
import 'planner.dart';
import 'measure.dart';

class Device {
  static const channel = MethodChannel('plymint/workshop');
  static Future<Uint8List?> pickRates() =>
      channel.invokeMethod<Uint8List>('pickRates');
  static Future<bool> saveTemplate(String text) async =>
      await channel.invokeMethod<bool>('saveTemplate', text) ?? false;
  static Future<String?> listen({bool english = false}) async {
    final texts =
        await channel.invokeListMethod<String>(
          'listen',
          english ? 'en-PK' : 'ur-PK',
        ) ??
        [];
    if (texts.isEmpty) return null;
    // Prefer a complete alternative. The shop still reviews it before use.
    for (final text in texts) {
      try {
        parse(text);
        return text;
      } on Problem {
        continue;
      }
    }
    return texts.first;
  }

  static Future<void> share(String text) =>
      channel.invokeMethod<void>('whatsapp', text);
}

class Library {
  String language = 'roman';
  bool get ur => language == 'ur';
  set ur(bool enabled) => language = enabled ? 'ur' : 'roman';
  bool get english => language == 'en';
  Locale get locale => ur
      ? const Locale('ur')
      : english
      ? const Locale('en', 'PK')
      : const Locale('en');
  Map<String, Stock> rates = {};
  Map<String, Job> jobs = {};
  bool available = true;
  Future<void> load() async {
    try {
      final raw = await Device.channel.invokeMethod<String>('load');
      if (raw == null) return;
      final data = jsonDecode(raw) as Map;
      final stock = (data['rates'] as Map).map(
        (k, v) => MapEntry(k as String, Stock.from(v)),
      );
      final projects = (data['jobs'] as Map).map(
        (k, v) => MapEntry(k as String, Job.from(v)),
      );
      for (final s in stock.values) {
        s.validate();
      }
      rates = stock;
      jobs = projects;
      final selected = data['language'];
      language = const ['en', 'ur', 'roman'].contains(selected)
          ? selected
          : data['ur'] == true
          ? 'ur'
          : 'roman';
    } catch (_) {
      available = false;
    }
  }

  Future<bool> store() async {
    if (!available) return false;
    try {
      final data = jsonEncode({
        'ur': ur,
        'language': language,
        'rates': rates.map((k, s) => MapEntry(k, s.json())),
        'jobs': jobs.map((k, j) => MapEntry(k, j.json())),
      });
      await Device.channel.invokeMethod<void>('save', data);
      return true;
    } catch (_) {
      return false;
    }
  }
}
