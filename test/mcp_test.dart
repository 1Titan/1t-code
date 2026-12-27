import 'dart:io';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

void main() {
  test('MCP stdio：连接、发现工具、调用、失败隔离与关闭', () async {
    final dir = await Directory.systemTemp.createTemp('1t_mcp_');
    final fixture = File('test/fixtures/fake_mcp_server.dart').absolute.path;
    final configs = {
      'fake': McpServerConfig(
        command: Platform.resolvedExecutable,
        args: ['run', fixture],
      ),
      'broken': McpServerConfig(
        command: Platform.isWindows ? 'cmd.exe' : '/bin/sh',
        args: Platform.isWindows ? ['/c', 'exit 1'] : ['-c', 'exit 1'],
      ),
    };
    final manager = await McpManager.connectAll(configs, cwd: dir.path);
    expect(manager.clients.map((c) => c.serverName), ['fake']);
    expect(manager.errors.single, contains('broken'));

    final discovered = await manager.discoverTools();
    final names = discovered.tools.map((t) => t.spec.name).toList();
    expect(names, containsAll(['mcp__fake__echo', 'mcp__fake__fail']));
    expect(discovered.errors, isEmpty);

    final registry = ToolRegistry();
    registry.registerAll(discovered.tools);
    final echo = registry['mcp__fake__echo']!;
    expect(echo.spec.risk, Risk.exec); // MCP 工具默认按执行类处理（需审批）
    final ctx = ToolContext(cwd: dir.path, cancel: CancelToken());
    final ok = await echo.execute({'text': '你好'}, ctx);
    expect(ok.isError, isFalse);
    expect(ok.content, contains('echo:你好'));
    expect(ok.content, contains('untrusted_mcp_output'));

    final fail = await registry['mcp__fake__fail']!.execute({}, ctx);
    expect(fail.isError, isTrue);
    expect(fail.content, contains('boom'));

    // schema 由适配器校验
    final bad = await echo.execute({'wrong': 1}, ctx);
    expect(bad.isError, isTrue);

    await manager.close();
    await dir.delete(recursive: true);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
