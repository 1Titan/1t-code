part of 'settings_page.dart';

const List<String> _kTextFieldNames = [
  'provider',
  'model',
  'baseUrl',
  'apiKeyEnv',
  'maxTurns',
  'compactThreshold',
  'allowedDirs',
  'updateUrl',
  'outputStyle',
  'searchUrl',
];

/// 失焦/提交时校验的字段，同时决定滚动定位顺序。
const List<String> _kOrderedFields = [
  'provider',
  'model',
  'baseUrl',
  'maxTurns',
  'compactThreshold',
  'updateUrl',
  'searchUrl',
];

/// 应用版本号（与 `App.version` 缺省值同步；GUI feature 不可依赖根包）。
const String _kAppVersion = '0.3.0';

/// 设置页布局几何常量（v3 Studio Ink：0 卡片、行式表单、单列 720）。
const double _kNavWidth = 200;
const double _kContentMaxWidth = 720;
const double _kControlWidth = 320;
const double _kInputMinHeight = 40;
const double _kRowMinHeight = 56;
const double _kRowSwitchBreakpoint = 560;
const double _kHeaderMinHeight = 52;
const double _kFooterMinHeight = 56;
const double _kNavItemHeight = 36;
const double _kSectionGap = 36;

/// 分组导航定义。
class _SettingsGroupDef {
  const _SettingsGroupDef(this.id, this.icon, this.labelKey);

  final String id;
  final IconData icon;
  final String labelKey;

  String get descKey => 'gui.settings.group.$id.desc';
}

const List<_SettingsGroupDef> _kGroups = [
  _SettingsGroupDef(
    'appearance',
    Icons.palette_outlined,
    'gui.settings.group.appearance',
  ),
  _SettingsGroupDef('model', Icons.memory, 'gui.settings.group.model'),
  _SettingsGroupDef('behavior', Icons.tune, 'gui.settings.group.behavior'),
  _SettingsGroupDef(
    'update',
    Icons.system_update_alt,
    'gui.settings.group.update',
  ),
  _SettingsGroupDef(
    'advanced',
    Icons.settings_suggest,
    'gui.settings.group.advanced',
  ),
  _SettingsGroupDef('about', Icons.info_outline, 'gui.settings.group.about'),
];

/// 若翻译器缺少该 key 则返回 null，避免把 key 本身当文案显示。
String? _maybeTr(String key) {
  final value = tr(key);
  return value == key ? null : value;
}

GuiSettingsDraft _draftFromSettings(
  GuiSettings settings, {
  required AppThemeMode theme,
  required AppLanguage language,
}) => GuiSettingsDraft(
  theme: theme,
  language: language,
  provider: settings.provider,
  model: settings.model,
  baseUrl: settings.baseUrl ?? '',
  apiKeyEnv: settings.apiKeyEnv ?? '',
  permissionMode: settings.permissionMode.label,
  maxTurns: '${settings.maxTurns}',
  autoCompact: settings.autoCompact,
  compactThreshold: '${settings.compactThreshold}',
  sandbox: settings.sandbox,
  allowPrivateFetch: settings.allowPrivateFetch,
  allowedDirs: settings.allowedDirs.join('\n'),
  updateUrl: settings.updateUrl ?? '',
  outputStyle: settings.outputStyle ?? '',
  searchUrl: settings.searchUrl ?? '',
);

bool _sameDraft(GuiSettingsDraft a, GuiSettingsDraft b) =>
    _sameJson(a.toPatch().toJson(), b.toPatch().toJson());

bool _sameJson(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || !_sameJson(entry.value, b[entry.key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_sameJson(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

String _errorText(String key) {
  switch (key) {
    case 'gui.settings.fieldIntRange':
      return tr(key, vars: const {'min': '1', 'max': '1000'});
    case 'gui.settings.fieldThresholdRange':
      return tr(key, vars: const {'min': '0.1', 'max': '0.95'});
    default:
      return tr(key);
  }
}

String _saveFailedText(String error) =>
    tr('gui.settings.saveFailed', vars: {'error': error});

String _themeLabel(AppThemeMode mode) =>
    tr('gui.settings.theme.${mode.jsonValue}');

String _languageLabel(AppLanguage language) =>
    tr('gui.settings.language.${language.code}');

/// 权限模式显示本地化名称（v3 文案 `gui.permissionMode.*`），不暴露配置 id。
String _permissionLabel(PermissionModeOption option) {
  final localized = _maybeTr('gui.permissionMode.${option.label}');
  return localized ?? _maybeTr('mode.${option.label}.name') ?? option.label;
}

String _permissionDescription(PermissionModeOption option) =>
    tr('mode.${option.label}.desc');
