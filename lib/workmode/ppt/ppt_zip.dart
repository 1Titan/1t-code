import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import 'ppt_models.dart';

/// Parses a pptx file into a [PptOutline] using only zip + XML: no
/// PowerPoint needed, works on every platform, never locks the file.
PptOutline parsePptxOutline(String pptxPath) {
  final file = File(pptxPath);
  if (!file.existsSync()) {
    throw PptException('PPT 文件不存在: $pptxPath');
  }
  final Uint8List bytes;
  try {
    bytes = file.readAsBytesSync();
  } on FileSystemException catch (e) {
    throw PptException('无法读取 PPT 文件: $pptxPath (${e.message})');
  }
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes, verify: false);
  } catch (e) {
    throw PptException('不是有效的 .pptx 文件（zip 解析失败）: $pptxPath');
  }
  if (!archive.files.any((f) => f.name.startsWith('ppt/'))) {
    throw PptException('不是有效的 .pptx 文件（缺少 ppt/ 内容）: $pptxPath');
  }

  XmlDocument? readXml(String name) {
    final entry = archive.findFile(name);
    if (entry == null) return null;
    try {
      var text = utf8.decode(entry.content, allowMalformed: true);
      if (text.startsWith('﻿')) text = text.substring(1);
      return XmlDocument.parse(text);
    } catch (_) {
      return null;
    }
  }

  // Slide size from ppt/presentation.xml.
  int? widthEmu;
  int? heightEmu;
  final pres = readXml('ppt/presentation.xml');
  if (pres != null) {
    final sz = pres.findAllElements('sldSz', namespaceUri: '*').firstOrNull;
    if (sz != null) {
      widthEmu = int.tryParse(sz.getAttribute('cx') ?? '');
      heightEmu = int.tryParse(sz.getAttribute('cy') ?? '');
    }
  }

  // Slide order from p:sldIdLst, resolved through ppt/_rels/presentation.xml.rels.
  final orderedPaths = <String>[];
  final rels = <String, String>{};
  final presRels = readXml('ppt/_rels/presentation.xml.rels');
  if (presRels != null) {
    for (final rel in presRels.findAllElements('Relationship')) {
      final id = rel.getAttribute('Id');
      final target = rel.getAttribute('Target');
      final type = rel.getAttribute('Type') ?? '';
      if (id != null && target != null && type.endsWith('/slide')) {
        rels[id] = _resolvePartTarget('ppt', target);
      }
    }
  }
  if (pres != null) {
    for (final sldId in pres.findAllElements('sldId', namespaceUri: '*')) {
      // `<p:sldId id="256" r:id="rId2"/>`: the relationship id is the
      // namespaced `id` attribute, not the numeric slide id.
      String? rid;
      for (final a in sldId.attributes) {
        if (a.name.local == 'id' &&
            (a.name.namespaceUri == _relNs || a.name.prefix == 'r')) {
          rid = a.value;
          break;
        }
      }
      if (rid == null) continue;
      final target = rels[rid];
      if (target != null && !orderedPaths.contains(target)) {
        orderedPaths.add(target);
      }
    }
  }
  if (orderedPaths.isEmpty) {
    // Fallback: files named ppt/slides/slideN.xml, numeric order.
    final names = archive.files
        .map((f) => f.name)
        .where((n) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(n))
        .toList()
      ..sort((a, b) => _slideNum(a).compareTo(_slideNum(b)));
    orderedPaths.addAll(names);
  }

  final slides = <PptSlide>[];
  var idx = 0;
  for (final slidePath in orderedPaths) {
    idx++;
    final doc = readXml(slidePath);
    if (doc == null) {
      slides.add(PptSlide(index: idx, title: ''));
      continue;
    }
    slides.add(_parseSlide(idx, doc, readXml, slidePath));
  }

  return PptOutline(
    path: pptxPath,
    slides: slides,
    slideWidthEmu: widthEmu,
    slideHeightEmu: heightEmu,
  );
}

const _relNs = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

int _slideNum(String name) =>
    int.tryParse(RegExp(r'slide(\d+)\.xml').firstMatch(name)?[1] ?? '') ?? 0;

/// Resolves a relationship target relative to [baseDir] (e.g. `ppt/slides`).
String _resolvePartTarget(String baseDir, String target) {
  if (target.startsWith('/')) return target.substring(1);
  return p.posix.normalize(p.posix.join(baseDir, target));
}

PptSlide _parseSlide(
  int index,
  XmlDocument doc,
  XmlDocument? Function(String) readXml,
  String slidePath,
) {
  final spTree = doc.findAllElements('spTree', namespaceUri: '*').firstOrNull;

  String title = '';
  String subtitle = '';
  final bullets = <String>[];
  final shapeTexts = <String>[];

  final shapes = <XmlElement>[];
  if (spTree != null) {
    for (final child in spTree.childElements) {
      final local = child.name.local;
      if (local == 'sp' ||
          local == 'graphicFrame' ||
          local == 'grpSp' ||
          local == 'pic') {
        shapes.add(child);
      }
    }
  } else {
    shapes.addAll(doc.findAllElements('sp', namespaceUri: '*'));
  }

  // Shapes with text, in z-order.
  final entries = <({String phType, List<String> paragraphs, String text})>[];
  for (final shape in shapes) {
    final paragraphs = _shapeParagraphs(shape);
    if (paragraphs.every((t) => t.trim().isEmpty)) continue;
    final shapeText = paragraphs.where((t) => t.trim().isNotEmpty).join('\n');
    shapeTexts.add(shapeText);
    entries.add((
      phType: _placeholderType(shape) ?? '',
      paragraphs: paragraphs,
      text: shapeText,
    ));
  }

  // Title: a title placeholder; else (blank-layout decks) the first shape.
  int? titleIndex;
  for (var i = 0; i < entries.length; i++) {
    final t = entries[i].phType;
    if (t == 'title' || t == 'ctrTitle') {
      titleIndex = i;
      break;
    }
  }
  if (titleIndex == null && entries.isNotEmpty) {
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].phType != 'subTitle') {
        titleIndex = i;
        break;
      }
    }
  }
  if (titleIndex != null) title = entries[titleIndex].text;

  for (var i = 0; i < entries.length; i++) {
    if (i == titleIndex) continue;
    final e = entries[i];
    if (e.phType == 'subTitle' && subtitle.isEmpty) {
      subtitle = e.text;
      continue;
    }
    for (final para in e.paragraphs) {
      final t = para.trim();
      if (t.isNotEmpty) bullets.add(t);
    }
  }

  final notes = _readNotes(readXml, slidePath);

  return PptSlide(
    index: index,
    title: title,
    subtitle: subtitle,
    bullets: bullets,
    notes: notes,
    shapeTexts: shapeTexts,
  );
}

String? _placeholderType(XmlElement shape) {
  final ph = shape.findAllElements('ph', namespaceUri: '*').firstOrNull;
  if (ph == null) return null;
  return ph.getAttribute('type') ?? 'body';
}

/// Paragraph texts of a shape (each `a:p` joined from its `a:t` runs).
List<String> _shapeParagraphs(XmlElement shape) {
  final paras = <String>[];
  final txBody = shape.findElements('txBody', namespaceUri: '*').firstOrNull ??
      shape.findAllElements('txBody', namespaceUri: '*').firstOrNull;
  if (txBody == null) {
    // Tables and other text-bearing frames: fall back to a:t runs.
    final texts = shape
        .findAllElements('t', namespaceUri: '*')
        .map((e) => e.innerText)
        .toList();
    if (texts.isNotEmpty) paras.add(texts.join(' '));
    return paras;
  }
  // Only paragraphs directly under this body (not nested table cells).
  for (final para in txBody.findElements('p', namespaceUri: '*')) {
    final b = StringBuffer();
    for (final node in para.descendants.whereType<XmlElement>()) {
      final local = node.name.local;
      if (local == 't') {
        b.write(node.innerText);
      } else if (local == 'br') {
        b.write('\n');
      }
    }
    paras.add(b.toString());
  }
  return paras;
}

String _readNotes(
  XmlDocument? Function(String) readXml,
  String slidePath,
) {
  final base = p.posix.basename(slidePath);
  final relsPath = '${p.posix.dirname(slidePath)}/_rels/$base.rels';
  final relsDoc = readXml(relsPath);
  if (relsDoc == null) return '';
  String? notesTarget;
  for (final rel in relsDoc.findAllElements('Relationship')) {
    final type = rel.getAttribute('Type') ?? '';
    if (type.endsWith('/notesSlide')) {
      final target = rel.getAttribute('Target');
      if (target != null) {
        notesTarget = _resolvePartTarget(p.posix.dirname(slidePath), target);
      }
      break;
    }
  }
  if (notesTarget == null) return '';
  final notesDoc = readXml(notesTarget);
  if (notesDoc == null) return '';
  final lines = <String>[];
  for (final sp in notesDoc.findAllElements('sp', namespaceUri: '*')) {
    final ph = sp.findAllElements('ph', namespaceUri: '*').firstOrNull;
    final type = ph?.getAttribute('type');
    if (type == 'sldImg' ||
        type == 'sldNum' ||
        type == 'hdr' ||
        type == 'ftr' ||
        type == 'dt') {
      continue;
    }
    for (final para in _shapeParagraphs(sp)) {
      final t = para.trim();
      if (t.isNotEmpty) lines.add(t);
    }
  }
  if (lines.isEmpty) {
    // Notes without a typed placeholder: take all a:t, skip slide numbers.
    for (final t in notesDoc.findAllElements('t', namespaceUri: '*')) {
      final s = t.innerText.trim();
      if (s.isNotEmpty && !RegExp(r'^\d+$').hasMatch(s)) lines.add(s);
    }
  }
  return lines.join('\n');
}
