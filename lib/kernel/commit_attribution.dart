/// Who the commits and pull requests an agent writes credit: the
/// `chat.commitAttribution` setting. Read as each agent starts, so a change
/// applies to the agents started after it.
enum CommitAttribution {
  /// 1t-code: a `Co-Authored-By` trailer, and a line naming it under a
  /// pull request.
  onetcode,

  /// What the agent adds of its own (Claude Code: itself), as its own
  /// settings have it.
  agent,

  /// None.
  none;

  static const settingKey = 'chat.commitAttribution';

  /// When the setting is unset, or not one of these.
  static const fallback = onetcode;

  static const displayName = '1t-code';
  static const commitTrailer = 'Co-Authored-By: 1t-code <noreply@1t-code.dev>';
  static const pullRequestLine =
      '🤖 Generated with [1t-code](https://github.com/1Titan/1t-code)';

  /// The value written to settings.json.
  String get settingValue => this == onetcode ? '1t-code' : name;

  /// Accepts the current stored values, earlier spellings of 1t-code, and
  /// falls back for anything else (including unset or old upstream values).
  static CommitAttribution parse(Object? setting) => switch (setting) {
    '1t-code' || '1tcode' || 'onetcode' => onetcode,
    'agent' => agent,
    'none' => none,
    _ => fallback,
  };

  /// The setting as it is now; main() points it at settings.json.
  static CommitAttribution Function() current = () => fallback;
}
