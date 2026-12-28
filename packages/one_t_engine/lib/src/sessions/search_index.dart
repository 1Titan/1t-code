import 'dart:convert';
import 'dart:io';

/// 轻量倒排索引：把会话文本切成 ASCII 词与 CJK 二元组，token → sessionId 集合。
/// 落盘为项目目录下的 `_index.json`，替代 SQLite FTS（零第三方依赖）。
class SearchIndex {
  final String path;
  final Map<String, Set<String>> _postings;
  bool _dirty = false;

  SearchIndex._(this.path, this._postings);

  static final RegExp _tokenRe = RegExp(r'[a-z0-9_]{2,}|[㐀-鿿]+');

  static List<String> tokenize(String text) {
    final lower = text.toLowerCase();
    final out = <String>{};
    for (final m in _tokenRe.allMatches(lower)) {
      final t = m.group(0)!;
      final first = t.codeUnitAt(0);
      if (first >= 0x3400 && first <= 0x9fff) {
        // CJK 连续段：单字 + 二元组
        for (var i = 0; i < t.length; i++) {
          out.add(t[i]);
          if (i + 1 < t.length) out.add(t.substring(i, i + 2));
        }
      } else {
        out.add(t);
      }
    }
    return out.toList();
  }

  static Future<SearchIndex> open(String path) async {
    final postings = <String, Set<String>>{};
    final f = File(path);
    if (await f.exists()) {
      try {
        final j = jsonDecode(await f.readAsString());
        if (j is Map) {
          j.forEach((k, v) {
            if (v is List) postings[k.toString()] = v.map((e) => e.toString()).toSet();
          });
        }
      } on FormatException {
        // 索引损坏：当作空索引，搜索会回退到扫描
      }
    }
    return SearchIndex._(path, postings);
  }

  int get sessionCount => _postings.values.expand((s) => s).toSet().length;
  int get termCount => _postings.length;

  void addDocument(String sessionId, String text) {
    for (final t in tokenize(text)) {
      _postings.putIfAbsent(t, () => <String>{}).add(sessionId);
    }
    _dirty = true;
  }

  /// 查询：取各 token 命中集合的交集（AND 语义）。空查询返回空集。
  Set<String> search(String query) {
    final tokens = tokenize(query);
    if (tokens.isEmpty) return {};
    Set<String>? acc;
    for (final t in tokens) {
      final hits = _postings[t] ?? const <String>{};
      acc = acc == null ? Set<String>.of(hits) : acc.intersection(hits);
      if (acc.isEmpty) return {};
    }
    return acc ?? {};
  }

  void removeSession(String sessionId) {
    final empty = <String>[];
    _postings.forEach((term, ids) {
      if (ids.remove(sessionId) && ids.isEmpty) empty.add(term);
    });
    for (final e in empty) {
      _postings.remove(e);
    }
    _dirty = true;
  }

  Future<void> save() async {
    if (!_dirty) return;
    _dirty = false;
    try {
      final f = File(path);
      await f.parent.create(recursive: true);
      final map = <String, List<String>>{};
      final sortedKeys = _postings.keys.toList()..sort();
      for (final k in sortedKeys) {
        if (_postings[k]!.isNotEmpty) map[k] = _postings[k]!.toList()..sort();
      }
      final tmp = File('$path.tmp');
      await tmp.writeAsString(jsonEncode(map));
      if (await f.exists()) await f.delete();
      await tmp.rename(path);
      _dirty = false;
    } on FileSystemException {
      // 索引写失败不影响主流程，下次搜索回退扫描
    }
  }
}
