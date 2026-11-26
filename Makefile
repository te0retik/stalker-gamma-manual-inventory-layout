# Manual Inventory Layout — developer tasks
#
#   make            same as `make check`
#   make check      lint + all tests (what CI runs)
#   make help       list of targets
#
# Needs: luajit, luacheck (system-wide or via `make env`), make. Optional: love (sandbox), xvfb-run (headless
# sandbox self-test on Linux), zip (packaging; falls back to `git archive`).

LUAJIT   ?= luajit

# Project-local LÖVE for macOS (`make env-love`): .love/love.app. Used if present, else `love` on PATH.
LOVE_ENV     ?= .love
LOVE_VERSION ?= 11.5
LOVE_BIN     := $(LOVE_ENV)/love.app/Contents/MacOS/love
LOVE         ?= $(if $(wildcard $(LOVE_BIN)),$(LOVE_BIN),love)

# Project-local Lua environment (`make env`): LuaJIT + LuaRocks + luacheck in .lua/.
# If it exists, its luacheck is used; otherwise the one on PATH.
LUA_ENV   ?= .lua
HEREROCKS ?= uvx hererocks
LUACHECK  ?= $(if $(wildcard $(LUA_ENV)/bin/luacheck),$(LUA_ENV)/bin/luacheck,luacheck)

# Type definitions of the Anomaly engine API for lua-language-server (`make env-defs`),
# used by .luarc.json. Pinned to a commit of github.com/Aoldri/anomaly-definitions.
DEFS_ENV ?= .lua-defs/anomaly-definitions
DEFS_SHA ?= 0e61d433c1ec3752db0088dc420c4319cde91bd5

# Texture atlases of G.A.M.M.A. for the sandbox (`make env-icons`): item icons and the inventory
# window (sorting tab buttons), 33.5 MB each, not committed. Without them the sandbox draws its own
# icons. Pinned to a commit of github.com/Grokitach/Stalker_GAMMA.
RES_ENV   ?= .game-res
ICONS_SHA ?= ab0f743af42a3b3b0b0ee853b3676f5189f7f0d0
GAMMA_RAW ?= https://raw.githubusercontent.com/Grokitach/Stalker_GAMMA/$(ICONS_SHA)/G.A.M.M.A/modpack_addons
ICONS_URL ?= $(GAMMA_RAW)/G.A.M.M.A.%20Icons/gamedata/textures/ui/ui_icon_equipment.dds
MENU_URL  ?= $(GAMMA_RAW)/G.A.M.M.A.%20Accurate%20Defense%20Values/gamedata/textures/ui/ui_actor_menu.dds

# Scripts of Inventory Open Lag Reducer (the sorting code G.A.M.M.A. really runs) for the sandbox and
# the compatibility test (`make env-mods`), not committed. Pinned to a commit of its repository.
MODS_SHA ?= 36fbf5301dfb611d58afa0975abf60b9b3fe37ec
MODS_RAW ?= https://raw.githubusercontent.com/sea-ex/inventory-open-lag-reducer-for-gamma/$(MODS_SHA)/src/gamedata/scripts
MODS_FILES := seax_sortingplus_opt_sort_by_kind.script zzz_ray_sortingplus_mcm.script

VERSION  ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)
DIST     := dist
MOD_ZIP  := $(DIST)/manual-inventory-layout-$(VERSION).zip

SCRIPT      := gamedata/scripts/zzzz_manual_inv_layout_mcm.script
LUA_FILES   := $(SCRIPT) $(wildcard tests/*.lua tests/lib/*.lua tests/unit/*.lua tools/sandbox/*.lua)
LINT_PATHS  := $(SCRIPT) tests tools/sandbox

XVFB := $(if $(shell command -v xvfb-run 2>/dev/null),xvfb-run -a -s "-screen 0 1400x900x24",)

.DEFAULT_GOAL := check
.PHONY: check lint syntax luacheck test unit integration integration-fast integration-scan \
        sandbox selftest package texture env env-love env-defs env-icons env-mods clean help

check: lint test ## Lint and run all tests

lint: syntax luacheck ## Syntax check + luacheck

syntax: ## LuaJIT must compile every Lua / .script file
	@for f in $(LUA_FILES); do \
		$(LUAJIT) -bl "$$f" > /dev/null || { echo "syntax error: $$f"; exit 1; }; \
	done
	@echo "syntax OK ($(words $(LUA_FILES)) files)"

luacheck: ## Static analysis (config: .luacheckrc)
	$(LUACHECK) $(LINT_PATHS)

test: unit integration ## Unit tests + integration tests (both cursor modes)

unit: ## Unit tests (TEST_FILTER="text" to run a subset)
	$(LUAJIT) tests/run_unit.lua

integration: integration-fast integration-scan ## Integration test in both cursor modes

integration-fast: ## Integration test, fast cursor -> cell
	MIL_FAST=1 $(LUAJIT) tests/integration_test.lua

integration-scan: ## Integration test, probe scan
	MIL_FAST=0 $(LUAJIT) tests/integration_test.lua

sandbox: ## Open the LÖVE sandbox
	$(LOVE) tools/sandbox

selftest: ## Scripted sandbox run that saves screenshots (headless with xvfb-run)
	SANDBOX_SELFTEST=1 $(XVFB) $(LOVE) tools/sandbox

package: ## dist/manual-inventory-layout-<version>.zip with the gamedata folder (for MO2)
	@mkdir -p $(DIST)
	@rm -f $(MOD_ZIP)
	@if command -v zip >/dev/null 2>&1; then \
		zip -qr $(MOD_ZIP) gamedata; \
	else \
		git archive --format=zip -o $(MOD_ZIP) HEAD gamedata; \
	fi
	@echo "$(MOD_ZIP)"

texture: ## Regenerate the texture of the reset button (gamedata/textures/ui/ui_manual_inv_layout.dds)
	python3 tools/gen_reset_icon.py

env: ## Local Lua environment in .lua/ with luacheck (needs uv or hererocks, and a C compiler)
	$(HEREROCKS) $(LUA_ENV) -j @v2.1 -r @v3.12.2
	$(LUA_ENV)/bin/luarocks install luacheck

env-love: ## macOS: download LÖVE $(LOVE_VERSION) into .love/ for the sandbox
	@mkdir -p $(LOVE_ENV)
	curl -fsSL -o $(LOVE_ENV)/love.zip https://github.com/love2d/love/releases/download/$(LOVE_VERSION)/love-$(LOVE_VERSION)-macos.zip
	unzip -q -o $(LOVE_ENV)/love.zip -d $(LOVE_ENV)
	@rm -f $(LOVE_ENV)/love.zip
	$(LOVE_BIN) --version

env-defs: ## Download Anomaly API type definitions into .lua-defs/ (editor autocomplete, see .luarc.json)
	@rm -rf $(DEFS_ENV) && mkdir -p $(DEFS_ENV)
	curl -fsSL https://codeload.github.com/Aoldri/anomaly-definitions/tar.gz/$(DEFS_SHA) | tar -xz --strip-components 1 -C $(DEFS_ENV)
	@ls $(DEFS_ENV)/library

env-icons: ## Download the game's icon atlases into .game-res/ (the sandbox then shows real icons)
	@mkdir -p $(RES_ENV)
	curl -fsSL -o $(RES_ENV)/ui_icon_equipment.dds "$(ICONS_URL)"
	curl -fsSL -o $(RES_ENV)/ui_actor_menu.dds "$(MENU_URL)"
	@ls -l $(RES_ENV)

env-mods: ## Download the sorting scripts of Inventory Open Lag Reducer into .game-res/scripts/
	@mkdir -p $(RES_ENV)/scripts
	@for f in $(MODS_FILES); do \
		curl -fsSL -o $(RES_ENV)/scripts/$$f "$(MODS_RAW)/$$f" || exit 1; \
	done
	@ls -l $(RES_ENV)/scripts

clean: ## Remove build output
	rm -rf $(DIST)

help: ## This list
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/' | awk -F'\t' '{ printf "  %-18s %s\n", $$1, $$2 }'
