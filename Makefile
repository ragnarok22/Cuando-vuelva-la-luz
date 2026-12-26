# Cuando vuelva la luz · local development tasks (Godot 4.8).
GODOT ?= godot
T ?= timeout 900
GDTOOLKIT ?= uvx --from gdtoolkit==4.8.0
GD_DIRS := scripts tests tools

.PHONY: help run format lint typecheck
.PHONY: test import simulation street-life integration frame-rate layers export

test: import simulation street-life integration frame-rate ## Import assets and run all four tests (default)

help: ## Show this help
	@echo 'Usage: make <target>'
	@awk -F ':.*## ' '/^[a-z-]+:.*## / {printf "  %-12s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

run: import ## Launch the game
	$(GODOT) --path .

format: ## Format GDScript files with gdformat
	$(GDTOOLKIT) gdformat $(GD_DIRS)

lint: ## Lint GDScript files with gdlint
	$(GDTOOLKIT) gdlint $(GD_DIRS)

# Godot 4.8 can return 0 even when --check-only reports a type error.
typecheck: SHELL := /bin/bash
typecheck: import ## Check syntax and types with Godot
	@set -o pipefail; \
	find $(GD_DIRS) -type f -name '*.gd' | while IFS= read -r script; do \
		$(T) $(GODOT) --headless --no-header --path . --check-only --script "res://$$script" 2>&1 || exit 1; \
	done | awk '{print} /ERROR:/ {failed = 1} END {exit failed}'

import: ## Import project assets
	$(T) $(GODOT) --headless --path . --import

simulation: ## Test the driving simulation and story events
	$(T) $(GODOT) --headless --path . --script res://tests/simulation.gd

street-life: ## Test the people along the Malecón and the watchers anomaly
	$(T) $(GODOT) --headless --path . --script res://tests/street_life.gd

integration: ## Test the game scene and controls
	$(T) $(GODOT) --headless --path . --script res://tests/integration.gd

frame-rate: ## Compare driving at 30, 60 and 120 FPS
	@for fps in 30 60 120; do \
		$(T) $(GODOT) --headless --path . --fixed-fps $$fps --script res://tests/frame_rate.gd; \
	done | awk '/^FRAME_RATE / {sub(/fps=[0-9]+ /, ""); if (++runs == 1) first = $$0; if ($$0 != first) failed = 1} \
		END {if (runs != 3 || failed) {print "FAIL: missing or inconsistent frame rate results"; exit 1} \
		print "Driving matches at 30, 60 and 120 FPS"}'

layers: ## Rebuild art/layers/ from art/cockpit.png
	$(T) $(GODOT) --headless --path . --script res://tools/extract_layers.gd
	$(T) $(GODOT) --headless --path . --import

# Requires the Godot 4.8 macOS export templates.
export: ## Export the macOS application
	mkdir -p "build/0.2.0"
	$(T) $(GODOT) --headless --path . --export-release macOS "build/0.2.0/Cuando vuelva la luz.app"
