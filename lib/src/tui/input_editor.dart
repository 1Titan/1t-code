import 'width.dart';

/// 多行输入编辑器：光标、历史、插入/删除。
class InputEditor {
  String text = '';
  int cursor = 0; // code unit 下标
  final List<String> history;
  int _historyIdx = -1;
  String _draft = '';
  final List<({String text, int cursor})> _undoStack = [];
  static const int maxUndo = 200;

  InputEditor({List<String>? history}) : history = history ?? [];

  bool get isEmpty => text.trim().isEmpty;
  int get undoDepth => _undoStack.length;

  void _pushUndo() {
    if (_undoStack.isNotEmpty && _undoStack.last.text == text && _undoStack.last.cursor == cursor) return;
    _undoStack.add((text: text, cursor: cursor));
    if (_undoStack.length > maxUndo) _undoStack.removeAt(0);
  }

  /// 撤销上一步编辑；返回是否有变化。
  bool undo() {
    if (_undoStack.isEmpty) return false;
    final last = _undoStack.removeLast();
    text = last.text;
    cursor = last.cursor.clamp(0, text.length);
    _historyIdx = -1;
    return true;
  }

  void setText(String s, {bool moveCursorToEnd = true}) {
    _pushUndo();
    text = s;
    cursor = moveCursorToEnd ? s.length : cursor.clamp(0, s.length);
  }

  void insert(String s) {
    if (s.isEmpty) return;
    _pushUndo();
    text = text.substring(0, cursor) + s + text.substring(cursor);
    cursor += s.length;
    _historyIdx = -1;
  }

  void insertNewline() => insert('\n');

  void backspace() {
    if (cursor <= 0) return;
    _pushUndo();
    final prev = _prevBoundary(cursor);
    text = text.substring(0, prev) + text.substring(cursor);
    cursor = prev;
  }

  void deleteForward() {
    if (cursor >= text.length) return;
    _pushUndo();
    final next = _nextBoundary(cursor);
    text = text.substring(0, cursor) + text.substring(next);
  }

  void moveLeft() {
    if (cursor > 0) cursor = _prevBoundary(cursor);
  }

  void moveRight() {
    if (cursor < text.length) cursor = _nextBoundary(cursor);
  }

  void moveHome() {
    final lineStart = text.lastIndexOf('\n', cursor - 1) + 1;
    cursor = cursor == lineStart ? 0 : lineStart;
  }

  void moveEnd() {
    final nl = text.indexOf('\n', cursor);
    cursor = nl < 0 ? text.length : nl;
  }

  void clear() {
    if (text.isEmpty) return;
    _pushUndo();
    text = '';
    cursor = 0;
    _historyIdx = -1;
  }

  /// 把当前输入压入历史（去重、忽略空）。
  void commitHistory() {
    final trimmed = text.trim();
    if (trimmed.isNotEmpty && (history.isEmpty || history.last != trimmed)) {
      history.add(trimmed);
      if (history.length > 200) history.removeAt(0);
    }
    _historyIdx = -1;
    _draft = '';
  }

  bool historyPrev() {
    if (history.isEmpty) return false;
    if (_historyIdx == -1) {
      _draft = text;
      _historyIdx = history.length - 1;
    } else if (_historyIdx > 0) {
      _historyIdx--;
    } else {
      return true;
    }
    text = history[_historyIdx];
    cursor = text.length;
    return true;
  }

  bool historyNext() {
    if (_historyIdx == -1) return false;
    if (_historyIdx < history.length - 1) {
      _historyIdx++;
      text = history[_historyIdx];
    } else {
      _historyIdx = -1;
      text = _draft;
    }
    cursor = text.length;
    return true;
  }

  int _prevBoundary(int idx) {
    var i = idx - 1;
    if (i > 0) {
      final cu = text.codeUnitAt(i);
      final prev = text.codeUnitAt(i - 1);
      // 低位代理 → 回到高位代理之前
      if ((cu & 0xFC00) == 0xDC00 && (prev & 0xFC00) == 0xD800) i--;
    }
    return i < 0 ? 0 : i;
  }

  int _nextBoundary(int idx) {
    var i = idx + 1;
    if (i < text.length) {
      final prev = text.codeUnitAt(idx);
      if ((prev & 0xFC00) == 0xD800) {
        final cu = text.codeUnitAt(i);
        if ((cu & 0xFC00) == 0xDC00) i++;
      }
    }
    return i > text.length ? text.length : i;
  }

  /// 把文本按宽度折行（用于渲染输入框）；返回每行显示文本（不含光标）。
  List<String> renderLines(int width) {
    if (width <= 0) return [text];
    final rawLines = text.split('\n');
    final out = <String>[];
    for (final l in rawLines) {
      out.addAll(wrapToWidth(l, width));
    }
    return out.isEmpty ? [''] : out;
  }

  /// 光标在折行后的 (行, 列) 位置。
  ({int row, int col}) cursorPosition(int width) {
    if (width <= 0) return (row: 0, col: 0);
    var row = 0;
    var col = 0;
    final before = text.substring(0, cursor);
    for (final r in before.runes) {
      if (r == 0x0a) {
        row++;
        col = 0;
        continue;
      }
      final w = runeWidth(r);
      if (col + w > width) {
        row++;
        col = 0;
      }
      col += w;
    }
    return (row: row, col: col);
  }
}
