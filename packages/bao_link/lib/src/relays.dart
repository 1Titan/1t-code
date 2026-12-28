/// Built-in relays, for when two ends cannot reach each other directly:
/// both keep to them, and a connection goes through one until a direct
/// path is found, or for good when none is.
///
/// 1t-code ships no built-in relay (the upstream BaoCode relays are not
/// used): the list is empty by default, and only the user's own relays
/// ([linkRelays]'s `custom`) are used.
const defaultLinkRelays = <String>[];

/// Built-in relays that have been retired (NXDOMAIN). Empty now that no
/// built-in relay is shipped; kept for cached relay lists.
const retiredLinkRelays = <String>{};

/// Drops [retiredLinkRelays] from [urls] when another relay is present.
List<String> filterActiveRelays(Iterable<String> urls) {
  final normalized = <String>{
    for (final url in urls) parseRelayUrl(url) ?? url,
  };
  final active = [
    for (final url in normalized)
      if (!retiredLinkRelays.contains(url)) url,
  ];
  return active.isNotEmpty ? active : normalized.toList();
}

/// [text] as a relay URL (`https://host[:port]`, a bare host taken as
/// https), or null when it is not one.
String? parseRelayUrl(String text) {
  var value = text.trim();
  if (value.isEmpty || value.contains(RegExp(r'\s'))) return null;
  if (!value.contains('://')) value = 'https://$value';
  final Uri uri;
  try {
    uri = Uri.parse(value);
  } on FormatException {
    return null;
  }
  if ((uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) {
    return null;
  }
  if (uri.path.isNotEmpty && uri.path != '/') return null;
  final port = uri.hasPort ? ':${uri.port}' : '';
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  return '${uri.scheme}://$host$port';
}

/// The relays to keep to: BaoCode's, and the user's own [custom] ones (a
/// self-hosted one, say). iroh keeps to the nearest that answers.
List<String> linkRelays([List<String> custom = const []]) => {
  ...defaultLinkRelays,
  for (final url in custom) ?parseRelayUrl(url),
}.toList();
