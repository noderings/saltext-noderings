# saltext-noderings

Salt extension for NodeRings: execution module, state module and Salt Cloud driver, built from
the salt-extension copier template.

## Commands

- Full check (all pre-commit hooks, then the unit tests): `make check`
- Lint only, the exact CI command: `make lint` (= `pre-commit run --all-files`, pre-commit 4.7.0)
- Apply formatting (isort, black, pyupgrade, whitespace): `make fmt`
- One hook on one file: `uvx pre-commit@4.7.0 run black --files src/saltext/noderings/utils/dns.py`
  (hook ids: `isort`, `black`, `pyupgrade`, `bandit-salt`, `lint-src`, `lint-tests`, `actionlint`)
- Unit tests: `make unit` (or `pytest tests/unit` in a venv with `pip install -e ".[tests]"`)
- `make hooks` turns on the pre-push hook that runs `make lint`.

Some hooks fix files in place and then fail; run `make lint` again after reviewing the diff.

## Toolchain

- This repository does not use Ruff. Linting is pylint (`.pylintrc`, run through nox),
  formatting is black (100 columns) and isort (one import per line), security is bandit.
- Tool versions live in `.pre-commit-config.yaml` (SHA-pinned). Keep the `black` and `isort`
  pins in `pyproject.toml` (`dev_extra`) and in `.claude/hooks/lint-edited.sh` equal to them.
- Python 3.11 is the lowest supported version; do not use newer syntax.

## Generated and template files

- `src/saltext/noderings/version.py` is written by setuptools_scm; it is not tracked.
- `docs/ref/**/*.rst` stubs are created by the `check-docs` hook; let the hook write them.
- `CHANGELOG.md` is written by release-please. Do not edit it or add towncrier fragments.
- `noxfile.py`, `.pylintrc`, `tools/` and `.pre-commit-hooks/` come from the copier template
  (`.copier-answers.yml`); change them with `copier update`, not by hand.

## Rules

- Never silence a check (nolint, eslint-disable, noqa, type: ignore, `as any`,
  rubocop:disable, `pylint: disable`, `# nosec`) to get green. Fix the cause. A suppression
  needs the specific rule name and a reason.
- `src/saltext/noderings/utils/` is plain Python with no Salt dunders; keep it that way.
- Tests in `tests/functional` and `tests/integration` call the real API; never run them without being asked.
