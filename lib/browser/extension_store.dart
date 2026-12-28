import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../platform/data_dir.dart';
import '../workspace/editor_launcher.dart' show openExternal;
import 'browser_bridge.dart';

/// Where the browser extension is got. 1t-code has no extension store
/// backend: [extensionManifestUrl] and [extensionZipUrl] are empty by
/// default, so no request is made and no upstream download is offered.
/// [fallback] stays the Chrome Web Store page of the fixed extension id
/// (the published listing is still the upstream one until 1t-code
/// publishes its own build); [zip] falls back to the repository folder.
abstract final class ExtensionStore {
  /// Store-manifest URL; empty disables fetching it.
  static const extensionManifestUrl = '';

  /// Downloadable extension zip URL; empty disables it.
  static const extensionZipUrl = '';

  static final manifest = Uri.parse(extensionManifestUrl);

  /// The extension's page, by its id: the store's address for it.
  static final fallback = Uri.https(
    'chromewebstore.google.com',
    '/detail/${BrowserBridge.extensionIds.first}',
  );

  /// Where unpacked builds are got; the repository folder until 1t-code
  /// publishes its own packaged extension.
  static const repositoryFolder =
      'https://github.com/1Titan/1t-code/tree/main/browser_extension';

  /// The zip to load unpacked: [extensionZipUrl], or the repository folder
  /// while it is empty.
  static final zip = Uri.parse(
    extensionZipUrl.isEmpty ? repositoryFolder : extensionZipUrl,
  );

  /// The store's page as last known: fetched, or kept; [fallback] before.
  static Uri get page => _page ?? fallback;
  static Uri? _page;

  static Future<Uri>? _fetched;

  /// Fetches the store's page, once a run (again after [reset]); [page]
  /// is it once done. Never fails: what was kept, or [fallback].
  static Future<Uri> fetch({
    @visibleForTesting Uri? from,
    @visibleForTesting String? cacheDir,
  }) => _fetched ??= _fetch(from ?? manifest, cacheDir);

  /// [fetch]'s page, waiting for it [patience] at most: a click opens the
  /// page then, the one known so far if the site is slow.
  static Future<Uri> resolve({
    Duration patience = const Duration(seconds: 2),
  }) => fetch().timeout(patience, onTimeout: () => page);

  /// Opens the store's page in the user's browser.
  static Future<void> openPage() async => openExternal('${await resolve()}');

  /// Opens [zip]: the browser downloads it.
  static Future<void> openZip() => openExternal('$zip');

  @visibleForTesting
  static void reset() {
    _page = null;
    _fetched = null;
  }

  static Future<Uri> _fetch(Uri from, String? cacheDir) async {
    final kept = File(
      p.join(cacheDir ?? DataDirectory.current.cacheDir, 'browser', 'store'),
    );
    try {
      if (_valid(await kept.readAsString()) case final url?) _page = url;
    } on FileSystemException {
      // None kept yet.
    }
    // No store manifest configured (1t-code's default): never ask the network.
    if (from.host.isEmpty) return page;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.getUrl(from).timeout(_timeout);
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        return page;
      }
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_timeout);
      final store = switch (jsonDecode(text)) {
        {'store': final String store} => _valid(store),
        _ => null,
      };
      if (store != null && store != _page) {
        _page = store;
        await kept.parent.create(recursive: true);
        await writeFileAtomically(kept, '$store');
      }
    } on Object catch (error) {
      debugPrint('extension store: $error');
    } finally {
      client.close(force: true);
    }
    return page;
  }

  static const _timeout = Duration(seconds: 8);

  /// [text] as the store's page: https, on the store's own hosts.
  static Uri? _valid(String text) => switch (Uri.tryParse(text.trim())) {
    final url?
        when url.scheme == 'https' &&
            (url.host == 'chromewebstore.google.com' ||
                url.host == 'chrome.google.com') =>
      url,
    _ => null,
  };
}
