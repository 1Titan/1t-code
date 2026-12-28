import 'package:flutter_test/flutter_test.dart';
import 'package:one_t_code_gui/src/domain/slash_commands.dart';

void main() {
  group('kBuiltinSlashCommands', () {
    test('包含 19 条命令且顺序与设计稿一致', () {
      expect(kBuiltinSlashCommands, hasLength(19));
      expect(kBuiltinSlashCommands.map((c) => c.id).toList(), [
        'help',
        'clear',
        'new',
        'mode',
        'model',
        'thinking',
        'resume',
        'compact',
        'stats',
        'context',
        'cost',
        'todos',
        'skills',
        'agents',
        'mcp',
        'doctor',
        'permissions',
        'orchestrator',
        'exit',
      ]);
    });

    test('id 不含斜杠且描述 key 以 gui.cmd. 开头并唯一', () {
      final keys = <String>{};
      for (final command in kBuiltinSlashCommands) {
        expect(command.id.startsWith('/'), isFalse);
        expect(command.descriptionKey, 'gui.cmd.${command.id}');
        expect(keys.add(command.descriptionKey), isTrue);
      }
    });

    test('仅 orchestrator 需要参数', () {
      final required = kBuiltinSlashCommands
          .where((c) => c.needsArg)
          .map((c) => c.id)
          .toList();
      expect(required, ['orchestrator']);
    });

    test('运行中可用命令为只读集合', () {
      final busy = kBuiltinSlashCommands
          .where((c) => c.runsWhileBusy)
          .map((c) => c.id)
          .toSet();
      expect(busy, {
        'help',
        'stats',
        'context',
        'cost',
        'todos',
        'mode',
        'model',
        'thinking',
      });
    });

    test('带参数提示的命令集合正确', () {
      final withUsage = kBuiltinSlashCommands
          .where((c) => c.usageKey != null)
          .map((c) => c.id)
          .toSet();
      expect(withUsage, {
        'mode',
        'model',
        'thinking',
        'resume',
        'orchestrator',
      });
      for (final command in kBuiltinSlashCommands.where(
        (c) => c.usageKey != null,
      )) {
        expect(command.usageKey, 'gui.cmd.${command.id}.usage');
      }
    });
  });

  group('findSlashCommand', () {
    test('匹配命令名并忽略斜杠、空白与大小写', () {
      expect(findSlashCommand('mode')?.id, 'mode');
      expect(findSlashCommand('/mode')?.id, 'mode');
      expect(findSlashCommand('  /THINKING ')?.id, 'thinking');
    });

    test('未知或空输入返回 null', () {
      expect(findSlashCommand('nope'), isNull);
      expect(findSlashCommand(''), isNull);
      expect(findSlashCommand('/'), isNull);
    });
  });

  group('filterSlashCommands', () {
    test('空查询返回全部命令', () {
      expect(filterSlashCommands(''), hasLength(19));
      expect(filterSlashCommands('/'), hasLength(19));
      expect(filterSlashCommands('   '), hasLength(19));
    });

    test('前缀匹配优先于子串匹配', () {
      final result = filterSlashCommands('c');
      final prefixIds = result.take(4).map((c) => c.id).toList();
      expect(prefixIds, ['clear', 'compact', 'context', 'cost']);
      expect(result, hasLength(19));
    });

    test('忽略前导斜杠与大小写', () {
      expect(filterSlashCommands('/MO').map((c) => c.id).toList(), [
        'mode',
        'model',
      ]);
      expect(filterSlashCommands('ORCH').map((c) => c.id).toList(), [
        'orchestrator',
      ]);
    });

    test('可匹配描述 key 子串', () {
      expect(filterSlashCommands('gui.cmd.stats').map((c) => c.id).toList(), [
        'stats',
      ]);
      expect(filterSlashCommands('zzz'), isEmpty);
    });

    test('无参数前缀的子串命中按内置顺序返回', () {
      expect(filterSlashCommands('/thinking.usage').map((c) => c.id).toList(), [
        'thinking',
      ]);
    });
  });
}
