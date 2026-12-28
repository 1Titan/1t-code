import 'dart:convert';
import 'dart:io';

/// 测试用 hook：读取 stdin JSON，总是返回 block 决策。
Future<void> main() async {
  final input = await stdin.transform(const Utf8Decoder(allowMalformed: true)).join();
  Map<String, dynamic> payload = {};
  try {
    payload = (jsonDecode(input) as Map).cast<String, dynamic>();
  } on FormatException {
    // 忽略
  }
  stdout.writeln(jsonEncode({
    'decision': 'block',
    'reason': 'blocked by test hook (event=${payload['hook_event_name']})',
  }));
}
