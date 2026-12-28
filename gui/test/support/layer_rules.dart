/// architecture.md §3 / §8 分层边界规则的共享实现（数据驱动规则表）。
///
/// 已批准偏离（architecture.md 为准，白名单附原因）：
/// 1. `application/**` 允许 `dart:async`（§5.3 控制器需 StreamSubscription/Timer/Completer）。
/// 2. ui 允许 `package:flutter/services.dart` 与 `package:flutter/semantics.dart`（快捷键/剪贴板/语义播报）。
/// 3. `application/application.dart` 可 `export '../infrastructure/engine_gateway.dart' show <DTO>`，
///    只转出口端口 DTO、不导出 `OneTEngineGateway`，使 ui 不直接依赖 infrastructure。
library;

import 'dart:io';

/// domain 允许的 dart 库（纯计算）。
const String kDomainDart = 'dart:core,dart:math,dart:collection,dart:convert';

/// application 允许的 dart 库（含已批准的 `dart:async`）。
const String kAppDart = 'dart:core,dart:async,dart:collection';

/// ui 允许的 package 白名单（不含 `flutter/material.dart`）。
const String kUiSupport =
    'package:material_ui/material_ui.dart,package:flutter/services.dart,'
    'package:flutter/semantics.dart';

/// `application.dart` 桶允许转出口的端口 DTO（不得含 `OneTEngineGateway`）。
const String kPortDtoExports =
    'AskUserKind,AskUserPrompt,CredentialStatus,CustomCommandInfo,ModelOption,'
    'OpenSessionRequest,PermissionRequestView,SessionSummary,GatewayException';

/// 跨目录唯一公开入口（桶文件）。
const List<String> kBarrelFiles = [
  'src/domain/domain.dart',
  'src/application/application.dart',
  'src/infrastructure/infrastructure.dart',
  'src/ui/theme/theme.dart',
  'src/ui/shared/shared.dart',
  'src/l10n.dart',
];

/// ui 内允许被 feature 直接导入的公开桶路径（相对 `gui/lib`）。
const Set<String> kUiBarrelTargets = {
  'src/application/application.dart',
  'src/domain/domain.dart',
  'src/l10n.dart',
  'src/ui/theme/theme.dart',
  'src/ui/shared/shared.dart',
};

/// 模块 README 五段关键词（逗号分隔，任一命中即可）。
const Map<String, String> kReadmeSections = {
  '职责': '职责,responsibility',
  '边界': '边界,boundary',
  '公开接口': '公开接口,public interface',
  '运行': '运行,run',
  '测试': '测试,test',
};

/// 单个 import/export 指令；`tail` 为 URI 到分号之间的文本。
typedef Directive = ({int line, String uri, bool isExport, String tail});

/// 一条违规记录（文件:行号）。
typedef Violation = ({
  String file,
  int line,
  String uri,
  String ruleId,
  String msg,
});

/// 一个 Dart 源文件及其解析结果（`relPath` 相对 `gui/lib`，正斜杠）。
final class Source {
  Source(this.relPath, this.raw)
    : code = stripComments(raw),
      directives = parseDirectives(stripComments(raw));
  final String relPath, raw, code;
  final List<Directive> directives;
}

bool isRelativeUri(String uri) =>
    !uri.startsWith('dart:') && !uri.startsWith('package:');

bool _csvHas(String csv, String value) => csv.split(',').contains(value);

String formatViolation(Violation v) =>
    '${v.file}:${v.line} [${v.ruleId}] ${v.uri} — ${v.msg}';

String formatViolations(List<Violation> violations) => violations.isEmpty
    ? '无违规'
    : '${violations.length} 条违规:\n'
          '${violations.map(formatViolation).join('\n')}';

Violation _v(String relPath, Directive d, String ruleId, String msg) =>
    (file: 'lib/$relPath', line: d.line, uri: d.uri, ruleId: ruleId, msg: msg);

/// 分层归类（main/appRoot/l10n/domain/application/infrastructure/ui*）。
String layerOf(String relPath) {
  if (relPath == 'main.dart') return 'main';
  if (relPath == 'src/app.dart') return 'appRoot';
  if (relPath == 'src/l10n.dart') return 'l10n';
  if (relPath.startsWith('src/domain/')) return 'domain';
  if (relPath.startsWith('src/application/')) return 'application';
  if (relPath.startsWith('src/infrastructure/')) return 'infrastructure';
  if (relPath.startsWith('src/ui/theme/')) return 'uiTheme';
  if (relPath.startsWith('src/ui/shared/')) return 'uiShared';
  if (relPath.startsWith('src/ui/features/')) return 'uiFeature';
  return 'other';
}

/// feature 名（`src/ui/features/<name>/...`）。
String featureOf(String relPath) => relPath.split('/')[3];

/// 把相对 URI 解析为相对 `lib` 的路径；越出 `lib` 返回 null。
String? resolveRelative(String fromFile, String uri) {
  final parts = fromFile.split('/')..removeLast();
  for (final seg in uri.split('/')) {
    if (seg.isEmpty || seg == '.') continue;
    if (seg == '..') {
      if (parts.isEmpty) return null;
      parts.removeLast();
    } else {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

/// 提取 `show` 子句中的符号名；没有 `show` 返回 null。
Set<String>? showNames(String tail) {
  final match = RegExp(r'\bshow\b([\s\S]*)$').firstMatch(tail);
  if (match == null) return null;
  final body = match.group(1)!;
  final stop = RegExp(r'\b(?:hide|if)\b').firstMatch(body);
  final list = stop == null ? body : body.substring(0, stop.start);
  return list
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet();
}

/// 去掉 `//` 行注释与 `/* */` 块注释，保留换行（行号不变）。
String stripComments(String source) => source
    .replaceAllMapped(
      RegExp(r'/\*[\s\S]*?\*/'),
      (m) => m[0]!.replaceAll(RegExp(r'[^\n]'), ''),
    )
    .split('\n')
    .map((line) => line.trimLeft().startsWith('//') ? '' : line)
    .join('\n');

/// 解析源码中的全部 import/export 指令。
List<Directive> parseDirectives(String code) {
  final re = RegExp(
    r'''^[ \t]*(import|export)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );
  final result = <Directive>[];
  for (final m in re.allMatches(code)) {
    final line = '\n'.allMatches(code.substring(0, m.start)).length + 1;
    var end = code.indexOf(';', m.end);
    if (end < 0) end = code.length;
    result.add((
      line: line,
      uri: m.group(2)!,
      isExport: m.group(1) == 'export',
      tail: code.substring(m.end, end),
    ));
  }
  return result;
}

/// 读取 `lib` 下全部 Dart 源文件（按路径排序）。
List<Source> loadLibSources(Directory libDir) {
  if (!libDir.existsSync()) return const [];
  final libPath = libDir.path
      .replaceAll('\\', '/')
      .replaceAll(RegExp(r'/+$'), '');
  final files =
      libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final f in files)
      Source(
        f.path.replaceAll('\\', '/').replaceFirst('$libPath/', ''),
        f.readAsStringSync(),
      ),
  ];
}

bool _isGatewayFile(String relPath) {
  if (!relPath.startsWith('src/infrastructure/')) return false;
  final name = relPath.split('/').last;
  return name.startsWith('engine_gateway') && name.endsWith('.dart');
}

String? _checkPortUse(Source src, Directive d) {
  if (src.relPath != 'src/application/application.dart') {
    return 'application 中只有 application.dart 桶可转出口端口 DTO';
  }
  final names = showNames(d.tail);
  if (names == null || names.isEmpty) return '端口 DTO 转出口必须使用 show 白名单';
  final illegal = names.where((n) => !_csvHas(kPortDtoExports, n)).toList();
  if (illegal.isNotEmpty) return '端口转出口含非白名单符号: ${illegal.join(', ')}';
  return null;
}

String? checkDomain(Source src, Directive d, String? target) {
  if (d.uri.startsWith('dart:')) {
    return _csvHas(kDomainDart, d.uri)
        ? null
        : 'domain 只允许 dart:core/math/collection/convert';
  }
  if (d.uri.startsWith('package:')) return 'domain 禁止任何 package: 导入';
  if (target == null || !target.startsWith('src/domain/')) {
    return 'domain 只能导入同层文件';
  }
  return null;
}

String? _checkAppPkgs(Source src, Directive d, String? target) {
  final uri = d.uri;
  if (uri.startsWith('dart:')) {
    return _csvHas(kAppDart, uri) ? null : 'application 禁止导入 $uri';
  }
  if (!uri.startsWith('package:')) return null;
  if (uri == 'package:flutter/foundation.dart') {
    final names = showNames(d.tail);
    return names != null && names.contains('ChangeNotifier')
        ? null
        : 'application 导入 flutter/foundation.dart 仅限 show ChangeNotifier';
  }
  if (uri.startsWith('package:one_t_code_gui/')) {
    final path = uri.substring('package:one_t_code_gui/'.length);
    final ok =
        path.startsWith('src/application/') || path == 'src/domain/domain.dart';
    return ok ? null : 'application 只允许自引用自身 application/ 或 domain/domain.dart';
  }
  return 'application 禁止导入 $uri';
}

String? _checkAppRel(Source src, Directive d, String? target) {
  if (!isRelativeUri(d.uri)) return null;
  if (target == null) return '相对路径越出 gui/lib';
  if (target.startsWith('src/application/')) return null;
  if (target == 'src/domain/domain.dart') return null;
  if (target == 'src/infrastructure/engine_gateway.dart') {
    return d.isExport ? _checkPortUse(src, d) : null;
  }
  return 'application 只能导入同层、domain/domain.dart 或 infrastructure/engine_gateway.dart';
}

String? _checkInfra(Source src, Directive d, String? target) {
  final uri = d.uri;
  if (uri.startsWith('dart:')) return null;
  if (uri.startsWith('package:')) {
    if (uri == 'package:one_t_code/one_t_code.dart') {
      return _isGatewayFile(src.relPath)
          ? null
          : '仅 engine_gateway*.dart 可导入 package:one_t_code';
    }
    return 'infrastructure 禁止导入 $uri';
  }
  if (target == null) return '相对路径越出 gui/lib';
  if (target.startsWith('src/application/') || target.startsWith('src/ui/')) {
    return 'infrastructure 不得依赖 application/ui';
  }
  final ok =
      target.startsWith('src/infrastructure/') ||
      target == 'src/domain/domain.dart';
  return ok ? null : 'infrastructure 只能导入同层或 domain/domain.dart';
}

String? _checkUiPrim(Source src, Directive d, String? target) {
  if (d.uri.startsWith('dart:')) return null;
  if (d.uri.startsWith('package:')) {
    return _csvHas(kUiSupport, d.uri)
        ? null
        : 'ui/theme、ui/shared 禁止导入 ${d.uri}';
  }
  if (target == null) return '相对路径越出 gui/lib';
  final own = layerOf(src.relPath) == 'uiTheme'
      ? 'src/ui/theme/'
      : 'src/ui/shared/';
  if (target.startsWith(own)) return null;
  if (target == 'src/domain/domain.dart' || target == 'src/l10n.dart') {
    return null;
  }
  if (target == 'src/ui/theme/theme.dart' ||
      target == 'src/ui/shared/shared.dart') {
    return null;
  }
  return 'ui/theme、ui/shared 只能导入同目录、theme.dart/shared.dart 桶、domain.dart 与 l10n.dart';
}

String? _checkCrossFeature(String feature, String target) {
  if (feature != 'shell') return 'feature $feature 不得跨 feature 导入 $target';
  if (target.split('/')[3] == feature) return null;
  if (target.split('/').last.startsWith('_')) {
    return 'shell 不得导入其他 feature 的私有文件 $target';
  }
  return null;
}

String? _checkUiFeat(Source src, Directive d, String? target) {
  if (d.uri.startsWith('dart:')) return null;
  if (d.uri.startsWith('package:')) {
    return _csvHas(kUiSupport, d.uri) ? null : 'ui/features 禁止导入 ${d.uri}';
  }
  if (target == null) return '相对路径越出 gui/lib';
  final feature = featureOf(src.relPath);
  if (target.startsWith('src/ui/features/$feature/')) return null;
  if (kUiBarrelTargets.contains(target)) return null;
  if (target.startsWith('src/ui/features/')) {
    return _checkCrossFeature(feature, target);
  }
  return 'ui/features 只能导入同 feature 与公开桶（application/domain/theme/shared/l10n）';
}

String? _checkRoot(Source src, Directive d, String? target) {
  if (!d.uri.startsWith('package:one_t_code/')) return null;
  if (src.relPath == 'main.dart' || _isGatewayFile(src.relPath)) return null;
  return '仅 infrastructure/engine_gateway*.dart 与 main.dart 可导入 package:one_t_code';
}

/// 一条数据驱动的分层规则。
final class LayerRule {
  const LayerRule(this.id, this.description, this.appliesTo, this.check);
  final String id, description;
  final bool Function(Source) appliesTo;
  final String? Function(Source, Directive, String?) check;
}

bool _domain(Source s) => layerOf(s.relPath) == 'domain';
bool _application(Source s) => layerOf(s.relPath) == 'application';
bool _infrastructure(Source s) => layerOf(s.relPath) == 'infrastructure';
bool _uiPrimitives(Source s) =>
    const {'uiTheme', 'uiShared'}.contains(layerOf(s.relPath));
bool _uiFeature(Source s) => layerOf(s.relPath) == 'uiFeature';
bool _any(Source s) => true;

/// 规则总表（architecture.md §3）。
final List<LayerRule> kLayerRules = [
  LayerRule('domain-imports', 'domain 仅同层与纯 Dart', _domain, checkDomain),
  LayerRule(
    'app-pkgs',
    'app 仅 foundation/dart/自身',
    _application,
    _checkAppPkgs,
  ),
  LayerRule('app-rel', 'app 仅同层/domain/gateway', _application, _checkAppRel),
  LayerRule(
    'infra',
    'infra 不依赖 app/ui 仅 gateway',
    _infrastructure,
    _checkInfra,
  ),
  LayerRule('ui-prim', 'theme/shared 仅公开入口', _uiPrimitives, _checkUiPrim),
  LayerRule(
    'ui-feat',
    'features 不依赖 infra 仅 shell 跨',
    _uiFeature,
    _checkUiFeat,
  ),
  LayerRule('root-pkg', '仅 gateway/main 可导 one_t_code', _any, _checkRoot),
];

/// 按单条规则求值。
List<Violation> evaluateRule(LayerRule rule, List<Source> sources) {
  final out = <Violation>[];
  for (final src in sources) {
    if (!rule.appliesTo(src)) continue;
    for (final d in src.directives) {
      final target = isRelativeUri(d.uri)
          ? resolveRelative(src.relPath, d.uri)
          : null;
      final msg = rule.check(src, d, target);
      if (msg != null) out.add(_v(src.relPath, d, rule.id, msg));
    }
  }
  return out;
}
