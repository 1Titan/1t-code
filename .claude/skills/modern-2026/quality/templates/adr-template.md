<!--
用途：单条架构决策记录（ADR）模板，章节与字段对齐 MADR 4.0.0。
生成位置：docs/adr/NNNN-title.md（复制 docs/adr/0000-template.md 后，把 NNNN 改为四位递增编号，title 用连字符小写短标题）
占位符：<TITLE> <DECISION_MAKERS> <CONSULTED> <INFORMED> <CONTEXT> <DRIVER> <OPTION_A> <OPTION_B> <JUSTIFICATION> <POSITIVE_CONSEQUENCE> <NEGATIVE_CONSEQUENCE> <MIGRATION_AND_ROLLBACK> <CONFIRMATION> <OPTION_A_DESCRIPTION> <OPTION_A_PRO> <OPTION_A_NEUTRAL> <OPTION_A_CON> <OPTION_B_DESCRIPTION> <OPTION_B_PRO> <OPTION_B_NEUTRAL> <OPTION_B_CON> <MORE_INFO>
       （全部占位符如上；另：NNNN 为四位编号，YYYY-MM-DD 为日期格式，ADR-NNNN 为被取代/关联的 ADR 编号）
规范：../100k-quality-spec.md（第 5 节强制写 ADR 的情形与路径）、../../platforms/github.md（模板来源：https://adr.github.io/madr/ ，MADR 4.0.0，2024-09-17 发布）
填写约束：状态初始为 proposed；必填章节为背景与问题、备选方案（≥2 个）、决策结果、后果、备选方案优缺点、更多信息；
           决策驱动因素、确认方式在 MADR 4.0.0 中为可选，但确认方式应当填写以便 CI 或评审验证决策落地。
验证：填充完成后运行 grep -nE '<[A-Z_]+>|YYYY-MM-DD|NNNN' docs/adr/NNNN-*.md 应无输出（退出码 1）；markdownlint docs/adr/ 退出码 0。
-->

# ADR-NNNN：<TITLE>

<!-- MADR 4.0.0 把下列字段定义为可选 YAML front matter；本模板用列表保留同名字段，项目工具链要求 front matter 时再改为 --- 块。 -->
- 状态：proposed（何时必须改：接受改为 accepted；否决改为 rejected；被新 ADR 取代改为 superseded by ADR-NNNN；仍有效但不再推荐改为 deprecated）
- 日期：YYYY-MM-DD（本决策最后更新的日期）
- 决策人：<DECISION_MAKERS>
- 咨询对象：<CONSULTED>
- 知会对象：<INFORMED>

## 背景与问题

<CONTEXT>

<!-- 填写：要解决的问题、约束与现状，2–3 句话写清决策范围，可写成问句并附相关 Issue 链接。 -->

## 决策驱动因素

<!-- 可选章节：列出必须满足的质量属性、约束或力，至少 1 条；每条一个 <DRIVER> 占位符，按需增减条目。 -->
- <DRIVER>

## 备选方案

<!-- 至少列出两个方案；这里的每个方案名必须与下文“备选方案优缺点”中的 ### 标题逐字一致。 -->
- <OPTION_A>
- <OPTION_B>

## 决策结果

选择「<OPTION_A>」，因为 <JUSTIFICATION>。

### 后果

<!-- 可选章节但应当填写：至少各写一条正面与负面后果，说明受影响的质量属性。 -->
- 正面：<POSITIVE_CONSEQUENCE>
- 负面：<NEGATIVE_CONSEQUENCE>
- 迁移与回滚：<MIGRATION_AND_ROLLBACK>（对调用方/数据的影响、迁移步骤与回滚方式；无则写“无”）

### 确认方式

<!-- 可选章节但应当填写：写清如何在评审或 CI 中验证决策已落实，如自动化检查、测试或架构适应度函数。 -->
<CONFIRMATION>

## 备选方案优缺点

### <OPTION_A>

<OPTION_A_DESCRIPTION>

<!-- 填示例、简述或更多信息链接；下方三条对应 MADR 的 Good / Neutral / Bad，中性仅在权重不偏好坏时使用。 -->
- 优点：<OPTION_A_PRO>
- 中性：<OPTION_A_NEUTRAL>
- 缺点：<OPTION_A_CON>

### <OPTION_B>

<OPTION_B_DESCRIPTION>

- 优点：<OPTION_B_PRO>
- 中性：<OPTION_B_NEUTRAL>
- 缺点：<OPTION_B_CON>

## 更多信息

<MORE_INFO>

<!-- 填相关 Issue、PR、文档链接，后续或取代本决策的 ADR，以及何时、如何复审本决策。 -->
