/// GUI 翻译入口：组合根启动时通过 [bindTranslator] 注入根包翻译器。
library;

/// 翻译函数签名：按 key 与占位符变量返回本地化文案。
typedef Translator = String Function(String key, {Map<String, String>? vars});

String _identity(String key, {Map<String, String>? vars}) => key;

Translator _translator = _identity;

/// 绑定全局翻译器；未绑定时 [tr] 直接返回 key 本身。
void bindTranslator(Translator translator) {
  _translator = translator;
}

/// 翻译界面文案，`vars` 用于替换文案中的 `{name}` 占位符。
String tr(String key, {Map<String, String>? vars}) =>
    _translator(key, vars: vars);
