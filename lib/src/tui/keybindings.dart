import 'dart:convert';
import 'dart:io';

import '../context/context.dart' show userDataHome, projectDataHome;
import 'keys.dart';

/// 键位配置：动作 → 按键组合列表。组合写法如 `alt+enter`、`ctrl+o`、`shift+tab`、`esc`、`pageup`、`f1`。
class KeyBindings {
  final Map<String, List<String>> actions;

  const KeyBindings(this.actions);

  static const Map<String, List<String>> defaults = {
    'newline': ['alt+enter'],
    'interrupt': ['esc'],
    'cycle_mode': ['shift+tab', 'ctrl+t'],
    'expand_tools': ['ctrl+o'],
    'scroll_up': ['pageup'],
    'scroll_down': ['pagedown'],
    'undo': ['ctrl+z'],
    'quit': ['ctrl+d'],
  };

  factory KeyBindings.defaultsOnly() => const KeyBindings(defaults);

  /// 分层加载：默认值 ← 用户 `~/.1t-code/keybindings.json` ← 项目 `.1t-code/keybindings.json`（同动作整体覆盖）。
  static Future<KeyBindings> load(String cwd, {String? home}) async {
    final dh = userDataHome(home: home);
    final pj = projectDataHome(cwd);
    final sep = Platform.pathSeparator;
    final merged = <String, List<String>>{
      for (final e in defaults.entries) e.key: List<String>.of(e.value),
    };
    for (final path in ['$dh${sep}keybindings.json', '$pj${sep}keybindings.json']) {
      final f = File(path);
      if (!await f.exists()) continue;
      try {
        final j = jsonDecode(await f.readAsString());
        if (j is Map) {
          j.forEach((k, v) {
            if (v is String) {
              merged[k.toString()] = [v];
            } else if (v is List) {
              merged[k.toString()] = v.map((e) => e.toString()).toList();
            }
          });
        }
      } on FormatException {
        // 配置损坏时忽略该文件
      } on FileSystemException {
        // 不可读时忽略
      }
    }
    return KeyBindings(merged);
  }

  /// 判断按键事件是否匹配动作配置的任一组合。
  bool matches(KeyEvent event, String action) {
    final specs = actions[action] ?? const [];
    for (final spec in specs) {
      if (matchesSpec(event, spec)) return true;
    }
    return false;
  }
}

/// 解析单个按键组合字符串并与事件比较。
bool matchesSpec(KeyEvent event, String spec) {
  final parts = spec.toLowerCase().split('+').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return false;
  var alt = false;
  var ctrl = false;
  var shift = false;
  String? key;
  for (final p in parts) {
    switch (p) {
      case 'alt':
      case 'meta':
        alt = true;
      case 'ctrl':
      case 'control':
        ctrl = true;
      case 'shift':
        shift = true;
      default:
        key = p;
    }
  }
  if (key == null) return false;
  final expected = _keyTypeOf(key, ctrl, shift);
  if (expected == null) return false;
  if (event.type != expected) return false;
  if (alt && !event.alt) return false;
  switch (expected) {
    case KeyType.enter:
      // Enter 的 alt 已由 KEY 本身区分（alt+enter），非 alt 的 enter 不匹配 alt 配置
      if (!alt && event.alt) return false;
    case KeyType.char:
      if (event.text.toLowerCase() != key) return false;
    default:
      break;
  }
  return true;
}

KeyType? _keyTypeOf(String key, bool ctrl, bool shift) {
  switch (key) {
    case 'enter':
    case 'return':
      return KeyType.enter;
    case 'esc':
    case 'escape':
      return KeyType.escape;
    case 'tab':
      return shift ? KeyType.shiftTab : KeyType.tab;
    case 'backspace':
      return KeyType.backspace;
    case 'delete':
    case 'del':
      return KeyType.delete;
    case 'up':
      return KeyType.up;
    case 'down':
      return KeyType.down;
    case 'left':
      return KeyType.left;
    case 'right':
      return KeyType.right;
    case 'home':
      return KeyType.home;
    case 'end':
      return KeyType.end;
    case 'pageup':
    case 'pgup':
      return KeyType.pageUp;
    case 'pagedown':
    case 'pgdn':
      return KeyType.pageDown;
  }
  if (ctrl && key.length == 1) {
    switch (key) {
      case 'c':
        return KeyType.ctrlC;
      case 'd':
        return KeyType.ctrlD;
      case 'l':
        return KeyType.ctrlL;
      case 'u':
        return KeyType.ctrlU;
      case 'r':
        return KeyType.ctrlR;
      case 'o':
        return KeyType.ctrlO;
      case 'z':
        return KeyType.ctrlZ;
      case 't':
        return KeyType.ctrlT;
    }
  }
  if (!ctrl && key.length == 1) return KeyType.char;
  return null;
}
