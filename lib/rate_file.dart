import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZipDirectory, InputStream, getCrc32;
import 'package:xml/xml.dart';
import 'measure.dart';

const templateCsv =
    '\ufeffMaterial,Length_ft,Width_ft,Sheet_price,Per_cut,Kerf_mm,Trim_mm\r\n'
    'Plywood 18 mm,8,4,3500,50,3,0\r\n'
    'Plywood 18 mm,10,5,4600,50,3,0\r\n'
    'MDF 16 mm,8,4,3000,40,3,0\r\n';
const invalidFile = Problem(
  'Excel .xlsx ya UTF-8 CSV chunein. Formula ki jagah seedhi qeemat likhein.',
  'ایکسل .xlsx یا UTF-8 CSV منتخب کریں۔ فارمولے کی جگہ اصل قیمت لکھیں۔',
  'Choose an .xlsx or UTF-8 CSV file. Replace formulas with their values.',
);
const bigFile = Problem(
  'File 2 MB aur 50 rate tak rakhein.',
  'فائل 2 MB اور 50 ریٹ تک رکھیں۔',
  'Use a small sheet with up to 50 rates and a file under 2 MB.',
);

typedef RowData = ({int n, List<String> cells});

List<RowData> readRateFile(Uint8List bytes) {
  if (bytes.length > 2097152) throw bigFile;
  if (bytes.isEmpty) throw invalidFile;
  try {
    if (bytes.length > 3 && bytes[0] == 80 && bytes[1] == 75) {
      return _xlsx(bytes);
    }
    final text = utf8.decode(bytes).replaceFirst('\ufeff', '');
    if (text.contains('\u0000')) throw invalidFile;
    return _csv(text);
  } on Problem {
    rethrow;
  } catch (_) {
    throw invalidFile;
  }
}

List<RowData> _csv(String raw) {
  final firstLine = raw.trimLeft().split(RegExp(r'[\r\n]')).first;
  final sep = firstLine.contains('\t')
      ? '\t'
      : firstLine.contains(';')
      ? ';'
      : ',';
  final out = <RowData>[];
  var row = <String>[];
  final value = StringBuffer();
  var quoted = false, closed = false, line = 1, begin = 1;
  void cell() {
    if (row.length >= 64) throw bigFile;
    row.add(value.toString().trim());
    value.clear();
    closed = false;
  }

  void end() {
    cell();
    if (row.any((v) => v.isNotEmpty)) out.add((n: begin, cells: row));
    if (out.length > 51) throw bigFile;
    row = [];
    begin = line + 1;
  }

  for (int i = 0; i < raw.length; i++) {
    final ch = raw[i];
    if (value.length > 2048) throw bigFile;
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < raw.length && raw[i + 1] == '"') {
          value.write('"');
          i++;
        } else {
          quoted = false;
          closed = true;
        }
      } else {
        if (ch == '\n') line++;
        value.write(ch);
      }
    } else if (ch == sep) {
      cell();
    } else if (ch == '\r' || ch == '\n') {
      if (ch == '\r' && i + 1 < raw.length && raw[i + 1] == '\n') i++;
      end();
      line++;
    } else if (ch == '"' && value.isEmpty && !closed) {
      quoted = true;
    } else if (closed) {
      if (ch.trim().isNotEmpty) throw invalidFile;
    } else {
      if (ch == '"') throw invalidFile;
      value.write(ch);
    }
  }
  if (quoted) throw invalidFile;
  if (value.isNotEmpty || row.isNotEmpty || closed) end();
  return out;
}

// Reject inflated XML beyond its declared size before creating a document.
// No archive entries are written to the file system.
class _BoundedBytes extends ByteConversionSinkBase {
  final int limit;
  final bytes = BytesBuilder(copy: true);
  _BoundedBytes(this.limit);
  @override
  void add(List<int> chunk) {
    if (bytes.length + chunk.length > limit) throw bigFile;
    bytes.add(chunk);
  }

  @override
  void close() {}
}

Iterable<XmlElement> _nodes(XmlNode node, String name) =>
    node.descendants.whereType<XmlElement>().where((v) => v.name.local == name);
String? _attr(XmlElement e, String name) =>
    e.attributes.where((a) => a.name.local == name).firstOrNull?.value;

List<RowData> _xlsx(Uint8List bytes) {
  final entries = ZipDirectory.read(InputStream(bytes)).fileHeaders;
  if (entries.length > 300) throw bigFile;
  var budget = 4 * 1024 * 1024;
  XmlDocument doc(String name) {
    final header = entries.singleWhere((e) => e.filename == name);
    final file = header.file!;
    final length = header.uncompressedSize!;
    if (length < 0 || length > budget || length > 2 * 1024 * 1024) {
      throw bigFile;
    }
    budget -= length;
    final raw = file.rawContent!.toUint8List();
    final sink = _BoundedBytes(length);
    if (file.compressionMethod == 0) {
      sink.add(raw);
    } else if (file.compressionMethod == 8) {
      final decoder = ZLibDecoder(raw: true).startChunkedConversion(sink);
      decoder.add(raw);
      decoder.close();
    } else {
      throw invalidFile;
    }
    final expanded = sink.bytes.takeBytes();
    if (expanded.length != length || getCrc32(expanded) != header.crc32) {
      throw invalidFile;
    }
    final xml = utf8.decode(expanded);
    if (xml.contains('<!DOCTYPE') || xml.contains('<!ENTITY')) {
      throw invalidFile;
    }
    return XmlDocument.parse(xml);
  }

  final first = _nodes(doc('xl/workbook.xml'), 'sheet').first;
  final ref = _attr(first, 'id');
  if (ref == null || (_attr(first, 'state') ?? 'visible') != 'visible') {
    throw invalidFile;
  }
  final rel = _nodes(
    doc('xl/_rels/workbook.xml.rels'),
    'Relationship',
  ).singleWhere((e) => _attr(e, 'Id') == ref);
  final target = _attr(rel, 'Target')!;
  final path = target.startsWith('/') ? target.substring(1) : 'xl/$target';
  if (!RegExp(r'^xl/worksheets/[^/\\]+\.xml$').hasMatch(path)) {
    throw invalidFile;
  }
  String runs(XmlElement parent) =>
      _nodes(parent, 't').map((v) => v.innerText).join();
  final shared = entries.any((e) => e.filename == 'xl/sharedStrings.xml')
      ? _nodes(doc('xl/sharedStrings.xml'), 'si').map(runs).toList()
      : <String>[];
  final result = <RowData>[];
  for (final row in _nodes(doc(path), 'row')) {
    final line = int.tryParse(_attr(row, 'r') ?? '') ?? result.length + 1;
    final cells = <String>[];
    for (final cell in row.childElements.where((c) => c.name.local == 'c')) {
      if (_nodes(cell, 'f').isNotEmpty) throw invalidFile;
      final key = _attr(cell, 'r') ?? '';
      final letters = RegExp(r'^[A-Z]+').firstMatch(key)?[0] ?? '';
      var col = 0;
      for (final ch in letters.codeUnits) {
        col = col * 26 + ch - 64;
        if (col > 64) throw bigFile;
      }
      if (col == 0) col = cells.length + 1;
      if (col <= cells.length || col > 64) throw invalidFile;
      final raw = _nodes(cell, 'v').firstOrNull?.innerText ?? '';
      final value = switch (_attr(cell, 't')) {
        'inlineStr' => runs(cell),
        's' => shared[int.parse(raw)],
        'e' => throw invalidFile,
        _ => raw,
      };
      if (value.length > 2048) throw bigFile;
      while (cells.length < col - 1) {
        cells.add('');
      }
      cells.add(value.trim());
    }
    if (cells.any((s) => s.isNotEmpty)) result.add((n: line, cells: cells));
    if (result.length > 51) throw bigFile;
  }
  return result;
}
