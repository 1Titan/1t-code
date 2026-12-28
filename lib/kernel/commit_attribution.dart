/// Who the commits and pull requests an agent writes credit: the
/// `chat.commitAttribution` setting. Read as each agent starts, so a change
/// applies to the agents started after it.
enum CommitAttribution {
  /// 1t-code: a `Co-Authored-By` trailer, and a line naming it under a
  /// pull request. The enum value keeps its upstream name for stored
  /// settings compatibility.
  baocode,

  /// What the agent adds of its own (Claude Code: itself), as its own
  /// settings have it.
  agent,

  /// None.
  none;

  static const settingKey = 'chat.commitAttribution';

  /// When the setting is unset, or not one of these.
  static const fallback = baocode;

  static const baoCodeCommit = 'Co-Authored-By: 1t-code <noreply@1t-code.dev>';
  static const baoCodePullRequest =
      '🤖 Generated with [1t-code](https://github.com/1Titan/1t-code)';

  static CommitAttribution parse(Object? setting) =>
      values.where((value) => value.name == setting).firstOrNull ?? fallback;

  /// The setting as it is now; main() points it at settings.json.
  static CommitAttribution Function() current = () => fallback;
}
