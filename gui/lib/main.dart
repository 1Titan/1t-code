import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:one_t_code/one_t_code.dart' show appVersion;

import 'src/app.dart';
import 'src/application/application.dart';
import 'src/infrastructure/engine_gateway.dart';
import 'src/l10n.dart';

String _resolveWorkingDirectory() {
  try {
    final cwd = Directory.current.path;
    if (Directory(cwd).existsSync()) return cwd;
  } on Object {
    // 当前目录不可访问时回退到用户主目录。
  }
  final env = Platform.environment;
  for (final key in const ['USERPROFILE', 'HOME']) {
    final home = env[key];
    if (home != null && home.trim().isNotEmpty) {
      try {
        if (Directory(home).existsSync()) return home;
      } on Object {
        // 忽略不可访问的候选目录。
      }
    }
  }
  return Directory.current.path;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final cwd = _resolveWorkingDirectory();
  final gateway = OneTEngineGateway(cwd: cwd);
  bindTranslator(gateway.translate);
  final controller = AppController(gateway: gateway, cwd: cwd);
  runApp(OneTApp(controller: controller, appVersion: appVersion));
}
