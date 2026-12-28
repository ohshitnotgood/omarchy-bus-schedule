QMLLINT ?= $(or $(shell command -v qmllint),/usr/lib/qt6/bin/qmllint)
OMARCHY_SHELL ?= /usr/share/omarchy/shell

.PHONY: lint lint-js lint-qml install reload logs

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

install:
	@set -eu; \
	id=$$(jq -er '.id | select(test("^[a-zA-Z0-9_-]+([.][a-zA-Z0-9_-]+)*$$"))' manifest.json); \
	plugins="$$HOME/.config/omarchy/plugins"; \
	dest="$$plugins/$$id"; \
	mkdir -p "$$plugins"; \
	if [ -L "$$dest" ] && [ ! -e "$$dest" ]; then \
		ln -sfnT "$$PWD" "$$dest"; \
	elif [ ! "$$dest" -ef "$$PWD" ]; then \
		ln -sT "$$PWD" "$$dest"; \
	fi; \
	omarchy-shell shell reloadPlugins; \
	omarchy bar put "$$id" --section right

reload:
	omarchy restart shell

logs:
	@set -eu; \
	name=$$(echo 'import { api } from "./core/Api.mjs"; console.log(api.cacheName)' | deno run -); \
	dir="$${XDG_STATE_HOME:-$$HOME/.local/state}/omarchy/$$name/logs"; \
	mkdir -p -- "$$dir"; \
	xdg-open "$$dir"
