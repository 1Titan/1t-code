<!--
用途：单条架构决策记录（ADR）模板（已按项目实际填写的 ADR 示例，新决策复制本文件后重命名）。
生成位置：docs/adr/NNNN-title.md（复制本文件后把 0000 改为四位递增编号，title 用连字符小写短标题）
占位符：无（全部占位符已替换为本项目实际决策；新 ADR 按下列章节填写）
规范：.claude/skills/modern-2026/quality/100k-quality-spec.md（第 5 节强制写 ADR 的情形与路径）、
      .claude/skills/modern-2026/platforms/github.md（模板来源：https://adr.github.io/madr/ ，MADR 4.0.0）
填写约束：状态初始为 proposed；必填章节为背景与问题、备选方案（≥2 个）、决策结果、后果、备选方案优缺点、更多信息；
          决策驱动因素、确认方式可选但应当填写，以便 CI 或评审验证决策落地。
-->

# ADR-0000：仓库级标准配置与质量门禁基线

- 状态：accepted
- 日期：2026-12-28
- 决策人：项目维护者 boxiaolanya2008
- 咨询对象：无
- 知会对象：仓库贡献者

## 背景与问题

仓库缺少仓库级标准配置（`.editorconfig`、`analysis_options.yaml`、`Makefile`、`lefthook.yml`、CI 工作流、Dependabot、CODEOWNERS、SECURITY、CHANGELOG、ADR 目录），质量门禁只靠本地手工执行 `dart analyze` 与 `dart test`。项目约束为零第三方运行时依赖、dev 依赖仅 `test`，且现有 113 个 Dart 源码文件中 106 个未按 `dart format` 默认风格格式化，无法在不改动大量源码的前提下直接开启全量格式化阻断。

## 决策驱动因素

- 不新增任何运行时依赖，保持 dev 依赖仅 `test`
- 门禁命令必须在现有代码上以退出码 0 通过，不通过 ignore/关闭规则掩盖历史问题
- CI 与本地任务入口使用同一套命令与配置

## 备选方案

- 内联严格规则集的 `analysis_options.yaml` + 渐进式门禁
- 引入 `package:lints` 并全仓一次性格式化

## 决策结果

选择「内联严格规则集的 `analysis_options.yaml` + 渐进式门禁」，因为可在零新增依赖、零源码改动的前提下让 `dart analyze` 以退出码 0 生效，并通过 `strict-casts` 与零告警 lint 规则集固化基线，后续按技术债逐项启用剩余规则与格式化。

### 后果

- 正面：静态分析基线显式化；CI 具备可阻断门禁；本地与 CI 命令统一到 `Makefile`
- 负面：`strict-raw-types`/`strict-inference` 与部分 lint 规则因现有代码告警暂未启用；根包格式化阻断延后，仅 `gui/` 执行 format check
- 迁移与回滚：无数据或调用方迁移；回滚可删除或还原 `analysis_options.yaml`、`Makefile`、`.github/**` 等配置文件

### 确认方式

CI 的 `quality` job 运行 `dart analyze`、`dart test`、构建与密钥扫描；`gui` job 运行 `dart format --output=none --set-exit-if-changed`、`flutter analyze`、`flutter test`。

## 备选方案优缺点

### 内联严格规则集的 `analysis_options.yaml` + 渐进式门禁

不依赖 `lints` 包，直接在根 `analysis_options.yaml` 内联规则；只启用当前代码零告警的规则，未启用项登记技术债。

- 优点：零新增依赖、不触碰既有 Dart 源码、立即获得可执行门禁
- 中性：规则集需随代码整改逐步扩充
- 缺点：需人工维护规则清单，无法自动继承 Dart 官方 recommended 集合的后续更新

### 引入 `package:lints` 并全仓一次性格式化

新增 `lints` dev 依赖并 include 官方规则集，同时一次性运行 `dart format` 改造全部 113 个文件。

- 优点：规则集跟随官方维护；格式化风格统一
- 中性：规则集变更会引入新告警
- 缺点：与“dev 依赖仅 test”约束冲突；一次性格式化产生超大 diff，干扰并行开发与代码审查，且未验证全量格式化后测试行为不变

## 更多信息

- 审计报告：`docs/audit-report.md`（第 2 节仓库配置缺失清单）
- 技术债登记：`docs/tech-debt.md`（TD-229 起）
- 复审条件：根包格式化基线统一或引入 `lints` 依赖时重新评审本决策
