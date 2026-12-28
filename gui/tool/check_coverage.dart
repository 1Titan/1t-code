import 'dart:convert';
import 'dart:io';

/// 覆盖率门禁：解析 lcov 文件，校验总行覆盖与 domain+application 核心层行覆盖。
///
/// 阈值：总体行覆盖 >= 70%，核心层（`lib/src/domain/` 与 `lib/src/application/`）>= 85%。
/// Dart 的 `flutter test --coverage` 不产出分支记录（BRDA），分支覆盖率限制见
/// `docs/tech-debt.md` TD-237。
///
/// 用法：
///   dart run tool/check_coverage.dart [lcov 路径]
///   dart run tool/check_coverage.dart --self-test
///
/// 未达标或 lcov 缺失时退出码为 1，达标为 0。
const double minOverallPercent = 70;
const double minCorePercent = 85;
const String defaultLcovPath = 'coverage/lcov.info';

final class _FileStats {
  _FileStats(this.path);

  final String path;
  int lines = 0;
  int hit = 0;
}

final class _Report {
  _Report(this.files, this.branchRecords);

  final List<_FileStats> files;
  final int branchRecords;

  Iterable<_FileStats> get coreFiles => files.where((f) => _isCorePath(f.path));
  int get totalLines => _sumLines(files);
  int get totalHit => _sumHit(files);
  int get coreLines => _sumLines(coreFiles);
  int get coreHit => _sumHit(coreFiles);
}

int _sumLines(Iterable<_FileStats> files) =>
    files.fold(0, (sum, file) => sum + file.lines);

int _sumHit(Iterable<_FileStats> files) =>
    files.fold(0, (sum, file) => sum + file.hit);

double _percent(int hit, int lines) => lines == 0 ? 0 : hit * 100 / lines;

bool _isCorePath(String raw) {
  final path = raw.replaceAll('\\', '/');
  return path.startsWith('lib/src/domain/') ||
      path.startsWith('lib/src/application/') ||
      path.contains('/lib/src/domain/') ||
      path.contains('/lib/src/application/');
}

_Report _parseLcov(String content) {
  final files = <_FileStats>[];
  _FileStats? current;
  var branchRecords = 0;
  for (final raw in const LineSplitter().convert(content)) {
    final line = raw.trim();
    if (line.startsWith('SF:')) {
      current = _FileStats(line.substring(3).trim());
      files.add(current);
    } else if (line.startsWith('DA:') && current != null) {
      final comma = line.indexOf(',');
      if (comma <= 3) continue;
      current.lines++;
      final hits = int.tryParse(line.substring(comma + 1).split(',').first);
      if ((hits ?? 0) > 0) current.hit++;
    } else if (line.startsWith('BRDA:')) {
      branchRecords++;
    }
  }
  return _Report(files, branchRecords);
}

bool _passes(_Report report) =>
    _percent(report.totalHit, report.totalLines) >= minOverallPercent &&
    _percent(report.coreHit, report.coreLines) >= minCorePercent;

int _check(_Report report) {
  final overall = _percent(report.totalHit, report.totalLines);
  final core = _percent(report.coreHit, report.coreLines);
  stdout.writeln(
    '总体行覆盖: ${report.totalHit}/${report.totalLines} = '
    '${overall.toStringAsFixed(1)}% (阈值 >= $minOverallPercent%)',
  );
  stdout.writeln(
    '核心层(domain+application)行覆盖: ${report.coreHit}/${report.coreLines} = '
    '${core.toStringAsFixed(1)}% (阈值 >= $minCorePercent%)',
  );
  stdout.writeln(
    '分支覆盖: 不可用（lcov BRDA 记录 ${report.branchRecords} 条；'
    '见 docs/tech-debt.md TD-237）',
  );
  final ok = _passes(report);
  stdout.writeln(ok ? '覆盖率门禁: 通过' : '覆盖率门禁: 未通过');
  return ok ? 0 : 1;
}

String _da(int count, int hit) {
  final buffer = StringBuffer();
  for (var i = 1; i <= count; i++) {
    buffer.writeln('DA:$i,${i <= hit ? 1 : 0}');
  }
  return buffer.toString();
}

bool _selfTest() {
  final pass = _parseLcov(
    'SF:lib\\src\\domain\\a.dart\n${_da(10, 9)}'
    'SF:lib/src/ui/b.dart\n${_da(10, 7)}BRDA:1,0,0,1\n',
  );
  final coreFail = _parseLcov(
    'SF:lib/src/domain/a.dart\n${_da(10, 8)}'
    'SF:lib/src/ui/b.dart\n${_da(10, 8)}\n',
  );
  final overallFail = _parseLcov(
    'SF:lib/src/application/a.dart\n${_da(10, 10)}'
    'SF:lib/src/ui/b.dart\n${_da(10, 3)}\n',
  );
  final checks = <String, bool>{
    'pass':
        _passes(pass) &&
        pass.coreLines == 10 &&
        pass.branchRecords == 1 &&
        pass.totalLines == 20,
    'coreFail': !_passes(coreFail) && coreFail.coreHit == 8,
    'overallFail': !_passes(overallFail),
    'empty': !_passes(_parseLcov('')),
  };
  var ok = true;
  for (final entry in checks.entries) {
    stdout.writeln('self-test ${entry.key}: ${entry.value ? 'ok' : 'FAIL'}');
    ok = ok && entry.value;
  }
  return ok;
}

void main(List<String> args) {
  if (args.contains('--self-test')) {
    exitCode = _selfTest() ? 0 : 1;
    return;
  }
  final path = args.isEmpty ? defaultLcovPath : args.first;
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('覆盖率门禁: 未找到 $path，请先运行 flutter test --coverage');
    exitCode = 1;
    return;
  }
  exitCode = _check(_parseLcov(file.readAsStringSync()));
}
