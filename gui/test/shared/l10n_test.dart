import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/l10n.dart';

void main() {
  test('未绑定翻译器时返回 key 本身', () {
    expect(tr('gui.shared.retry'), 'gui.shared.retry');
  });

  test('bindTranslator 后 tr 委托并传递占位符变量', () {
    bindTranslator(
      (key, {vars}) =>
          vars == null ? 'zh:$key' : 'zh:$key:${vars['line']}/${vars['total']}',
    );
    expect(tr('gui.shared.copy'), 'zh:gui.shared.copy');
    expect(
      tr('gui.chat.tool.progress', vars: {'line': '1', 'total': '2'}),
      'zh:gui.chat.tool.progress:1/2',
    );
  });
}
