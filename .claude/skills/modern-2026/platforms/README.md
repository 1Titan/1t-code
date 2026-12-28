# platforms —— 代码托管与协作平台（GitHub / GitLab）

**定位**：代码托管平台的仓库规则、分支保护、CI 安全、协作流程规范。

- 必读规范：`github.md`（组织与仓库设置、Rulesets、Actions 安全与权限、OIDC、安全与供应链、PR/Issue/Release、自查）
- 必读规范：`gitlab.md`（项目与权限、受保护分支与 MR、CI/CD 安全、安全扫描、MR/Issue 协作、自查）
- 关联模块：CI 门禁内容见 `../deployment/standards.md`；质量阈值见 `../quality/100k-quality-spec.md`；提交与评审风格见 `../bigtech/coding-standards.md`

## 生成到项目的文件

从 `templates/github/` 复制到项目：

- `dependabot.yml` → `.github/dependabot.yml`
- `workflows/codeql.yml` → `.github/workflows/codeql.yml`
- `pull_request_template.md` → `.github/pull_request_template.md`
- `ISSUE_TEMPLATE/bug_report.md`、`ISSUE_TEMPLATE/feature_request.md`、`ISSUE_TEMPLATE/question.md` → `.github/ISSUE_TEMPLATE/`
- `SECURITY.md` → `SECURITY.md`（替换 `<SECURITY_EMAIL>`、`<SLA_DAYS>`）

GitLab 项目没有独立模板目录：把上述 PR/Issue 模板内容分别放到 `.gitlab/merge_request_templates/` 与 `.gitlab/issue_templates/`；`CODEOWNERS` 使用根目录 `CODEOWNERS` 或 `.gitlab/CODEOWNERS` 并按其语法调整。Rulesets / 受保护分支通过平台 Settings 配置，字段以平台最新文档为准；模板中的 `<PACKAGE_ECOSYSTEM>`、`<CODEQL_LANGUAGE>`、`<CODEQL_BUILD_MODE>` 等占位符按项目替换（每个模板头部的注释列出全部占位符）。
