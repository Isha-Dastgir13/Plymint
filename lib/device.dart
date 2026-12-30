import 'dart:convert';
import 'package:flutter/services.dart';
import 'planner.dart';
import 'measure.dart';

class Device {
  static const channel = MethodChannel('plymint/workshop');
  static Future<String?> listen() async {
    final texts = await channel.invokeListMethod<String>('listen') ?? [];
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
  bool ur = false;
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
      ur = data['ur'] == true;
    } catch (_) {
      available = false;
    }
  }

  Future<bool> store() async {
    if (!available) return false;
    try {
      final data = jsonEncode({
        'ur': ur,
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
