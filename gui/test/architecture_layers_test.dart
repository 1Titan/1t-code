/// 架构边界测试：按 `gui/docs/design/architecture.md` §3（import 规则与桶文件）
/// 与 §8（测试战略）以源码扫描方式在 `flutter test` 中强制分层依赖。
///
/// 规则表与解析逻辑位于 `test/support/layer_rules.dart`；已批准偏离（application
/// 允许 `dart:async`、ui 允许 `flutter/services.dart` 与 `flutter/semantics.dart`、
/// `application.dart` 桶可 `show` 转出口端口 DTO）已写入该文件白名单并注明原因。
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/layer_rules.dart';

Violation _v(String relPath, int line, String uri, String ruleId, String msg) =>
    (file: 'lib/$relPath', line: line, uri: uri, ruleId: ruleId, msg: msg);

int _lineAt(String text, int offset) =>
    '\n'.allMatches(text.substring(0, offset)).length + 1;

/// 模块目录清单：固定模块 + `ui/features/` 下全部 feature 目录。
List<String> _expectedModuleDirs(Directory libDir) {
  final dirs = <String>[
    'src/domain',
    'src/infrastructure',
    'src/application',
    'src/ui',
    'src/ui/theme',
    'src/ui/shared',
    'src/ui/features',
  ];
  final featuresDir = Directory('${libDir.path}/src/ui/features');
  if (featuresDir.existsSync()) {
    final names =
        featuresDir
            .listSync()
            .whereType<Directory>()
            .map((d) => d.path.replaceAll('\\', '/').split('/').last)
            .toList()
          ..sort();
    dirs.addAll([for (final n in names) 'src/ui/features/$n']);
  }
  return dirs;
}

/// 返回 README 缺失的固定段落关键词组名。
List<String> _missingReadmeSections(String content) {
  final lower = content.toLowerCase();
  return [
    for (final e in kReadmeSections.entries)
      if (!e.value.split(',').any((k) => lower.contains(k))) e.key,
  ];
}

void main() {
  final libDir = Directory('lib');
  final sources = loadLibSources(libDir);
  group('架构分层边界（architecture.md §3 / §8）', () => _layerGroup(sources));
  group('目录 README（architecture.md §4 Q2.10）', () => _readmeGroup(libDir));
  group('全局源码门禁', () => _gateGroup(sources));
}

void _layerGroup(List<Source> sources) {
  test('能扫描到 gui/lib 下的 Dart 源文件', () {
    expect(Directory('lib').existsSync(), isTrue, reason: '测试须在 gui/ 目录运行');
    expect(sources, isNotEmpty);
    expect(sources.length, greaterThanOrEqualTo(60));
    expect(sources.any((s) => s.relPath == 'main.dart'), isTrue);
  });
  for (final rule in kLayerRules) {
    test('${rule.id}：${rule.description}', () {
      final violations = evaluateRule(rule, sources);
      expect(violations, isEmpty, reason: formatViolations(violations));
    });
  }
  _identifierTests(sources);
  _rootImportTest(sources);
}

void _identifierTests(List<Source> sources) {
  test('application 不得引用 OneTEngineGateway 实现类型', () {
    final re = RegExp(r'\bOneTEngineGateway\b');
    final violations = <Violation>[
      for (final src in sources.where(
        (s) => layerOf(s.relPath) == 'application',
      ))
        for (final m in re.allMatches(src.code))
          _v(
            src.relPath,
            _lineAt(src.code, m.start),
            'OneTEngineGateway',
            'application-no-gateway-impl',
            '禁止引用 OneTEngineGateway',
          ),
    ];
    expect(violations, isEmpty, reason: formatViolations(violations));
  });
  test('domain 不导入 package:flutter 或 material_ui', () {
    final violations = <Violation>[];
    for (final src in sources.where((s) => layerOf(s.relPath) == 'domain')) {
      for (final d in src.directives) {
        if (d.uri.startsWith('package:flutter') ||
            d.uri.startsWith('package:material_ui')) {
          violations.add(
            _v(
              src.relPath,
              d.line,
              d.uri,
              'domain-no-flutter',
              'domain 禁止 Flutter/material_ui',
            ),
          );
        }
      }
    }
    expect(violations, isEmpty, reason: formatViolations(violations));
  });
}

void _rootImportTest(List<Source> sources) {
  test('only-infrastructure-gateway-and-main-import-one-t-code（§8 独立断言）', () {
    final importers = <String>[
      for (final src in sources)
        for (final d in src.directives)
          if (d.uri.startsWith('package:one_t_code/'))
            '${src.relPath}:${d.line}',
    ];
    for (final entry in importers) {
      final path = entry.split(':').first;
      final allowed =
          path == 'main.dart' ||
          (path.startsWith('src/infrastructure/engine_gateway') &&
              path.endsWith('.dart'));
      expect(
        allowed,
        isTrue,
        reason:
            '仅 engine_gateway*.dart 与 main.dart 可导入 package:one_t_code：$entry',
      );
    }
  });
}

void _readmeGroup(Directory libDir) {
  final moduleDirs = _expectedModuleDirs(libDir);
  test('模块与 feature 目录清单齐全', () {
    expect(
      moduleDirs,
      containsAll([
        'src/domain',
        'src/infrastructure',
        'src/application',
        'src/ui',
        'src/ui/theme',
        'src/ui/shared',
        'src/ui/features',
        'src/ui/features/shell',
        'src/ui/features/chat',
        'src/ui/features/composer',
        'src/ui/features/sessions',
        'src/ui/features/orchestrator',
        'src/ui/features/dialogs',
        'src/ui/features/settings',
      ]),
    );
  });
  for (final dir in moduleDirs) {
    test('$dir/README.md 存在且含职责/边界/公开接口/运行/测试', () {
      final file = File('lib/$dir/README.md');
      expect(
        file.existsSync(),
        isTrue,
        reason: '缺少目录 README：lib/$dir/README.md',
      );
      final missing = _missingReadmeSections(file.readAsStringSync());
      expect(
        missing,
        isEmpty,
        reason: 'lib/$dir/README.md 缺少段落关键词：${missing.join('、')}',
      );
    });
  }
}

void _gateGroup(List<Source> sources) {
  test('无 // ignore: 或 // ignore_for_file: 注释', () {
    final re = RegExp(r'//\s*ignore(?:_for_file)?\s*:');
    final violations = <Violation>[
      for (final src in sources)
        for (final m in re.allMatches(src.raw))
          _v(
            src.relPath,
            _lineAt(src.raw, m.start),
            'ignore',
            'no-ignore-comments',
            '禁止使用 ignore 注释绕过分析器',
          ),
    ];
    expect(violations, isEmpty, reason: formatViolations(violations));
  });
  test('无 package:flutter/material.dart 导入（统一 material_ui）', () {
    final violations = <Violation>[
      for (final src in sources)
        for (final d in src.directives)
          if (d.uri == 'package:flutter/material.dart')
            _v(
              src.relPath,
              d.line,
              d.uri,
              'no-flutter-material',
              '禁止 package:flutter/material.dart，统一使用 package:material_ui',
            ),
    ];
    expect(violations, isEmpty, reason: formatViolations(violations));
  });
  test('跨目录公开入口桶文件存在', () {
    for (final barrel in kBarrelFiles) {
      expect(
        File('lib/$barrel').existsSync(),
        isTrue,
        reason: '缺少桶文件：lib/$barrel',
      );
    }
  });
}
