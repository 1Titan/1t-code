<!--
用途：漏洞报告政策（支持版本、私密报告渠道、响应时限、披露流程）。
生成到：SECURITY.md（仓库根目录；GitHub 在 Security and quality → Reporting → Security policy 中展示）
占位符：
  <SECURITY_EMAIL>：安全团队收件邮箱；不提供邮件渠道时删除正文中含该占位符的整句，只保留 Private vulnerability reporting。
  <SLA_DAYS>：确认收到的时限（正整数工作日，按团队实际响应能力填写，如 3 或 5）。
规范：../../github.md
前置配置：公开仓库需在 Settings → Security and quality → Advanced Security 中开启 Private vulnerability reporting，否则正文中的优先渠道不可用。
生成后验证：提交到默认分支后打开 Security and quality → Reporting → Security policy，确认页面正常渲染且正文中两个占位符都已替换为真实值（头部注释中的占位符说明保留不影响）。
-->

# Security Policy

## Supported Versions

| Version | Supported |
| --- | --- |
| 最新主版本 | 是 |
| 更早版本 | 仅接收问题报告，不保证修复 |

## Reporting a Vulnerability

不要通过公开 Issue、PR 或讨论区报告安全问题。

报告渠道：优先使用仓库的 Private vulnerability reporting 功能；不可用时发送邮件至 `<SECURITY_EMAIL>`。

请在报告中包含：受影响版本、复现步骤或 PoC、影响评估、可能的修复建议。

我们会在 `<SLA_DAYS>` 个工作日内确认收到，经确认的问题按严重程度优先修复并发布安全版本；修复发布前请勿公开细节，修复发布后可在你同意的情况下公开致谢。
