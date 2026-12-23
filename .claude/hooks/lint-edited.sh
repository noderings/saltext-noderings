#!/usr/bin/env bash
# Claude Code PostToolUse hook: lint only the file that was just edited.
# Findings go to stderr with exit 2, which shows them to the agent so it can
# fix them straight away. Anything else exits 0 and stays silent.
# The full gate is `make check` (see AGENTS.md); this is the fast inner loop.
set -u

input=$(cat)
if command -v jq >/dev/null 2>&1; then
  file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
else
  file=$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("file_path",""))' 2>/dev/null)
fi
[ -n "${file:-}" ] && [ -f "$file" ] || exit 0

root="${CLAUDE_PROJECT_DIR:-$(git -C "$(dirname "$file")" rev-parse --show-toplevel 2>/dev/null)}"
[ -n "$root" ] || exit 0
case "$file" in "$root"/*) ;; *) exit 0 ;; esac
rel=${file#"$root"/}
cd "$root" || exit 0

# report <label> <command...>: run a check, pass findings to the agent.
# A missing tool or a timeout is never a failure: the hook must not block work.
fail=0
report() {
  local label=$1; shift
  command -v "$1" >/dev/null 2>&1 || return 0
  local out rc
  out=$(timeout 45 "$@" 2>&1); rc=$?
  [ "$rc" -eq 0 ] && return 0
  [ "$rc" -eq 124 ] && return 0
  printf '%s found problems in %s:\n%s\n\n' "$label" "$rel" "$out" | head -c 6000 >&2
  fail=1
}

# ---- CUSTOMIZE PER REPO: skip generated files, then one case per file type ----
# tool <name> <pin>: the dev venv's copy, else the pinned one through uvx.
# The pins match .pre-commit-config.yaml and pyproject.toml.
tool() {
  if [ -x ".venv/bin/$1" ]; then cmd=".venv/bin/$1"
  elif command -v uvx >/dev/null 2>&1; then cmd="uvx $1==$2"
  else cmd=""; fi
}
case "$rel" in
  src/saltext/noderings/version.py) exit 0 ;;  # written by setuptools_scm
  *.py)
    tool black 26.10.1
    # shellcheck disable=SC2086  # cmd is a command plus its arguments
    [ -n "$cmd" ] && report black $cmd --check --diff --quiet "$rel"
    case "$rel" in
      src/saltext/noderings/__init__.py) ;;  # isort skips it (see .pre-commit-config.yaml)
      *)
        tool isort 9.0.2
        # shellcheck disable=SC2086
        [ -n "$cmd" ] && report isort $cmd --py 311 --check-only --diff "$rel"
        ;;
    esac
    # pylint needs Salt importable, so it only runs from the dev venv (pip install -e ".[lint,tests]").
    if [ -x .venv/bin/pylint ]; then
      case "$rel" in
        tests/*) report pylint .venv/bin/pylint --rcfile=.pylintrc --score=n "--disable=I,redefined-outer-name,no-member,missing-module-docstring,missing-function-docstring,missing-class-docstring,attribute-defined-outside-init,inconsistent-return-statements,too-few-public-methods,too-many-public-methods" "$rel" ;;
        src/*|setup.py|noxfile.py) report pylint .venv/bin/pylint --rcfile=.pylintrc --score=n --disable=I "$rel" ;;
      esac
    fi
    ;;
esac
# ---- END CUSTOMIZE ----

if [ "$fail" -ne 0 ]; then
  echo "Fix the cause; do not silence the check. Run 'make check' before finishing." >&2
  exit 2
fi
exit 0
