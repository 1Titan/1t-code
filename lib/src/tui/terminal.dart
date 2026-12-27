import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'screen.dart';
import 'win_console.dart';

/// 跨多次 TUI 运行共享 stdin 输入。stdin 是单订阅流，`/resume` 切换会话重建 TUI 时
/// 不能再次 listen（否则抛 "Stream has already been listened to" 且旧订阅取消会关闭 stdin）。
class SharedInput {
  final _controller = StreamController<String>.broadcast(sync: true);
  StreamSubscription<String>? _sub;

  Stream<String> get stream => _controller.stream;

  bool get started => _sub != null;

  void start(Stream<List<int>> bytes) {
    _sub ??= bytes.transform(utf8.decoder).listen(
          _controller.add,
          onError: (_) {},
          cancelOnError: false,
        );
  }

  Future<void> close() async {
    await _sub?.cancel();
    _sub = null;
    if (!_controller.isClosed) await _controller.close();
  }
}

/// 终端适配层：raw 模式、备用屏、resize 探测。
class Terminal {
  bool _entered = false;
  bool _colorSupported = true;
  bool get isTty => stdin.hasTerminal && stdout.hasTerminal;

  /// 当前终端是否支持颜色（Windows 无法开启 VT 或设置了 NO_COLOR / TERM=dumb 时为 false）。
  bool get colorSupported => _colorSupported;

  int get cols {
    try {
      if (stdout.hasTerminal) return stdout.terminalColumns;
    } on Object catch (_) {
      // 读取尺寸失败
    }
    return 100;
  }

  int get rows {
    try {
      if (stdout.hasTerminal) return stdout.terminalLines;
    } on Object catch (_) {
      // 读取尺寸失败
    }
    return 30;
  }

  /// 进入全屏原始模式。返回值表示终端是否支持颜色/VT。
  bool enter() {
    if (_entered) return _colorSupported;
    _entered = true;
    final vtOk = enableWindowsVtConsole();
    _colorSupported = vtOk && !noColorRequested;
    try {
      stdin.echoMode = false;
      stdin.lineMode = false;
    } on Object catch (_) {
      // 非 tty 或不支持
    }
    // 开启鼠标按键/滚轮上报（SGR 编码），关闭备用屏时一并关闭
    // 不开启鼠标上报（?1000h/?1006h）：保留终端原生拖选复制；回看历史用 PgUp/PgDn
    stdout.write('${Ansi.altScreenOn}${Ansi.cursorHide}${Ansi.bracketPasteOn}${Ansi.clearScreen}');
    return _colorSupported;
  }

  void leave() {
    if (!_entered) return;
    _entered = false;
    stdout.write('${Ansi.bracketPasteOff}${Ansi.cursorShow}${Ansi.altScreenOff}');
    try {
      stdin.echoMode = true;
      stdin.lineMode = true;
    } on Object catch (_) {
      // 忽略
    }
    restoreWindowsConsole();
  }

  Stream<String> input() => stdin.transform(utf8.decoder);

  /// 终端尺寸变化事件：POSIX 用 SIGWINCH，Windows 轮询尺寸。
  Stream<void> resizes() {
    final controller = StreamController<void>();
    StreamSubscription? sigSub;
    Timer? timer;
    try {
      if (!Platform.isWindows) {
        sigSub = ProcessSignal.sigwinch.watch().listen((_) => controller.add(null));
      }
    } on Object catch (_) {
      // 平台不支持信号
    }
    var lastCols = cols;
    var lastRows = rows;
    timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      final c = cols;
      final r = rows;
      if (c != lastCols || r != lastRows) {
        lastCols = c;
        lastRows = r;
        controller.add(null);
      }
    });
    controller.onCancel = () async {
      await sigSub?.cancel();
      timer?.cancel();
    };
    return controller.stream;
  }
}
