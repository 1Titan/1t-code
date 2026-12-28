import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/domain/engine_contract.dart';
import 'package:one_t_code_gui/src/domain/settings_view.dart';

GuiSettings sampleSettings() => GuiSettings(
  theme: AppThemeMode.dark,
  language: AppLanguage.zh,
  provider: 'openai',
  model: 'gpt-5-codex',
  baseUrl: 'https://api.example.com/v1',
  apiKeyEnv: 'OPENAI_API_KEY',
  permissionMode: PermissionModeOption.plan,
  maxTurns: 25,
  autoCompact: false,
  compactThreshold: 0.7,
  sandbox: false,
  allowPrivateFetch: true,
  allowedDirs: const ['/tmp/a', '/tmp/b'],
  updateUrl: 'https://updates.example.com',
  outputStyle: 'concise',
  searchUrl: 'https://search.example.com',
  loadedFrom: const ['/home/u/.1t-code/settings.json'],
);

void main() {
  group('枚举映射', () {
    test('AppThemeMode 与 settings.theme 互转', () {
      expect(AppThemeMode.system.jsonValue, 'auto');
      expect(AppThemeMode.light.jsonValue, 'light');
      expect(AppThemeMode.dark.jsonValue, 'dark');
      expect(AppThemeMode.parse('dark'), AppThemeMode.dark);
      expect(AppThemeMode.parse('auto'), AppThemeMode.system);
      expect(AppThemeMode.parse('bogus'), AppThemeMode.system);
      expect(AppThemeMode.parse(null), AppThemeMode.system);
    });

    test('AppLanguage 与 gui.language 互转', () {
      expect(AppLanguage.values.map((e) => e.code).toList(), [
        'auto',
        'zh',
        'en',
      ]);
      expect(AppLanguage.parse('en'), AppLanguage.en);
      expect(AppLanguage.parse('zh'), AppLanguage.zh);
      expect(AppLanguage.parse('auto'), AppLanguage.system);
      expect(AppLanguage.parse('fr'), AppLanguage.system);
    });
  });

  group('validateGuiSettings', () {
    test('默认草稿无错误', () {
      expect(validateGuiSettings(const GuiSettingsDraft()), isEmpty);
    });

    test('provider 与 model 必填', () {
      final errors = validateGuiSettings(
        const GuiSettingsDraft(provider: '  ', model: ''),
      );
      expect(errors, {
        'provider': 'gui.settings.fieldRequired',
        'model': 'gui.settings.fieldRequired',
      });
    });

    test('URL 字段校验 http/https', () {
      const draft = GuiSettingsDraft(
        baseUrl: 'ftp://example.com',
        updateUrl: 'not a url',
        searchUrl: 'https://search.example.com',
      );
      final errors = validateGuiSettings(draft);
      expect(errors['baseUrl'], 'gui.settings.fieldUrl');
      expect(errors['updateUrl'], 'gui.settings.fieldUrl');
      expect(errors.containsKey('searchUrl'), isFalse);
      expect(
        validateGuiSettings(
          const GuiSettingsDraft(baseUrl: 'http://localhost:8080/v1'),
        ),
        isEmpty,
      );
      expect(
        validateGuiSettings(const GuiSettingsDraft(baseUrl: 'https://')),
        contains('baseUrl'),
      );
    });

    test('maxTurns 范围 1–1000', () {
      for (final bad in ['0', '1001', '-3', 'abc', '', '1.5']) {
        expect(
          validateGuiSettings(GuiSettingsDraft(maxTurns: bad))['maxTurns'],
          'gui.settings.fieldIntRange',
          reason: 'maxTurns=$bad',
        );
      }
      expect(
        validateGuiSettings(const GuiSettingsDraft(maxTurns: '1')),
        isEmpty,
      );
      expect(
        validateGuiSettings(const GuiSettingsDraft(maxTurns: '1000')),
        isEmpty,
      );
      expect(
        validateGuiSettings(const GuiSettingsDraft(maxTurns: ' 42 ')),
        isEmpty,
      );
    });

    test('compactThreshold 边界 0.1–0.95', () {
      for (final bad in ['0.09', '0.96', 'nan', 'abc', '', '-1']) {
        expect(
          validateGuiSettings(
            GuiSettingsDraft(compactThreshold: bad),
          )['compactThreshold'],
          'gui.settings.fieldThresholdRange',
          reason: 'compactThreshold=$bad',
        );
      }
      expect(
        validateGuiSettings(const GuiSettingsDraft(compactThreshold: '0.1')),
        isEmpty,
      );
      expect(
        validateGuiSettings(const GuiSettingsDraft(compactThreshold: '0.95')),
        isEmpty,
      );
    });

    test('autoCompact 关闭时不校验阈值', () {
      const draft = GuiSettingsDraft(autoCompact: false, compactThreshold: '5');
      expect(validateGuiSettings(draft), isEmpty);
    });
  });

  group('GuiSettingsDraft.toPatch', () {
    test('解析并裁剪原始字符串', () {
      const draft = GuiSettingsDraft(
        provider: ' openai ',
        model: ' gpt-5-codex ',
        baseUrl: ' https://api.example.com/v1 ',
        apiKeyEnv: '',
        permissionMode: 'plan',
        maxTurns: '42',
        autoCompact: false,
        compactThreshold: '0.65',
        sandbox: false,
        allowPrivateFetch: true,
        allowedDirs: ' /tmp/a \n\n/tmp/b\r\n /tmp/c ',
        updateUrl: '  ',
        outputStyle: 'concise',
        searchUrl: 'https://search.example.com',
      );
      final patch = draft.toPatch();
      expect(patch.provider, 'openai');
      expect(patch.model, 'gpt-5-codex');
      expect(patch.baseUrl, 'https://api.example.com/v1');
      expect(patch.apiKeyEnv, isNull);
      expect(patch.permissionMode, PermissionModeOption.plan);
      expect(patch.maxTurns, 42);
      expect(patch.autoCompact, isFalse);
      expect(patch.compactThreshold, 0.65);
      expect(patch.sandbox, isFalse);
      expect(patch.allowPrivateFetch, isTrue);
      expect(patch.allowedDirs, ['/tmp/a', '/tmp/b', '/tmp/c']);
      expect(patch.updateUrl, isNull);
      expect(patch.outputStyle, 'concise');
      expect(patch.searchUrl, 'https://search.example.com');
    });

    test('非法数字回退默认值', () {
      const draft = GuiSettingsDraft(maxTurns: 'x', compactThreshold: 'y');
      final patch = draft.toPatch();
      expect(patch.maxTurns, 50);
      expect(patch.compactThreshold, 0.8);
    });
  });

  group('GuiSettingsPatch.toJson', () {
    test('只输出已设置字段，可被 Settings.saveUserSettings 消费', () {
      final patch = GuiSettingsDraft.fromSettings(sampleSettings()).toPatch();
      final json = patch.toJson();
      expect(json['theme'], 'dark');
      expect(json['gui'], {'language': 'zh'});
      expect(json['provider'], 'openai');
      expect(json['model'], 'gpt-5-codex');
      expect(json['baseUrl'], 'https://api.example.com/v1');
      expect(json['apiKeyEnv'], 'OPENAI_API_KEY');
      expect(json['permissionMode'], PermissionModeOption.plan.label);
      expect(json['maxTurns'], 25);
      expect(json['autoCompact'], isFalse);
      expect(json['compactThreshold'], 0.7);
      expect(json['sandbox'], isFalse);
      expect(json['allowPrivateFetch'], isTrue);
      expect(json['allowedDirs'], ['/tmp/a', '/tmp/b']);
      expect(json['updateUrl'], 'https://updates.example.com');
      expect(json['outputStyle'], 'concise');
      expect(json['searchUrl'], 'https://search.example.com');
      expect(json.containsKey('loadedFrom'), isFalse);
      expect(json.containsKey('language'), isFalse);
    });

    test('空补丁输出空对象', () {
      expect(const GuiSettingsPatch().toJson(), isEmpty);
    });

    test('仅设置语言时只写 gui.language', () {
      expect(const GuiSettingsPatch(language: AppLanguage.en).toJson(), {
        'gui': {'language': 'en'},
      });
    });
  });

  group('GuiSettingsDraft.fromSettings 往返', () {
    test('settings → draft → patch 保留全部字段', () {
      final settings = sampleSettings();
      final draft = GuiSettingsDraft.fromSettings(settings);
      expect(validateGuiSettings(draft), isEmpty);
      final patch = draft.toPatch();
      expect(patch.theme, settings.theme);
      expect(patch.language, settings.language);
      expect(patch.provider, settings.provider);
      expect(patch.model, settings.model);
      expect(patch.baseUrl, settings.baseUrl);
      expect(patch.apiKeyEnv, settings.apiKeyEnv);
      expect(patch.permissionMode, settings.permissionMode);
      expect(patch.maxTurns, settings.maxTurns);
      expect(patch.autoCompact, settings.autoCompact);
      expect(patch.compactThreshold, settings.compactThreshold);
      expect(patch.sandbox, settings.sandbox);
      expect(patch.allowPrivateFetch, settings.allowPrivateFetch);
      expect(patch.allowedDirs, settings.allowedDirs);
      expect(patch.updateUrl, settings.updateUrl);
      expect(patch.outputStyle, settings.outputStyle);
      expect(patch.searchUrl, settings.searchUrl);
    });

    test('空可选字段转为 null', () {
      final settings = GuiSettings(
        theme: AppThemeMode.system,
        language: AppLanguage.system,
        provider: 'anthropic',
        model: 'claude-sonnet-4-5',
        baseUrl: null,
        apiKeyEnv: null,
        permissionMode: PermissionModeOption.defaultMode,
        maxTurns: 50,
        autoCompact: true,
        compactThreshold: 0.8,
        sandbox: true,
        allowPrivateFetch: false,
        allowedDirs: const [],
        updateUrl: null,
        outputStyle: null,
        searchUrl: null,
        loadedFrom: const [],
      );
      final draft = GuiSettingsDraft.fromSettings(settings);
      final patch = draft.toPatch();
      expect(patch.baseUrl, isNull);
      expect(patch.apiKeyEnv, isNull);
      expect(patch.updateUrl, isNull);
      expect(patch.outputStyle, isNull);
      expect(patch.searchUrl, isNull);
      expect(patch.allowedDirs, isEmpty);
      expect(draft.allowedDirs, '');
      final json = patch.toJson();
      expect(json.containsKey('baseUrl'), isFalse);
      expect(json['theme'], 'auto');
      expect(json['gui'], {'language': 'auto'});
    });
  });
}
