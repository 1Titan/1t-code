# extensions

可扩展能力：skills、自定义命令、子代理、hooks、输出风格、插件与 skill 命令。

- `skills.dart`：`SkillRegistry.discover` 扫描用户/项目/兼容/插件目录下的 `*/SKILL.md`，提供渐进披露索引。
- `skill_commands.dart`：扫描 `<cwd>/.agent/skills/*/SKILL.md`，目录名为 `/命令名`，`composeMessage` 拼接 skill 正文与用户消息。
- `commands.dart`：自定义命令 `.1t-code/commands`、子代理 `.1t-code/agents` 发现与 `/review` 提示词生成。
- `hooks.dart`、`output_styles.dart`、`plugins.dart`：生命周期 hook、输出风格、插件安装/移除。
