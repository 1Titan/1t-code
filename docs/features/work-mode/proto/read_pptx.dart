// Pure-Dart pptx text reader prototype (no PowerPoint needed).
// Run: dart run docs/features/work-mode/proto/read_pptx.dart <file.pptx>
// Uses package:archive (currently transitive, 4.7.1) + package:xml (direct dep).
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('usage: read_pptx.dart <file.pptx>');
    exit(2);
  }
  final bytes = File(args.first).readAsBytesSync();
  final zip = ZipDecoder().decodeBytes(bytes);
  final slides = zip.files
      .where((f) =>
          f.name.startsWith('ppt/slides/slide') &&
          f.name.endsWith('.xml') &&
          !f.name.contains('/_rels/'))
      .toList()
    ..sort((a, b) => _num(a.name).compareTo(_num(b.name)));
  for (final f in slides) {
    final doc = XmlDocument.parse(utf8.decode(f.content as List<int>));
    final texts = doc
        .findAllElements('a:t')
        .map((e) => e.innerText)
        .where((t) => t.trim().isNotEmpty)
        .toList();
    print('slide ${_num(f.name)}: ${texts.join(' | ')}');
  }
  final pres = zip.files.where((f) => f.name == 'ppt/presentation.xml');
  if (pres.isNotEmpty) {
    final doc = XmlDocument.parse(utf8.decode(pres.first.content as List<int>));
    final sz = doc.findAllElements('p:sldSz').firstOrNull;
    print('slide size: ${sz?.getAttribute('cx')} x ${sz?.getAttribute('cy')} EMU');
  }
}

int _num(String name) =>
    int.tryParse(RegExp(r'slide(\d+)\.xml').firstMatch(name)?[1] ?? '') ?? 0;
