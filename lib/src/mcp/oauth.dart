import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../context/context.dart' show dataHome;
import '../core/errors.dart';
import '../core/sha256.dart';

class OAuthToken {
  final String accessToken;
  final String tokenType;
  final String? refreshToken;
  final DateTime? expiresAt;
  final String? scope;
  const OAuthToken({
    required this.accessToken,
    this.tokenType = 'Bearer',
    this.refreshToken,
    this.expiresAt,
    this.scope,
  });

  bool isExpired([DateTime? now, Duration skew = const Duration(seconds: 60)]) {
    final e = expiresAt;
    if (e == null) return false;
    return (now ?? DateTime.now()).add(skew).isAfter(e);
  }

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'token_type': tokenType,
        if (refreshToken != null) 'refresh_token': refreshToken,
        if (expiresAt != null) 'expires_at': expiresAt!.toUtc().toIso8601String(),
        if (scope != null) 'scope': scope,
      };

  factory OAuthToken.fromJson(Map<String, dynamic> j) => OAuthToken(
        accessToken: j['access_token'] as String? ?? '',
        tokenType: j['token_type'] as String? ?? 'Bearer',
        refreshToken: j['refresh_token'] as String?,
        expiresAt: DateTime.tryParse(j['expires_at'] as String? ?? ''),
        scope: j['scope'] as String?,
      );

  static OAuthToken fromTokenResponse(Map<String, dynamic> j) {
    final expiresIn = (j['expires_in'] as num?)?.toInt();
    return OAuthToken(
      accessToken: j['access_token']?.toString() ?? '',
      tokenType: j['token_type']?.toString() ?? 'Bearer',
      refreshToken: j['refresh_token']?.toString(),
      expiresAt: expiresIn == null ? null : DateTime.now().add(Duration(seconds: expiresIn)),
      scope: j['scope']?.toString(),
    );
  }
}

/// OAuth token 持久化：`<dataHome>/oauth/<server>.json`（POSIX 上尽量设为 600）。
class OAuthTokenStore {
  final String dir;
  OAuthTokenStore({String? dir}) : dir = dir ?? '$dataHome${Platform.pathSeparator}oauth';

  String _file(String serverName) {
    final safe = serverName.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    return '$dir${Platform.pathSeparator}$safe.json';
  }

  OAuthToken? load(String serverName) {
    final f = File(_file(serverName));
    if (!f.existsSync()) return null;
    try {
      final j = jsonDecode(f.readAsStringSync());
      if (j is! Map) return null;
      final t = OAuthToken.fromJson(j.cast<String, dynamic>());
      return t.accessToken.isEmpty ? null : t;
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  void save(String serverName, OAuthToken token) {
    final f = File(_file(serverName));
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(jsonEncode(token.toJson()));
    if (!Platform.isWindows) {
      try {
        Process.runSync('chmod', ['600', f.path]);
      } on ProcessException {
        // 忽略
      }
    }
  }

  void clear(String serverName) {
    final f = File(_file(serverName));
    try {
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException {
      // 忽略
    }
  }
}

String _b64UrlNoPad(List<int> bytes) => base64UrlEncode(bytes).replaceAll('=', '');

String generateCodeVerifier() {
  final rand = Random.secure();
  final bytes = List<int>.generate(32, (_) => rand.nextInt(256));
  return _b64UrlNoPad(bytes);
}

/// PKCE S256：challenge = BASE64URL(SHA256(verifier))，无填充。
String codeChallengeFor(String verifier) {
  final hex = sha256Hex(utf8.encode(verifier));
  final bytes = <int>[for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];
  return _b64UrlNoPad(bytes);
}

class OAuthConfig {
  final String clientId;
  final String? clientSecret;
  final String tokenUrl;
  final String? authorizationUrl;
  final String scopes;
  final String? redirectUri;
  final bool interactive;
  const OAuthConfig({
    required this.clientId,
    this.clientSecret,
    required this.tokenUrl,
    this.authorizationUrl,
    this.scopes = '',
    this.redirectUri,
    this.interactive = true,
  });

  factory OAuthConfig.fromJson(Map<String, dynamic> j, {bool interactive = true}) => OAuthConfig(
        clientId: j['clientId']?.toString() ?? '',
        clientSecret: j['clientSecret']?.toString(),
        tokenUrl: j['tokenUrl']?.toString() ?? '',
        authorizationUrl: j['authorizationUrl']?.toString(),
        scopes: j['scopes'] is List ? (j['scopes'] as List).join(' ') : (j['scopes']?.toString() ?? ''),
        redirectUri: j['redirectUri']?.toString(),
        interactive: interactive,
      );

  bool get canUseClientCredentials => authorizationUrl == null || authorizationUrl!.isEmpty;
}

/// 打开系统浏览器；测试可注入替换。
Future<void> defaultLaunchBrowser(String url) async {
  try {
    if (Platform.isWindows) {
      await Process.start('cmd.exe', ['/c', 'start', '', url], runInShell: false);
    } else if (Platform.isMacOS) {
      await Process.start('open', [url]);
    } else {
      await Process.start('xdg-open', [url]);
    }
  } on ProcessException {
    // 没有可用浏览器：由调用方提示超时或手动打开链接
  }
}

class OAuthClient {
  final OAuthConfig config;
  final Future<void> Function(String url) launchBrowser;
  OAuthClient(this.config, {Future<void> Function(String url)? launchBrowser})
      : launchBrowser = launchBrowser ?? defaultLaunchBrowser;

  Future<Map<String, dynamic>> _postToken(Map<String, String> form) async {
    final uri = Uri.tryParse(config.tokenUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw PlatformError('OAuth tokenUrl 非法：${config.tokenUrl}');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(uri);
      req.headers.set('content-type', 'application/x-www-form-urlencoded');
      req.headers.set('accept', 'application/json');
      req.write(form.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&'));
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final body = await utf8.decodeStream(resp).timeout(const Duration(seconds: 20));
      Map<String, dynamic> j = {};
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map) j = decoded.cast<String, dynamic>();
      } on FormatException {
        // 非 JSON 响应：保留空 map
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        final err = j['error']?.toString() ?? 'HTTP ${resp.statusCode}';
        final desc = j['error_description']?.toString();
        throw AuthError('OAuth 获取 token 失败：$err${desc == null ? '' : '（$desc）'}');
      }
      if (j['access_token'] == null) throw const AuthError('OAuth 响应缺少 access_token');
      return j;
    } on AuthError {
      rethrow;
    } on SocketException catch (e) {
      throw PlatformError('OAuth 连接失败：${e.message}');
    } on TimeoutException {
      throw const PlatformError('OAuth 请求超时');
    } finally {
      client.close(force: true);
    }
  }

  Future<OAuthToken> clientCredentials() async {
    if (config.clientId.isEmpty) throw const ConfigError('OAuth 缺少 clientId');
    final token = OAuthToken.fromTokenResponse(await _postToken({
      'grant_type': 'client_credentials',
      'client_id': config.clientId,
      if (config.clientSecret != null) 'client_secret': config.clientSecret!,
      if (config.scopes.isNotEmpty) 'scope': config.scopes,
    }));
    return token;
  }

  Future<OAuthToken> refresh(OAuthToken old) async {
    final rt = old.refreshToken;
    if (rt == null || rt.isEmpty) throw const AuthError('OAuth token 已过期且没有 refresh_token');
    final j = await _postToken({
      'grant_type': 'refresh_token',
      'refresh_token': rt,
      'client_id': config.clientId,
      if (config.clientSecret != null) 'client_secret': config.clientSecret!,
    });
    final fresh = OAuthToken.fromTokenResponse(j);
    // 服务端可能不轮换 refresh_token：保留旧的
    return OAuthToken(
      accessToken: fresh.accessToken,
      tokenType: fresh.tokenType,
      refreshToken: fresh.refreshToken ?? rt,
      expiresAt: fresh.expiresAt,
      scope: fresh.scope ?? old.scope,
    );
  }

  /// 授权码 + PKCE 流程：本地环回回调接收 code，再换取 token。
  Future<OAuthToken> authorizationCode({Duration timeout = const Duration(minutes: 5)}) async {
    if (config.authorizationUrl == null || config.authorizationUrl!.isEmpty) {
      throw const ConfigError('OAuth 缺少 authorizationUrl');
    }
    final authUri = Uri.parse(config.authorizationUrl!);
    final verifier = generateCodeVerifier();
    final challenge = codeChallengeFor(verifier);
    final state = _b64UrlNoPad(List<int>.generate(16, (_) => Random.secure().nextInt(256)));
    HttpServer? server;
    Uri? redirect;
    if (config.redirectUri != null && config.redirectUri!.isNotEmpty) {
      redirect = Uri.parse(config.redirectUri!);
    } else {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      redirect = Uri.parse('http://127.0.0.1:${server.port}/callback');
    }
    final codeCompleter = Completer<String>();
    StreamSubscription? sub;
    if (server != null) {
      sub = server.listen((req) async {
        final q = req.uri.queryParameters;
        if (req.uri.path != '/callback') {
          req.response.statusCode = 404;
          await req.response.close();
          return;
        }
        if (q['state'] != state) {
          req.response.statusCode = 400;
          req.response.write('state 不匹配');
          await req.response.close();
          return;
        }
        req.response.headers.contentType = ContentType.html;
        req.response.write('<!doctype html><meta charset="utf-8"><title>1t-code</title><p>授权完成，可以关闭此页面并回到终端。</p>');
        await req.response.close();
        if (!codeCompleter.isCompleted) {
          if (q['error'] != null) {
            codeCompleter.completeError(AuthError('OAuth 授权被拒绝：${q['error']}'));
          } else if (q['code'] != null) {
            codeCompleter.complete(q['code']!);
          } else {
            codeCompleter.completeError(const AuthError('OAuth 回调缺少 code'));
          }
        }
      });
    }
    final authorizeUrl = authUri.replace(queryParameters: {
      ...authUri.queryParameters,
      'response_type': 'code',
      'client_id': config.clientId,
      'redirect_uri': redirect.toString(),
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      'state': state,
      if (config.scopes.isNotEmpty) 'scope': config.scopes,
    });
    try {
      await launchBrowser(authorizeUrl.toString());
      final code = await codeCompleter.future.timeout(timeout,
          onTimeout: () => throw PlatformError('等待 OAuth 授权回调超时（请在浏览器中打开授权链接）'));
      final j = await _postToken({
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': redirect.toString(),
        'client_id': config.clientId,
        'code_verifier': verifier,
        if (config.clientSecret != null) 'client_secret': config.clientSecret!,
      });
      return OAuthToken.fromTokenResponse(j);
    } finally {
      await sub?.cancel();
      await server?.close(force: true);
    }
  }
}

/// 管理单个 MCP 服务器的 OAuth 生命周期：加载 → 过期刷新 → 失效强制刷新/重新授权。
class OAuthManager {
  final String serverName;
  final OAuthConfig config;
  final OAuthTokenStore store;
  final OAuthClient _client;
  OAuthToken? _cached;

  OAuthManager({
    required this.serverName,
    required this.config,
    OAuthTokenStore? store,
    Future<void> Function(String url)? launchBrowser,
  })  : store = store ?? OAuthTokenStore(),
        _client = OAuthClient(config, launchBrowser: launchBrowser);

  Future<OAuthToken> _obtain() async {
    final token = config.canUseClientCredentials || !config.interactive
        ? await _client.clientCredentials()
        : await _client.authorizationCode();
    store.save(serverName, token);
    _cached = token;
    return token;
  }

  /// 返回可用 access token；过期则刷新。
  Future<String> accessToken() async {
    var t = _cached ?? store.load(serverName);
    if (t == null || t.isExpired()) {
      if (t != null && t.refreshToken != null && t.refreshToken!.isNotEmpty) {
        try {
          t = await _client.refresh(t);
          store.save(serverName, t);
          _cached = t;
          return t.accessToken;
        } on AuthError {
          store.clear(serverName);
        }
      }
      t = await _obtain();
    }
    _cached = t;
    return t.accessToken;
  }

  /// 收到 401 后强制刷新一次。
  Future<String> forceRefresh() async {
    final t = _cached ?? store.load(serverName);
    if (t != null && t.refreshToken != null && t.refreshToken!.isNotEmpty) {
      try {
        final fresh = await _client.refresh(t);
        store.save(serverName, fresh);
        _cached = fresh;
        return fresh.accessToken;
      } on AuthError {
        store.clear(serverName);
      }
    }
    final obtained = await _obtain();
    return obtained.accessToken;
  }
}
