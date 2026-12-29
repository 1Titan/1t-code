# Work Mode — Commit Summary (wm-commit)

## Commit
- Branch: `port/baocode`
- SHA: `3382cb6` — `feat(work-mode): add PPT work mode, slide vision tools and GitHub updates`
- Parent: `293bb20`
- Scope: 97 files changed, 7871 insertions(+), 650 deletions(-) (not pushed)

## Pre-commit checks
- `flutter analyze`: 0 errors, 680 info/warnings overall; 2 non-deprecated warnings in new test files
  (`test/chat/work_mode_test.dart:40` unused optional param `sid`; `test/workspace/work_mode_persistence_test.dart:11` unused `material.dart` import). Not blocking.
- `git status --short`: 34 modified + 14 untracked, all within work-mode / GitHub update scope.
- `.gitignore` verified: `/build/`, `/packages/*/build/`, `.dart_tool/` ignored; no build artifacts staged.
- Upstream reports present: impl-build.md, impl-review.md, impl-tests-run.md, shots-report.md,
  impl-update-verify.md, README.md, e2e-report.md, impl-analyze.md. None missing.

## What the commit contains
- Work/Agent mode switching (Shift+Tab, picker, per-workspace persistence) and four-kernel support.
- PPT system prompt (`lib/chat/work_prompt.dart`) and l10n (zh/en/vi).
- `ppt` / `ppt_edit` tools (`lib/workmode/ppt/`) with PowerPoint COM scripts (`assets/workmode/`),
  rendered slide images returned to the model (`packages/one_t_engine` tool images).
- GitHub Releases update source, Ed25519 signature verification (`lib/update/`), manifest tool,
  and `.github/workflows/release.yml`.
- Tests (`test/workmode/`, `test/workmode_e2e/`, `test/chat/`, `test/workspace/`, engine image test),
  docs (`docs/features/work-mode/`), examples, screenshot capture script.

## Post-commit state
- Working tree clean except this untracked report file.
- No push performed.
