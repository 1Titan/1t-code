enum KeyType {
  char,
  enter,
  backspace,
  delete,
  escape,
  tab,
  shiftTab,
  up,
  down,
  left,
  right,
  home,
  end,
  pageUp,
  pageDown,
  paste,
  ctrlC,
  ctrlD,
  ctrlL,
  ctrlU,
  ctrlR,
  ctrlO,
  ctrlZ,
  ctrlT,
  ctrlG,
  ctrlP,
  ctrlN,
  wheelUp,
  wheelDown,
  mouse,
  unknown,
}

class KeyEvent {
  final KeyType type;
  final String text;
  final bool alt;

  /// 鼠标事件坐标（SGR 终端坐标，从 1 开始）；仅 KeyType.mouse 的左键点击携带。
  final int? col;
  final int? row;
  const KeyEvent(this.type, {this.text = '', this.alt = false, this.col, this.row});

  @override
  String toString() =>
      'KeyEvent($type${text.isEmpty ? '' : ' text=$text'}${alt ? ' alt' : ''}${col != null && row != null ? ' @$col,$row' : ''})';
}

/// 解析终端输入（ANSI 转义序列、控制字符、bracketed paste）。
class KeyParser {
  bool _inPaste = false;
  String _pasteBuf = '';

  List<KeyEvent> feed(String chunk) {
    final events = <KeyEvent>[];
    var i = 0;
    while (i < chunk.length) {
      if (_inPaste) {
        final end = chunk.indexOf('\x1b[201~', i);
        if (end < 0) {
          _pasteBuf += chunk.substring(i);
          i = chunk.length;
        } else {
          _pasteBuf += chunk.substring(i, end);
          events.add(KeyEvent(KeyType.paste, text: _pasteBuf));
          _pasteBuf = '';
          _inPaste = false;
          i = end + 6;
        }
        continue;
      }
      final cu = chunk.codeUnitAt(i);
      if (cu == 0x1b) {
        // SGR 鼠标序列：\x1b[<button;x;yM（或 m 表示释放）。滚轮：bit6 置位，低 2 位 0=上 1=下
        if (chunk.startsWith('\x1b[<', i)) {
          final m = RegExp(r'^\x1b\[<(\d+);(\d+);(\d+)([Mm])').firstMatch(chunk.substring(i));
          if (m != null) {
            i += m.end;
            final b = int.parse(m.group(1)!);
            if (m.group(4) == 'M' && (b & 64) != 0) {
              final dir = b & 3;
              if (dir == 0) {
                events.add(const KeyEvent(KeyType.wheelUp));
              } else if (dir == 1) {
                events.add(const KeyEvent(KeyType.wheelDown));
              }
            } else if (m.group(4) == 'M' && (b & 3) == 0) {
              // 左键按下（SGR 坐标为 1 起）；忽略松开事件避免重复触发
              events.add(KeyEvent(KeyType.mouse,
                  text: 'click', col: int.parse(m.group(2)!), row: int.parse(m.group(3)!)));
            } else {
              events.add(const KeyEvent(KeyType.mouse));
            }
            continue;
          }
        }
        // 转义序列
        if (chunk.startsWith('\x1b[200~', i)) {
          _inPaste = true;
          i += 6;
          continue;
        }
        const seqs = <String, KeyEvent>{
          '\x1b[A': KeyEvent(KeyType.up),
          '\x1b[B': KeyEvent(KeyType.down),
          '\x1b[C': KeyEvent(KeyType.right),
          '\x1b[D': KeyEvent(KeyType.left),
          '\x1b[H': KeyEvent(KeyType.home),
          '\x1b[F': KeyEvent(KeyType.end),
          '\x1b[1~': KeyEvent(KeyType.home),
          '\x1b[4~': KeyEvent(KeyType.end),
          '\x1b[7~': KeyEvent(KeyType.home),
          '\x1b[8~': KeyEvent(KeyType.end),
          '\x1b[3~': KeyEvent(KeyType.delete),
          '\x1b[5~': KeyEvent(KeyType.pageUp),
          '\x1b[6~': KeyEvent(KeyType.pageDown),
          '\x1b[Z': KeyEvent(KeyType.shiftTab),
          '\x1bOA': KeyEvent(KeyType.up),
          '\x1bOB': KeyEvent(KeyType.down),
          '\x1bOC': KeyEvent(KeyType.right),
          '\x1bOD': KeyEvent(KeyType.left),
          '\x1bOH': KeyEvent(KeyType.home),
          '\x1bOF': KeyEvent(KeyType.end),
          '\x1b\r': KeyEvent(KeyType.enter, alt: true),
          '\x1b\n': KeyEvent(KeyType.enter, alt: true),
        };
        var matched = false;
        for (final entry in seqs.entries) {
          if (chunk.startsWith(entry.key, i)) {
            events.add(entry.value);
            i += entry.key.length;
            matched = true;
            break;
          }
        }
        if (matched) continue;
        // 未知 CSI/SS3 序列：整段跳过
        if (i + 1 < chunk.length && (chunk[i + 1] == '[' || chunk[i + 1] == 'O')) {
          var j = i + 2;
          while (j < chunk.length && chunk.codeUnitAt(j) >= 0x20 && chunk.codeUnitAt(j) <= 0x3f) {
            j++;
          }
          if (j < chunk.length) j++; // 结束字符
          i = j;
          continue;
        }
        events.add(const KeyEvent(KeyType.escape));
        i++;
        continue;
      }
      if (cu == 0x0d || cu == 0x0a) {
        // \r\n 合并为一个 enter
        events.add(const KeyEvent(KeyType.enter));
        i += (cu == 0x0d && i + 1 < chunk.length && chunk.codeUnitAt(i + 1) == 0x0a) ? 2 : 1;
        continue;
      }
      if (cu == 0x7f || cu == 0x08) {
        events.add(const KeyEvent(KeyType.backspace));
        i++;
        continue;
      }
      if (cu == 0x09) {
        events.add(const KeyEvent(KeyType.tab));
        i++;
        continue;
      }
      if (cu >= 0x01 && cu <= 0x1a) {
        final type = switch (cu) {
          0x03 => KeyType.ctrlC,
          0x04 => KeyType.ctrlD,
          0x0c => KeyType.ctrlL,
          0x15 => KeyType.ctrlU,
          0x12 => KeyType.ctrlR,
          0x0f => KeyType.ctrlO,
          0x1a => KeyType.ctrlZ,
          0x14 => KeyType.ctrlT,
          0x07 => KeyType.ctrlG,
          0x10 => KeyType.ctrlP,
          0x0e => KeyType.ctrlN,
          _ => KeyType.unknown,
        };
        events.add(KeyEvent(type));
        i++;
        continue;
      }
      // 普通字符（含多字节 UTF-8 已解码的码元）；成对代理项合并
      var len = 1;
      if ((cu & 0xFC00) == 0xD800 && i + 1 < chunk.length) {
        final low = chunk.codeUnitAt(i + 1);
        if ((low & 0xFC00) == 0xDC00) len = 2;
      }
      events.add(KeyEvent(KeyType.char, text: chunk.substring(i, i + len)));
      i += len;
    }
    return events;
  }
}
