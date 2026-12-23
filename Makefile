# The recipes use `source`, which /bin/sh does not have on Debian and Ubuntu.
SHELL := bash

# Pinned pre-commit: the dev venv first, then uvx. CI installs the same version.
PRE_COMMIT_VERSION := 4.7.0
PRE_COMMIT := $(if $(wildcard .venv/bin/pre-commit),.venv/bin/pre-commit,uvx pre-commit@$(PRE_COMMIT_VERSION))
# Hooks that rewrite files; `make fmt` runs only these.
FMT_HOOKS := trailing-whitespace mixed-line-ending end-of-file-fixer remove-import-headers \
	rewrite-docstrings rewrite-tests pyupgrade isort black blacken-docs

GREEN  := $(shell tput -Txterm setaf 2)
YELLOW := $(shell tput -Txterm setaf 3)
BOLD   := $(shell tput -Txterm bold)
ULINE  := $(shell tput -Txterm smul)
RESET  := $(shell tput -Txterm sgr0)

.DEFAULT_GOAL:=help


.PHONY: help
help:
	@echo ''
	@echo '${ULINE}Usage:${RESET}'
	@echo '    ${YELLOW}make${RESET} ${GREEN}<TARGET>${RESET}'
	@echo ''
	@echo ''
	@echo '${ULINE}Targets:${RESET}'
	@awk 'BEGIN {FS = ":.*?## "} { \
		if (/^[a-zA-Z_-]+:.*?##.*$$/) {printf "     ${BOLD}${GREEN}%-20s${RESET}%s\n", $$1, $$2} \
		else if (/^## .*$$/) {printf "\n  ${CYAN}[%s]${RESET}\n", substr($$1,4)} \
		}' $(MAKEFILE_LIST)

## Lifecycle

.PHONY: dev
dev: ## Create dev venv, (re-)install project in it
	@python tools/initialize.py

.PHONY: clean
clean: ## Remove: project/nox venvs, built docs
	@rm -rf .nox .venv docs/_build

## Docs

.PHONY: docs
changelog: dev ## Render changelog. Requires VERSION parameter.
	@if [ -z "$(VERSION)" ]; then \
		echo "Missing VERSION parameter. Example: make changelog VERSION=1.0.0" >&2; exit 1; \
	fi; \
    source .venv/bin/activate; \
	towncrier build --yes --version='$(VERSION)'

.PHONY: docs
docs: dev ## Build docs
	@source .venv/bin/activate; \
	  nox -e docs --extra-pythons=3.14 --python=3.14

.PHONY: docs-dev
docs-dev: dev ## Build docs, serve them and refresh on changes
	@source .venv/bin/activate; \
	  nox -e docs-dev --extra-pythons=3.14 --python=3.14

## Tests

.PHONY: tests
tests: dev ## Run tests
	@source .venv/bin/activate; \
	  nox -e tests-3.11

.PHONY: unit
unit: dev ## Run the unit tests only (no token, no network after the first run)
	@source .venv/bin/activate; \
	  nox -e tests-3.11 -- tests/unit

## Checks

.PHONY: check
check: lint unit ## Everything CI gates on locally: all pre-commit hooks, then the unit tests

.PHONY: lint
lint: ## All pre-commit hooks: format checks, bandit, pylint, actionlint (same command as CI)
	$(PRE_COMMIT) run --all-files --show-diff-on-failure

.PHONY: fmt
fmt: ## Apply the formatting hooks (isort, black, pyupgrade, whitespace)
	@for hook in $(FMT_HOOKS); do $(PRE_COMMIT) run --all-files $$hook || true; done

.PHONY: hooks
hooks: ## Run the lint before every git push
	git config core.hooksPath .githooks
