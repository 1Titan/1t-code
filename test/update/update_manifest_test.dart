import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:baocode/update/update_manifest.dart';
import 'package:baocode/update/version.dart';

final _signature = base64.encode(List.filled(64, 7));

const _origin = 'https://updates.1t-code.test';
final _manifestUri = Uri.parse('$_origin/latest.json');
final _policy = UpdateUrlPolicy.forManifest(_manifestUri);

Map<String, Object?> _asset({
  String url = '$_origin/releases/1.2.0/BaoCode-1.2.0-setup.exe',
  Object? size = 1000,
  Object? sha256,
  Object? signature,
}) => {
  'url': url,
  'size': ?size,
  'sha256': sha256 ?? 'a' * 64,
  'signature': signature ?? _signature,
};

String _manifest({
  Object? version = '1.2.0+12',
  Map<String, Object?>? platforms,
  Object? notes,
  Object? minimumVersion,
}) => jsonEncode({
  'version': ?version,
  'pubDate': '2026-10-04T00:00:00Z',
  'notes': ?notes,
  'minimumVersion': ?minimumVersion,
  'platforms':
      platforms ??
      {
        'windows-x64': _asset(),
        'macos-arm64': _asset(
          url: '$_origin/releases/1.2.0/BaoCode-1.2.0-mac.zip',
        ),
      },
});

UpdateManifest _parse(String text, {UpdateUrlPolicy? policy}) =>
    UpdateManifest.parse(text, policy: policy ?? _policy);

Matcher _invalid(String part) => throwsA(
  isA<UpdateManifestException>().having(
    (e) => e.message,
    'message',
    contains(part),
  ),
);

void main() {
  group('UpdateManifest', () {
    test('reads the release, its notes and downloads', () {
      final manifest = _parse(
        _manifest(notes: {'en': 'Fixes', 'zh': '修复'}, minimumVersion: '1.0.0'),
      );
      expect(manifest.version, AppVersion.parse('1.2.0+12'));
      expect(manifest.pubDate, DateTime.utc(2026, 10, 4));
      expect(manifest.minimumVersion, AppVersion.parse('1.0.0'));
      expect(manifest.notesFor('zh'), '修复');
      expect(manifest.notesFor('fr'), 'Fixes');
      final asset = manifest.assetFor('windows-x64')!;
      expect(asset.size, 1000);
      expect(asset.sha256, 'a' * 64);
      expect(asset.fileName, 'BaoCode-1.2.0-setup.exe');
      expect(manifest.platforms, containsAll(['windows-x64', 'macos-arm64']));
    });

    test('names a download by its path, whatever its query', () {
      // tool/release_manifest.dart ends links in the file's hash, so a
      // release redone is not served from the CDN's cache of the old one;
      // and adds `downloads`, for the site, which the app has no use for.
      final text = jsonEncode({
        ...jsonDecode(
          _manifest(
            platforms: {
              'windows-x64': _asset(
                url:
                    '$_origin/releases/1.2.0/'
                    'BaoCode-1.2.0-setup.exe?sha256=0123456789abcdef',
              ),
            },
          ),
        ),
        'downloads': {
          'macos': {'url': '$_origin/x.dmg', 'size': 1},
        },
      });
      final asset = _parse(text).assetFor('windows-x64')!;
      expect(asset.fileName, 'BaoCode-1.2.0-setup.exe');
      expect(asset.url.query, 'sha256=0123456789abcdef');
    });

    test('a platform it has no download for has none', () {
      final manifest = _parse(_manifest(platforms: {'windows-x64': _asset()}));
      expect(manifest.assetFor('macos-arm64'), isNull);
    });

    test('notes may be one text, or none', () {
      expect(_parse(_manifest(notes: 'Fixes')).notesFor('zh'), 'Fixes');
      expect(_parse(_manifest()).notesFor('en'), isNull);
    });

    test('is refused without what it needs', () {
      expect(() => _parse('not json'), _invalid('not JSON'));
      expect(() => _parse('[]'), _invalid('not an object'));
      expect(() => _parse(_manifest(version: null)), _invalid('version'));
      expect(() => _parse(_manifest(version: 'latest')), _invalid('version'));
      expect(
        () => _parse(_manifest(minimumVersion: 'soon')),
        _invalid('minimumVersion'),
      );
      expect(
        () => _parse(jsonEncode({'version': '1.0.0'})),
        _invalid('platforms'),
      );
    });

    test("a platform's wrong entry keeps only that platform's users", () {
      final manifest = _parse(
        _manifest(
          platforms: {
            'windows-x64': _asset(size: null),
            'macos-arm64': _asset(
              url: '$_origin/releases/1.2.0/BaoCode-1.2.0-mac.zip',
            ),
          },
        ),
      );
      expect(manifest.assetFor('macos-arm64'), isNotNull);
      expect(() => manifest.assetFor('windows-x64'), _invalid('size'));
    });

    test('a field missing or wrong in a download is refused', () {
      UpdateManifest entry(Map<String, Object?> asset) =>
          _parse(_manifest(platforms: {'windows-x64': asset}));
      for (final (asset, field) in [
        (_asset(size: 0), 'size'),
        (_asset(size: '1000'), 'size'),
        (_asset(sha256: 'abc'), 'sha256'),
        (_asset(sha256: 'g' * 64), 'sha256'),
        (_asset(signature: 'not base64!'), 'signature'),
        (_asset(signature: base64.encode([1, 2, 3])), 'signature'),
        ({..._asset()}..remove('url'), 'url'),
      ]) {
        expect(
          () => entry(asset).assetFor('windows-x64'),
          _invalid(field),
          reason: '$asset',
        );
      }
    });

    test('only the manifest origin is allowed besides GitHub', () {
      UpdateManifest at(String url) =>
          _parse(_manifest(platforms: {'windows-x64': _asset(url: url)}));
      for (final url in [
        'http://updates.1t-code.test/releases/x.exe',
        'https://evil.example/x.exe',
        'https://updates.1t-code.test.evil.example/x.exe',
        'https://notupdates.1t-code.test/x.exe',
        'https://updates.1t-code.test:8443/x.exe',
        'https://user@updates.1t-code.test/x.exe',
        'ftp://updates.1t-code.test/x.exe',
        'file:///tmp/x.exe',
        '/releases/x.exe',
      ]) {
        expect(
          () => at(url).assetFor('windows-x64'),
          _invalid('https'),
          reason: url,
        );
      }
      for (final url in [
        'https://updates.1t-code.test/releases/x.exe',
        'https://UPDATES.1T-CODE.TEST/releases/x.exe',
      ]) {
        expect(at(url).assetFor('windows-x64'), isNotNull, reason: url);
      }
    });

    test('defaults to the GitHub releases manifest and github.com links', () {
      expect(
        defaultManifestUrl,
        'https://github.com/1Titan/1t-code/releases/latest/download/'
        'update-manifest.json',
      );
      expect(UpdateUrlPolicy.domain, 'github.com');
      expect(
        () => UpdateManifest.parse(
          _manifest(platforms: {'windows-x64': _asset()}),
        ).assetFor('windows-x64'),
        _invalid('github.com'),
      );
      UpdateManifest at(String url) => UpdateManifest.parse(
        _manifest(platforms: {'windows-x64': _asset(url: url)}),
      );
      for (final url in [
        'https://github.com/1Titan/1t-code/releases/download/v1.2.0/'
            '1t-code-1.2.0-setup.exe?sha256=0123456789abcdef',
        'https://github.com/1Titan/1t-code/releases/download/v1.2.0/'
            '1t-code-1.2.0-setup.exe',
      ]) {
        expect(at(url).assetFor('windows-x64'), isNotNull, reason: url);
      }
      for (final url in [
        'http://github.com/1Titan/1t-code/releases/download/v1.2.0/x.exe',
        'https://github.com.evil.example/1Titan/1t-code/x.exe',
        'https://notgithub.com/1Titan/1t-code/x.exe',
        'https://github.com:8443/1Titan/1t-code/x.exe',
        'https://user@github.com/1Titan/1t-code/x.exe',
        'https://evil.example/x.exe',
      ]) {
        expect(
          () => at(url).assetFor('windows-x64'),
          _invalid('https'),
          reason: url,
        );
      }
    });

    test("a manifest from elsewhere may link to its own origin", () {
      final policy = UpdateUrlPolicy.forManifest(
        Uri.parse('http://127.0.0.1:8080/latest.json'),
      );
      UpdateManifest at(String url) => UpdateManifest.parse(
        _manifest(platforms: {'windows-x64': _asset(url: url)}),
        policy: policy,
      );
      expect(
        at('http://127.0.0.1:8080/x.exe').assetFor('windows-x64'),
        isNotNull,
      );
      expect(
        () => at('https://other.example/x.exe').assetFor('windows-x64'),
        _invalid('https'),
      );
      expect(
        () => at('http://127.0.0.1:9090/x.exe').assetFor('windows-x64'),
        _invalid('https'),
      );
      expect(
        UpdateUrlPolicy.forManifest(Uri.parse(defaultManifestUrl)).extraOrigins,
        isEmpty,
      );
    });

    test('writes itself back as it reads', () {
      final manifest = _parse(
        _manifest(notes: {'en': 'Fixes'}, minimumVersion: '1.0.0'),
      );
      final again = UpdateManifest.parse(
        jsonEncode(manifest.toJson()),
        policy: _policy,
      );
      expect(again.version, manifest.version);
      expect(again.minimumVersion, manifest.minimumVersion);
      expect(again.notes, manifest.notes);
      expect(again.pubDate, manifest.pubDate);
      expect(
        again.assetFor('macos-arm64')!.toJson(),
        manifest.assetFor('macos-arm64')!.toJson(),
      );
    });
  });
}
