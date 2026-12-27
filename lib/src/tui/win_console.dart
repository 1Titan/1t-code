import 'dart:ffi';
import 'dart:io';

/// Windows 控制台 VT 模式开关（dart:ffi 调用 kernel32）。
/// 让 Windows Terminal / conhost 输出 ANSI 颜色，并把 Shift+Tab、方向键、PageUp 等按键
/// 以 VT 转义序列送到 stdin（否则 dart:io 的原始模式收不到这些键）。
/// 非 Windows 或调用失败时安全降级（返回 false / 无操作）。
typedef _GetStdHandleNative = IntPtr Function(Int32);
typedef _GetStdHandleDart = int Function(int);
typedef _GetConsoleModeNative = Int32 Function(IntPtr, Pointer<Uint32>);
typedef _GetConsoleModeDart = int Function(int, Pointer<Uint32>);
typedef _SetConsoleModeNative = Int32 Function(IntPtr, Uint32);
typedef _SetConsoleModeDart = int Function(int, int);
typedef _LocalAllocNative = Pointer<Void> Function(Uint32, IntPtr);
typedef _LocalAllocDart = Pointer<Void> Function(int, int);
typedef _LocalFreeNative = Pointer<Void> Function(Pointer<Void>);
typedef _LocalFreeDart = Pointer<Void> Function(Pointer<Void>);

const int _stdInputHandle = -10;
const int _stdOutputHandle = -11;
const int _enableProcessedInput = 0x0001;
const int _enableLineInput = 0x0002;
const int _enableEchoInput = 0x0004;
const int _enableWindowInput = 0x0008;
const int _enableVirtualTerminalInput = 0x0200;
const int _enableProcessedOutput = 0x0001;
const int _enableVirtualTerminalProcessing = 0x0004;
const int _lmemoZeroInit = 0x0040;

class _Kernel32 {
  late final DynamicLibrary _lib = DynamicLibrary.open('kernel32.dll');
  late final _getStdHandle = _lib.lookupFunction<_GetStdHandleNative, _GetStdHandleDart>('GetStdHandle');
  late final _getConsoleMode = _lib.lookupFunction<_GetConsoleModeNative, _GetConsoleModeDart>('GetConsoleMode');
  late final _setConsoleMode = _lib.lookupFunction<_SetConsoleModeNative, _SetConsoleModeDart>('SetConsoleMode');
  late final _localAlloc = _lib.lookupFunction<_LocalAllocNative, _LocalAllocDart>('LocalAlloc');
  late final _localFree = _lib.lookupFunction<_LocalFreeNative, _LocalFreeDart>('LocalFree');
}

_Kernel32? _k32;
int? _savedInputMode;
int? _savedOutputMode;

Map<String, String> get _env => Platform.environment;

/// 用户是否显式禁用颜色。
bool get noColorRequested {
  final e = _env;
  return e.containsKey('NO_COLOR') || (e['TERM'] ?? '') == 'dumb' || e['ONE_T_NO_COLOR'] == '1';
}

/// 开启 Windows 控制台 VT 输入/输出。返回是否成功（非 Windows 恒为 true）。
bool enableWindowsVtConsole() {
  if (!Platform.isWindows) return true;
  try {
    final k = _k32 ??= _Kernel32();
    final buf = k._localAlloc(_lmemoZeroInit, sizeOf<Uint32>()).cast<Uint32>();
    if (buf.address == 0) return false;
    try {
      // stdout：启用 VT 处理，让 ANSI 转义序列生效
      final outHandle = k._getStdHandle(_stdOutputHandle);
      if (k._getConsoleMode(outHandle, buf) != 0) {
        final mode = buf.value;
        _savedOutputMode ??= mode;
        k._setConsoleMode(outHandle, mode | _enableProcessedOutput | _enableVirtualTerminalProcessing);
      }
      // stdin：关闭行缓冲/回显/已处理输入（Ctrl+C 作为字符到达），启用 VT 输入与窗口事件
      final inHandle = k._getStdHandle(_stdInputHandle);
      if (k._getConsoleMode(inHandle, buf) != 0) {
        final mode = buf.value;
        _savedInputMode ??= mode;
        var newMode = mode & ~(_enableProcessedInput | _enableLineInput | _enableEchoInput);
        newMode |= _enableVirtualTerminalInput | _enableWindowInput;
        k._setConsoleMode(inHandle, newMode);
      }
      return true;
    } finally {
      k._localFree(buf.cast());
    }
  } on Object {
    return false;
  }
}

/// 恢复进入前的控制台模式。
void restoreWindowsConsole() {
  if (!Platform.isWindows) return;
  try {
    final k = _k32;
    if (k == null) return;
    final buf = k._localAlloc(_lmemoZeroInit, sizeOf<Uint32>()).cast<Uint32>();
    if (buf.address == 0) return;
    try {
      final inHandle = k._getStdHandle(_stdInputHandle);
      if (_savedInputMode != null) k._setConsoleMode(inHandle, _savedInputMode!);
      final outHandle = k._getStdHandle(_stdOutputHandle);
      if (_savedOutputMode != null) k._setConsoleMode(outHandle, _savedOutputMode!);
    } finally {
      k._localFree(buf.cast());
    }
    _savedInputMode = null;
    _savedOutputMode = null;
  } on Object {
    // 恢复失败不影响退出
  }
}
