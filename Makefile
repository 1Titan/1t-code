# 用途：本地与 CI 共用的门禁入口（安装、格式化、静态检查、测试、审计、构建）。
# 生成位置：仓库根目录 Makefile
# 占位符：无
# 规范：.claude/skills/modern-2026/deployment/standards.md
#
# 说明：
# - 根包零运行时依赖，dev 依赖仅 test；`dart analyze` 同时承担 lint 与类型检查（Dart 单一静态分析器），
#   lint 与 typecheck 复用同一命令，避免重复维护。
# - gui/ 是独立 Flutter 包，其格式化、分析、测试、构建目标依赖本机已安装 Flutter SDK；
#   本机未安装 Flutter 时 gui-* 目标会失败，属预期。默认 `verify` 仅覆盖根包，
#   gui 门禁通过 `verify-gui` 单独执行（需要 Flutter 3.50.4）。
# - boundaries 目标当前仅输出未配置提示（TD-234：架构边界/循环依赖检查尚未落地）。

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := verify
.DELETE_ON_ERROR:
MAKEFLAGS += --warn-undefined-variables

.PHONY: install format format-check gui-format-check lint typecheck boundaries test coverage audit secret-scan build gui-analyze gui-test gui-build verify-gui verify

install:
	dart pub get --enforce-lockfile

format:
	dart format lib bin tool test

format-check:
	dart format --output=none --set-exit-if-changed lib bin tool test

gui-format-check:
	cd gui && dart format --output=none --set-exit-if-changed lib test tool

lint:
	dart analyze

typecheck:
	dart analyze

boundaries:
	@echo "architecture boundary check is not configured yet (see docs/tech-debt.md TD-234)"

test:
	dart test --coverage=coverage

coverage: test
	@echo "coverage data written to coverage/ (lcov conversion requires package:coverage, not a current dependency)"

audit:
	dart pub outdated --no-dev-dependencies

secret-scan:
	@if git grep -nEI 'AKIA[0-9A-Z]{16}|-----BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----|sk-[A-Za-z0-9_-]{20,}|ghp_[A-Za-z0-9]{36}' -- lib bin tool scripts; then \
		echo "potential secret detected"; exit 1; \
	else \
		echo "secret scan clean"; \
	fi

build:
	dart compile exe bin/1t.dart -o build/1t.exe

gui-analyze:
	cd gui && flutter pub get && flutter analyze

gui-test:
	cd gui && flutter test --coverage && dart run tool/check_coverage.dart

gui-build:
	cd gui && flutter build windows --release

verify-gui: gui-format-check gui-analyze gui-test

verify: format-check lint typecheck boundaries test audit secret-scan build
