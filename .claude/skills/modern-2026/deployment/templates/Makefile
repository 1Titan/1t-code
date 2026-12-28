# 用途：本地与 CI 共用的门禁入口（安装、格式化、静态检查、测试、审计、构建）。
# 生成到：Makefile
# 占位符：<INSTALL_FROZEN_LOCKFILE_COMMAND> <FORMAT_WRITE_COMMAND> <FORMAT_CHECK_COMMAND> <LINT_COMMAND> <TYPECHECK_COMMAND> <BOUNDARY_CHECK_COMMAND> <TEST_WITH_COVERAGE_COMMAND> <E2E_TEST_COMMAND> <DEPENDENCY_AUDIT_COMMAND> <SECRET_SCAN_COMMAND> <BUILD_COMMAND>
# 规范：../standards.md

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := verify
.DELETE_ON_ERROR:
MAKEFLAGS += --warn-undefined-variables

.PHONY: install format format-check lint typecheck boundaries test e2e audit secret-scan build verify

install:
	<INSTALL_FROZEN_LOCKFILE_COMMAND>

format:
	<FORMAT_WRITE_COMMAND>

format-check:
	<FORMAT_CHECK_COMMAND>

lint:
	<LINT_COMMAND>

typecheck:
	<TYPECHECK_COMMAND>

boundaries:
	<BOUNDARY_CHECK_COMMAND>

test:
	<TEST_WITH_COVERAGE_COMMAND>

e2e:
	<E2E_TEST_COMMAND>

audit:
	<DEPENDENCY_AUDIT_COMMAND>

secret-scan:
	<SECRET_SCAN_COMMAND>

build:
	<BUILD_COMMAND>

verify: format-check lint typecheck boundaries test audit secret-scan build
