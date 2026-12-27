import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

String _stripAnsi(String s) => s.replaceAll(RegExp(r'\x1b\[[0-9;?]*[A-Za-z]'), '');

void main() {
  test('启动画面元素顺序：图标 → 空两行 → 版本号 → 空两行 → 进度条', () {
    final frame = buildStartupSplashFrame(cols: 80, rows: 30, progress: 0.5, color: false);
    final plain = _stripAnsi(frame);
    final lines = plain.split('\r\n');
    final versionIdx = lines.indexWhere((l) => l.contains('1t-code  v$appVersion'));
    expect(versionIdx, greaterThan(0));

    // 版本号上方：图标区域 + 恰好两行空白
    expect(lines[versionIdx - 1].trim(), isEmpty);
    expect(lines[versionIdx - 2].trim(), isEmpty);
    final logoLines = lines.sublist(0, versionIdx - 2).where((l) => l.trim().isNotEmpty).toList();
    expect(logoLines.length, greaterThanOrEqualTo(4));
    // 图标居中：左侧缩进
    expect(logoLines.first, startsWith(' '));

    // 版本号下方：恰好两行空白，随后是进度条
    expect(lines[versionIdx + 1].trim(), isEmpty);
    expect(lines[versionIdx + 2].trim(), isEmpty);
    final barLine = lines[versionIdx + 3];
    expect(barLine, contains('['));
    expect(barLine, contains('█'));
    expect(barLine, contains('░'));
    expect(barLine, contains('50%'));
    expect(lines.skip(versionIdx + 4).every((l) => l.trim().isEmpty), isTrue);

    // 版本号居中
    final versionLine = lines[versionIdx];
    final left = versionLine.length - versionLine.trimLeft().length;
    final width = '1t-code  v$appVersion'.length;
    expect(left, (80 - width) ~/ 2);
  });

  test('彩色模式输出 ANSI truecolor，进度随 progress 增长', () {
    final f0 = _stripAnsi(buildStartupSplashFrame(cols: 100, rows: 32, progress: 0.0, color: true));
    final f1 = _stripAnsi(buildStartupSplashFrame(cols: 100, rows: 32, progress: 1.0, color: true));
    expect(f0, contains('0%'));
    expect(f1, contains('100%'));
    final colored = buildStartupSplashFrame(cols: 100, rows: 32, progress: 0.7, color: true);
    expect(colored, contains('\x1b[38;2;'));
    expect(colored, contains('▀'));
    expect(colored, contains('70%'));
  });
}
