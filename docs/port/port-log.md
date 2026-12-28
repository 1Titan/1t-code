# BaoCode → 1t-code 移植执行日志（port-prep）

日期：2026-12-28
目标目录：`D:\31702\1t-code`（只改这里，未触碰 `D:\31702\baocode`，未 push）

## 0. 起始状态

- 仓库 `origin https://github.com/1Titan/1t-code.git`，分支 `main`，HEAD `0b8d260`；工作树有 137 项未提交改动（109 M / 4 D / 24 ??，含 `docs/port/*.md`）

## 1. 备份、快照、标签、分支

```bash
cd /d/31702/1t-code
git status --short | wc -l          # 137
git add -A                           # exit 0（大量 LF→CRLF 提示属警告）
git commit -m 'chore: snapshot legacy 1t-code before BaoCode port'
# exit 0
git tag legacy/pre-baocode           # exit 0
git checkout -b port/baocode         # exit 0
```

- 快照提交 SHA：`49b6cbec6f33074caf58c6d2a8a74bda8bc2f20e`（父提交 `0b8d260`）；回滚标签：`legacy/pre-baocode` → `49b6cbe`
- 当前分支：`port/baocode`；提交后工作树干净（`git status --short | wc -l` = 0）

## 2. 保存 docs/port

```bash
rm -rf /tmp/bc-port-docs && cp -r /d/31702/1t-code/docs/port /tmp/bc-port-docs
# exit 0，9 个文件：agent-core chat diff-1tcode editor-ide env-probe other-features overview platform-native shell-ui
```

## 3. 清空旧代码（保留 .git）

```bash
find . -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
# exit 1：rm: cannot remove './gui': Device or resource busy
```

- 除空目录 `gui/` 外全部删除；`gui/` 为空但被某进程句柄占用（cwd/锁），重试 `rm -rf gui` 仍 busy（exit 1），保留该空目录（0 文件，不影响构建）。
- `.git/HEAD` 保持 `ref: refs/heads/port/baocode`，`git log --oneline -1` 仍为 `49b6cbe`。

## 4. 复制 BaoCode（严禁复制 .git）

- 本机 git-bash 无 `rsync`（`which rsync` 未找到），改用 `tar` 管道：
- 源 `baocode` 不含 `.dart_tool` / `build`，含自带 `.git`（90M，已排除）

```bash
tar -C /d/31702/baocode --exclude=.git --exclude=.dart_tool --exclude=build --exclude=node_modules -cf - . \
  | tar -C /d/31702/1t-code -xf -
# tar_exit = 0,0；耗时 77s
```

- 复制前确认 `ls -a | grep .git` 仅原仓库；复制后确认：
  - `git log --oneline -1` = `49b6cbe chore: snapshot legacy 1t-code before BaoCode port`
  - `git branch --show-current` = `port/baocode`；`head -3 .git/HEAD` = `ref: refs/heads/port/baocode`
  - 1t-code/.git 未被覆盖

## 5. 恢复 docs/port

```bash
mkdir -p docs/port && cp -r /tmp/bc-port-docs/. docs/port/   # exit 0
```

- baocode 自带 `docs/` 原样保留，`docs/port/` 并列其中（本文件即新增于此）。

## 6. 一致性校验（diff）

```bash
diff -rq --exclude=.git --exclude=.dart_tool --exclude=build --exclude=node_modules \
  /d/31702/baocode /d/31702/1t-code
# diff_exit=1（有差异），共 2 行
```

差异明细（仅以下 2 项，均属预期）：
1. `Only in /d/31702/1t-code/docs: port`（恢复的侦察文档 + 本日志）
2. `Only in /d/31702/1t-code: gui`（第 3 步无法删除的空目录，0 文件）

其余 5494 个文件逐字节一致。

## 7. 依赖与初步检查

环境：`export PATH="/d/DevTool/flutter/bin:$PATH:/d/.cargo/bin"`；Flutter 3.50.4 stable（framework fd84ba6db8，2026-12-18）

### flutter pub get

```bash
flutter pub get
# pubget_exit=0；耗时 168s
# "Changed 5 dependencies!"：listen 1.0.1 新增（传递依赖），
#   test 1.31.1→1.32.0、test_api 0.7.12→0.7.14、test_core 0.6.18→0.6.20、vector_math 2.4.0→2.4.4
# 41 packages have newer versions incompatible with dependency constraints
```

- 生成的 `pubspec.lock` 相对 baocode 原 lock 有上述 5 项更新（由当前 SDK/解析决定），保留在工作区未提交。
- 生成物：`.dart_tool/`、`build/`、`.flutter-plugins-dependencies`，均被 `.gitignore` 忽略（第 35/39/36 行），不进入 git status。

### 复制后工作树 git 统计（未 add、未 commit）

- `git status --short | wc -l` = 848：612 D（旧 1t-code 文件相对快照被移除）、8 M（两项目同路径不同内容，如 `.gitignore`、README 等）、228 `??`（BaoCode 新文件/目录，含 `docs/port/` 与本日志）
- 符合预期：全部为「旧树删除 vs 新树未跟踪」，未做任何暂存。

### flutter analyze

```bash
flutter analyze > /tmp/bc-analyze.txt 2>&1
# analyze_exit=1；耗时 81s
# "669 issues found. (ran in 31.6s)"
```

- 严重级别统计：error = **0**，warning = **0**，info = **669**（全部为 `deprecated_member_use`：`package:flutter/material.dart`、`GlobalMaterialLocalizations` 等在 Flutter 3.50.4 中弃用，提示改用 `material_ui` / `cupertino_ui`；分布于 lib/、tool/ 等，属上游代码对新 SDK 的弃用提示，非错误）
- 与侦察阶段「analyze 0 error」一致（exit 1 仅因存在 info）。

## 8. 已知遗留 / 后续注意

- `gui/` 空目录残留（busy 无法删，0 文件）；后续任何进程释放后可 `rmdir gui`。baocode 自身无 gui 目录，不参与构建。
- `.dart_tool/`、`build/`、`.flutter-plugins-dependencies`、更新后的 `pubspec.lock` 已生成但未提交；根 `pubspec.lock` 为 BaoCode 版本（5 项依赖升级）。
- 工作区未 `git add` / `git commit` / `git clean` / `git push`，全部 5494 个 BaoCode 文件保留为未跟踪状态，供用户检查后决定提交。
- analyze 的 669 条 info 为 Flutter 3.50.4 弃用告警，如需清零可迁移 import 到 `material_ui`/`cupertino_ui`（本轮未改源码）。
- 回滚：`git checkout main && git reset --hard legacy/pre-baocode`。
