<!--
用途：技术债与门禁豁免的唯一登记台账。
生成位置：docs/tech-debt.md
占位符：<PATH>、<CONTENT>、<IMPACT>、<PLAN>、<OWNER>、<RULE_AND_LOCATION>、<REASON>、<SCOPE>、<MITIGATION>（全部：<PATH> <CONTENT> <IMPACT> <PLAN> <OWNER> <RULE_AND_LOCATION> <REASON> <SCOPE> <MITIGATION>；日期格式 YYYY-MM-DD，ID 格式 TD-NNN / EX-NNN）
规范：../100k-quality-spec.md（第 8 节技术债登记、第 12 节豁免流程）
-->

# 技术债与门禁豁免登记

## 填写与流转规则

- 何时必须改：任何被延后的 `TODO`，或任何绕过 lint / 类型 / 覆盖率 / 规模阈值的豁免，必须在同一 PR 中追加一行；无记录的 `TODO` 或豁免视为违规。
- 示例行只说明列格式：首次使用时删除示例行，或把示例行的 `<...>` 与 YYYY-MM-DD 全部替换为第一条真实记录。
- ID 单调递增、关闭后不复用：技术债用 `TD-NNN`，门禁豁免用 `EX-NNN`。
- 状态只能取：技术债 `open` → `done` 或 `expired`；豁免 `active` → `revoked` 或 `expired`。关闭时只改状态，保留原行、原内容和登记日期。
- 每条记录必须同时有负责人和到期日期；`open` / `active` 行不得留空或保留占位符。到期前必须完成偿还，或由负责人重新评审后更新偿还计划与到期日期；过期未处理改为 `expired`。
- 豁免必须写明具体规则、原因、影响范围、替代缓解措施、到期日期与负责人，禁止用于新代码的常规写法。
- 表格每行必须保持 9 列（以 `|` 分隔），列顺序与表头一致。

## 技术债

| ID | 位置 | 内容 | 影响 | 偿还计划 | 到期日期 | 负责人 | 状态 | 登记日期 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| TD-001 | `<PATH>` | `<CONTENT>` | `<IMPACT>` | `<PLAN>` | YYYY-MM-DD | `<OWNER>` | open | YYYY-MM-DD |

## 门禁豁免

| ID | 规则与位置 | 原因 | 影响范围 | 替代缓解措施 | 到期日期 | 负责人 | 状态 | 登记日期 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| EX-001 | `<RULE_AND_LOCATION>` | `<REASON>` | `<SCOPE>` | `<MITIGATION>` | YYYY-MM-DD | `<OWNER>` | active | YYYY-MM-DD |
