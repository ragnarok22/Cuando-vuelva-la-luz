# Cuando vuelva la luz · tareas locales (Godot 4.8).
GODOT ?= godot
T ?= timeout 900

.PHONY: pruebas importar ruta cabina ritmo capas exportar

pruebas: importar ruta cabina ritmo

importar:
	$(T) $(GODOT) --headless --path . --import

ruta:
	$(T) $(GODOT) --headless --path . --script res://pruebas/ruta.gd

cabina:
	$(T) $(GODOT) --headless --path . --script res://pruebas/cabina.gd

# La misma conducción con el bucle real del motor a 30, 60 y 120 FPS.
ritmo:
	@for f in 30 60 120; do $(T) $(GODOT) --headless --path . --fixed-fps $$f --script res://pruebas/ritmo.gd 2>/dev/null | grep RITMO | sed 's/fps=[0-9]* //' ; done | uniq | awk 'END { if (NR != 1) { print "FALLO: la posición cambia con los FPS"; exit 1 } else print "Ritmo: igual a 30, 60 y 120 FPS" }'

# Vuelve a separar arte/cabina.png en capas (arte/capas/).
capas:
	$(T) $(GODOT) --headless --path . --script res://herramientas/capas.gd
	$(T) $(GODOT) --headless --path . --import

# Necesita las plantillas de exportación macOS de Godot 4.8 instaladas.
exportar:
	mkdir -p "build/0.2.0"
	$(T) $(GODOT) --headless --path . --export-release macOS "build/0.2.0/Cuando vuelva la luz.app"
