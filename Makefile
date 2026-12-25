# Cuando vuelva la luz · tareas locales (Godot 4.8).
GODOT ?= godot
T ?= timeout 900
GDTOOLKIT ?= uvx --from gdtoolkit==4.8.0
GD_DIRS := scripts pruebas herramientas

.PHONY: help run format lint typecheck
.PHONY: pruebas importar ruta cabina ritmo capas exportar

pruebas: importar ruta cabina ritmo ## Importa y ejecuta las tres pruebas (por defecto)

help: ## Muestra esta ayuda
	@echo 'Uso: make <tarea>'
	@awk -F ':.*## ' '/^[a-z]+:.*## / {printf "  %-12s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

run: importar ## Ejecuta el juego
	$(GODOT) --path .

format: ## Formatea los archivos GDScript con gdformat
	$(GDTOOLKIT) gdformat $(GD_DIRS)

lint: ## Revisa los archivos GDScript con gdlint
	$(GDTOOLKIT) gdlint $(GD_DIRS)

# Godot 4.8 puede devolver 0 aunque --check-only informe de un error de tipos.
typecheck: SHELL := /bin/bash
typecheck: importar ## Comprueba la sintaxis y los tipos con Godot
	@set -o pipefail; \
	find $(GD_DIRS) -type f -name '*.gd' | while IFS= read -r script; do \
		$(T) $(GODOT) --headless --no-header --path . --check-only --script "res://$$script" 2>&1 || exit 1; \
	done | awk '{print} /ERROR:/ {fallo = 1} END {exit fallo}'

importar: ## Importa los recursos del proyecto
	$(T) $(GODOT) --headless --path . --import

ruta: ## Prueba la simulación
	$(T) $(GODOT) --headless --path . --script res://pruebas/ruta.gd

cabina: ## Prueba la integración con la escena
	$(T) $(GODOT) --headless --path . --script res://pruebas/cabina.gd

ritmo: ## Compara la conducción a 30, 60 y 120 FPS
	@for f in 30 60 120; do $(T) $(GODOT) --headless --path . --fixed-fps $$f --script res://pruebas/ritmo.gd 2>/dev/null | grep RITMO | sed 's/fps=[0-9]* //' ; done | uniq | awk 'END { if (NR != 1) { print "FALLO: la posición cambia con los FPS"; exit 1 } else print "Ritmo: igual a 30, 60 y 120 FPS" }'

capas: ## Regenera arte/capas/ a partir de arte/cabina.png
	$(T) $(GODOT) --headless --path . --script res://herramientas/capas.gd
	$(T) $(GODOT) --headless --path . --import

# Necesita las plantillas de exportación macOS de Godot 4.8 instaladas.
exportar: ## Exporta la aplicación para macOS
	mkdir -p "build/0.2.0"
	$(T) $(GODOT) --headless --path . --export-release macOS "build/0.2.0/Cuando vuelva la luz.app"
