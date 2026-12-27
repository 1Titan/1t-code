import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:one_t_code/one_t_code.dart';
import 'package:test/test.dart';

int _crc32(List<int> data) {
  var crc = 0xffffffff;
  for (final b in data) {
    crc ^= b;
    for (var k = 0; k < 8; k++) {
      crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xedb88320 : crc >>> 1;
    }
  }
  return crc ^ 0xffffffff;
}

/// 构造最小 PNG（8 位 RGBA，filter 0，非隔行）。
Uint8List makePngRgba(int width, int height, List<int> rgba) {
  final raw = <int>[];
  for (var y = 0; y < height; y++) {
    raw.add(0);
    raw.addAll(rgba.sublist(y * width * 4, (y + 1) * width * 4));
  }
  final idat = ZLibCodec().encoder.convert(raw);
  final out = BytesBuilder();
  void chunk(String type, List<int> body) {
    final len = ByteData(4)..setUint32(0, body.length);
    out.add(len.buffer.asUint8List());
    final tb = [...ascii.encode(type), ...body];
    out.add(tb);
    final crc = ByteData(4)..setUint32(0, _crc32(tb));
    out.add(crc.buffer.asUint8List());
  }

  out.add([137, 80, 78, 71, 13, 10, 26, 10]);
  final ihdr = BytesBuilder()
    ..add((ByteData(4)..setUint32(0, width)).buffer.asUint8List())
    ..add((ByteData(4)..setUint32(0, height)).buffer.asUint8List())
    ..add([8, 6, 0, 0, 0]);
  chunk('IHDR', ihdr.toBytes());
  chunk('IDAT', idat);
  chunk('IEND', const []);
  return out.toBytes();
}

void main() {
  group('Sixel 与 PNG 解码', () {
    test('PNG 解码（RGBA、RGB、索引色）与像素值', () {
      // 2x2: 红 绿 / 蓝 白（RGBA）
      final rgba = [
        255, 0, 0, 255, 0, 255, 0, 255, //
        0, 0, 255, 255, 255, 255, 255, 255,
      ];
      final png = makePngRgba(2, 2, rgba);
      final img = decodePng(png)!;
      expect(img.width, 2);
      expect(img.height, 2);
      expect(img.rgba, rgba);
      expect(decodePng(Uint8List.fromList([1, 2, 3])), isNull);
      expect(decodePng(Uint8List.fromList(utf8.encode('not a png at all, definitely not'))), isNull);
    });

    test('Sixel 编码：头部、调色板、运行长度与结束符', () {
      final rgba = [
        255, 0, 0, 255, 255, 0, 0, 255, 255, 0, 0, 255, 255, 0, 0, 255, // 第一行 4 个红
        0, 0, 255, 255, 0, 0, 255, 255, 0, 0, 255, 255, 0, 0, 255, 255, // 第二行 4 个蓝
      ];
      final img = decodePng(makePngRgba(4, 2, rgba))!;
      final sixel = encodeSixel(img);
      expect(sixel.startsWith('\x1bPq"1;1;4;2'), isTrue);
      expect(sixel.endsWith('\x1b\\'), isTrue);
      expect(sixel, contains('#0;2;100;0;0'));
      expect(sixel, contains('#1;2;0;0;100'));
      // 4 个相同像素使用 RLE：!4 后跟六位值（红只在 bit0=1 → 63+1=64 '@'；蓝 bit1 → 63+2=65 'A'）
      expect(sixel, contains('!4@'));
      expect(sixel, contains('!4A'));
      expect(sixel, contains(r'$'));
      // 透明像素不进入调色板
      final transparent = <int>[
        0, 0, 0, 0, 255, 0, 0, 255, //
      ];
      final t = encodeSixel(RgbaImage(2, 1, Uint8List.fromList(transparent)));
      expect(t, isNot(contains('#1;')));
    });

    test('从 base64 PNG 生成 Sixel；非法输入返回空', () {
      final png = makePngRgba(1, 1, [0, 255, 0, 255]);
      final seq = sixelFromPngBase64(base64Encode(png));
      expect(seq, isNotNull);
      expect(seq!, startsWith('\x1bPq'));
      expect(seq, endsWith('\x1b\\'));
      expect(sixelFromPngBase64('!!!not-base64!!!'), isNull);
      expect(sixelFromPngBase64(base64Encode(utf8.encode('not png'))), isNull);
    });

    test('Sixel 协议探测与按协议编码', () {
      expect(detectImageProtocol({'TERM': 'foot'}), ImageProtocol.sixel);
      expect(detectImageProtocol({'TERM': 'xterm-256color', 'SIXEL': '1'}), ImageProtocol.sixel);
      expect(detectImageProtocol({'TERM': 'mlterm'}), ImageProtocol.sixel);
      final png = makePngRgba(1, 1, [255, 255, 255, 255]);
      final seq = encodeImageForTerminal(ImageProtocol.sixel, base64Encode(png));
      expect(seq, startsWith('\x1bPq'));
      expect(encodeImageForTerminal(ImageProtocol.sixel, base64Encode(utf8.encode('x'))), '');
    });
  });

  group('MCP OAuth', () {
    late HttpServer server;
    late String base;
    // 授权服务器状态
    final issuedCodes = <String, String>{}; // code -> challenge
    final validRefresh = <String>{};
    String? validToken;
    int tokenSeq = 0;
    final tokenRequests = <Map<String, String>>[];
    String? lastAuthorizeChallenge;
    String? lastRedirectUri;

    setUp(() async {
      issuedCodes.clear();
      validRefresh.clear();
      validToken = null;
      tokenSeq = 0;
      tokenRequests.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      base = 'http://127.0.0.1:${server.port}';
      server.listen((req) async {
        if (req.method == 'POST' && req.uri.path == '/token') {
          final raw = await utf8.decoder.bind(req).join();
          final form = Uri.splitQueryString(raw);
          tokenRequests.add(form);
          Map<String, dynamic> resp;
          switch (form['grant_type']) {
            case 'client_credentials':
              if (form['client_id'] != 'c1' || form['client_secret'] != 's1') {
                req.response.statusCode = 401;
                req.response.write(jsonEncode({'error': 'invalid_client'}));
                await req.response.close();
                return;
              }
              validToken = 'cc-token-${++tokenSeq}';
              resp = {'access_token': validToken, 'token_type': 'Bearer', 'expires_in': 3600};
            case 'authorization_code':
              final code = form['code'];
              final challenge = issuedCodes[code];
              final verifier = form['code_verifier'] ?? '';
              if (challenge == null || codeChallengeFor(verifier) != challenge || form['client_id'] != 'c1') {
                req.response.statusCode = 400;
                req.response.write(jsonEncode({'error': 'invalid_grant', 'error_description': 'bad code or verifier'}));
                await req.response.close();
                return;
              }
              validRefresh.add('ac-refresh');
              validToken = 'ac-token';
              resp = {
                'access_token': 'ac-token',
                'token_type': 'Bearer',
                'expires_in': 3600,
                'refresh_token': 'ac-refresh',
                'scope': form['scope'] ?? '',
              };
            case 'refresh_token':
              if (!validRefresh.contains(form['refresh_token'])) {
                req.response.statusCode = 400;
                req.response.write(jsonEncode({'error': 'invalid_grant'}));
                await req.response.close();
                return;
              }
              final nextRefresh = 'ref-${++tokenSeq}';
              validRefresh
                ..clear()
                ..add(nextRefresh);
              validToken = 'refreshed-token-$tokenSeq';
              resp = {'access_token': validToken, 'token_type': 'Bearer', 'expires_in': 3600, 'refresh_token': nextRefresh};
            default:
              req.response.statusCode = 400;
              await req.response.close();
              return;
          }
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(resp));
          await req.response.close();
          return;
        }
        if (req.method == 'GET' && req.uri.path == '/authorize') {
          final q = req.uri.queryParameters;
          lastAuthorizeChallenge = q['code_challenge'];
          lastRedirectUri = q['redirect_uri'];
          final code = 'code-${issuedCodes.length + 1}';
          issuedCodes[code] = q['code_challenge'] ?? '';
          req.response.statusCode = 302;
          req.response.headers.set('location', '${q['redirect_uri']}?code=$code&state=${q['state']}');
          await req.response.close();
          return;
        }
        if (req.method == 'POST' && req.uri.path == '/mcp') {
          final auth = req.headers.value('authorization');
          if (validToken == null || auth != 'Bearer $validToken') {
            req.response.statusCode = 401;
            req.response.headers.set('www-authenticate', 'Bearer error="invalid_token"');
            await req.response.close();
            return;
          }
          final body = (jsonDecode(await utf8.decoder.bind(req).join()) as Map).cast<String, dynamic>();
          final id = body['id'];
          if (id == null) {
            req.response.statusCode = 202;
            await req.response.close();
            return;
          }
          Map<String, dynamic> result;
          switch (body['method']) {
            case 'initialize':
              result = {'protocolVersion': '2024-11-05', 'capabilities': {'tools': {}}};
            case 'tools/list':
              result = {
                'tools': [
                  {
                    'name': 'whoami',
                    'description': 'echo auth',
                    'inputSchema': {'type': 'object', 'properties': {}}
                  }
                ]
              };
            case 'tools/call':
              result = {
                'content': [
                  {'type': 'text', 'text': 'ok:$auth'}
                ]
              };
            default:
              result = <String, dynamic>{};
          }
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result}));
          await req.response.close();
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('PKCE 工具函数与 token 存取', () {
      final v = generateCodeVerifier();
      expect(v.length, greaterThanOrEqualTo(43));
      expect(v, isNot(contains('=')));
      expect(codeChallengeFor(v), isNot(equals(v)));
      expect(codeChallengeFor(v), equals(codeChallengeFor(v)));
      // 已知向量：RFC 7636 示例 verifier 的 S256 challenge
      expect(codeChallengeFor('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'), 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
      final tmp = Directory.systemTemp.createTempSync('1t_oauth_');
      final store = OAuthTokenStore(dir: tmp.path);
      expect(store.load('srv'), isNull);
      store.save('srv', OAuthToken(accessToken: 'a', refreshToken: 'r', expiresAt: DateTime.now().add(const Duration(hours: 1))));
      final loaded = store.load('srv')!;
      expect(loaded.accessToken, 'a');
      expect(loaded.refreshToken, 'r');
      expect(loaded.isExpired(), isFalse);
      expect(loaded.isExpired(DateTime.now().add(const Duration(hours: 2))), isTrue);
      store.clear('srv');
      expect(store.load('srv'), isNull);
      tmp.deleteSync(recursive: true);
    });

    test('client_credentials 获取 token 并访问资源', () async {
      final tmp = Directory.systemTemp.createTempSync('1t_oauth_cc_');
      final client = McpHttpClient(
        serverName: 'cc',
        config: McpServerConfig(type: 'http', url: '$base/mcp', oauth: {
          'clientId': 'c1',
          'clientSecret': 's1',
          'tokenUrl': '$base/token',
          'scopes': 'mcp:read',
        }),
        oauthStore: OAuthTokenStore(dir: tmp.path),
      );
      await client.start();
      final tools = await client.listTools();
      expect(tools.single.name, 'whoami');
      final r = await client.callTool('whoami', {});
      expect(r.text, 'ok:Bearer cc-token-1');
      final req0 = tokenRequests.first;
      expect(req0['grant_type'], 'client_credentials');
      expect(req0['scope'], 'mcp:read');
      expect(req0['client_secret'], 's1');
      final saved = OAuthTokenStore(dir: tmp.path).load('cc');
      expect(saved?.accessToken, 'cc-token-1');
      await client.stop();
      tmp.deleteSync(recursive: true);
    });

    test('401 时强制刷新：过期的 refresh_token 换新 token 并重试成功', () async {
      final tmp = Directory.systemTemp.createTempSync('1t_oauth_rf_');
      final storeDir = tmp.path;
      final store = OAuthTokenStore(dir: storeDir);
      // 预置过期 token（带 refresh_token）
      validRefresh.add('ref-old');
      validToken = 'server-side-valid';
      store.save(
          'rf',
          OAuthToken(
            accessToken: 'stale-token',
            refreshToken: 'ref-old',
            expiresAt: DateTime.now().subtract(const Duration(minutes: 5)),
          ));
      final client = McpHttpClient(
        serverName: 'rf',
        config: McpServerConfig(type: 'http', url: '$base/mcp', oauth: {
          'clientId': 'c1',
          'clientSecret': 's1',
          'tokenUrl': '$base/token',
        }),
        oauthStore: store,
      );
      await client.start();
      // initialize 时 token 已过期 → 先 refresh 再请求
      expect(tokenRequests.where((t) => t['grant_type'] == 'refresh_token').length, 1);
      expect(tokenRequests.first['refresh_token'], 'ref-old');
      final r1 = await client.callTool('whoami', {});
      expect(r1.text, contains('refreshed-token-1'));
      // 服务端轮换：让当前 token 失效 → 客户端应 refresh 后重试一次
      validToken = 'rotated-elsewhere';
      validRefresh.add('ref-1');
      final r2 = await client.callTool('whoami', {});
      expect(r2.text, contains('refreshed-token-2'));
      expect(tokenRequests.where((t) => t['grant_type'] == 'refresh_token').length, 2);
      final saved = store.load('rf');
      expect(saved?.refreshToken, 'ref-2');
      await client.stop();
      tmp.deleteSync(recursive: true);
    });

    test('授权码 + PKCE 流程：浏览器回调后换取 token 并持久化', () async {
      final tmp = Directory.systemTemp.createTempSync('1t_oauth_ac_');
      final store = OAuthTokenStore(dir: tmp.path);
      final launched = <String>[];
      final client = McpHttpClient(
        serverName: 'ac',
        config: McpServerConfig(type: 'http', url: '$base/mcp', oauth: {
          'clientId': 'c1',
          'tokenUrl': '$base/token',
          'authorizationUrl': '$base/authorize',
          'scopes': ['mcp:read', 'mcp:write'],
        }),
        oauthStore: store,
        launchBrowser: (url) async {
          launched.add(url);
          // 模拟浏览器：访问授权端点并跟随 302 到环回回调
          final c = HttpClient();
          try {
            final req = await c.getUrl(Uri.parse(url));
            final resp = await req.close();
            await resp.drain<void>();
          } finally {
            c.close(force: true);
          }
        },
      );
      await client.start();
      expect(launched.single, contains('code_challenge='));
      expect(launched.single, contains('code_challenge_method=S256'));
      expect(launched.single, contains('response_type=code'));
      expect(launched.single, contains('scope=mcp%3Aread+mcp%3Awrite'));
      expect(lastAuthorizeChallenge, isNotNull);
      final tools = await client.listTools();
      expect(tools.single.name, 'whoami');
      final r = await client.callTool('whoami', {});
      expect(r.text, 'ok:Bearer ac-token');
      final acReq = tokenRequests.firstWhere((t) => t['grant_type'] == 'authorization_code');
      expect(acReq['code_verifier'], isNotEmpty);
      expect(acReq['redirect_uri'], lastRedirectUri);
      expect(store.load('ac')?.accessToken, 'ac-token');
      expect(store.load('ac')?.refreshToken, 'ac-refresh');
      await client.stop();
      tmp.deleteSync(recursive: true);
    });

    test('凭据错误映射为 AuthError，McpManager 隔离失败服务器', () async {
      final tmp = Directory.systemTemp.createTempSync('1t_oauth_bad_');
      final bad = McpHttpClient(
        serverName: 'bad',
        config: McpServerConfig(type: 'http', url: '$base/mcp', oauth: {
          'clientId': 'c1',
          'clientSecret': 'wrong',
          'tokenUrl': '$base/token',
        }),
        oauthStore: OAuthTokenStore(dir: tmp.path),
      );
      await expectLater(bad.start(), throwsA(isA<AuthError>()));
      final manager = await McpManager.connectAll({
        'bad': McpServerConfig(type: 'http', url: '$base/mcp', oauth: {
          'clientId': 'c1',
          'clientSecret': 'wrong',
          'tokenUrl': '$base/token',
        }),
      }, cwd: tmp.path);
      expect(manager.clients, isEmpty);
      expect(manager.errors.single, contains('bad'));
      tmp.deleteSync(recursive: true);
    });
  });
}
