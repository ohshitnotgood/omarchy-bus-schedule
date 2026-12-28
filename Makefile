QMLLINT ?= $(or $(shell command -v qmllint),/usr/lib/qt6/bin/qmllint)
OMARCHY_SHELL ?= /usr/share/omarchy/shell

.PHONY: lint lint-js lint-qml reload

lint: lint-js lint-qml

lint-js:
	deno lint core tests

# Quickshell exposes the shell directory as qs. Its dynamic properties
# and delegate scope cannot be fully resolved by qmllint.
lint-qml:
	@set -e; imports=$$(mktemp -d); \
	trap 'unlink "$$imports/qs"; rmdir "$$imports"' EXIT; \
	ln -s "$(OMARCHY_SHELL)" "$$imports/qs"; \
	$(QMLLINT) -I "$$imports" -W 0 --missing-property disable --unqualified disable \
		$$(find core ui -type f \( -name '*.qml' -o -name '*.mjs' \))

reload:
	omarchy restart shell
