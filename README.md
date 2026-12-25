# Cuando vuelva la luz

Prototipo jugable de conducción y misterio. [LEEME.txt](LEEME.txt) contiene las reglas y los controles.

## Abrir

Importa `project.godot` en Godot 4.8 y ejecuta la escena principal con F5. La escena genera la geometría, la interfaz y las capas de sonido al arrancar, por lo que el lienzo del editor estará vacío antes de ejecutar el juego. No requiere complementos ni red.

## Diseño

- `scripts/viaje.gd` define las cinco vueltas, las señales, los diálogos y las condiciones de victoria. Los tiempos de respuesta dependen de la distancia.
- `scripts/costa.gd` construye mallas de la calzada, el muro, las aceras, los postes y los edificios. La cámara se desplaza por la carretera. El coche de delante es un plano con textura. La ciudad reutiliza fachadas y algunos elementos al recorrer el tramo.
- `scripts/cabina.gd` compone las piezas de la imagen original con el retrovisor alternativo, las escobillas y la aguja. Se limita la rotación de la cámara a la zona que cubre la cabina.
- `shaders/` contiene los materiales de iluminación, reflejos aproximados sobre el asfalto, ambiente marítimo, parabrisas y salpicaduras. Se usa el renderizador Compatibility y una resolución interna de 1600 × 900.
- `scripts/sonido.gd` mezcla efectos Ogg en tiempo real. La carpeta [voz](voz/LEEME.txt) contiene las seis intervenciones del padre. El fondo baja de volumen mientras habla.
- `scripts/juego.gd` conecta el viaje, los controles, el audio y los gráficos. La interfaz se dibuja en `scripts/tablero.gd`.

## Comprobar

Ejecuta desde la raíz del proyecto con Godot 4.8 en el PATH.

```sh
godot --headless --import
godot --headless --script res://pruebas/ruta.gd
godot --headless --script res://pruebas/cabina.gd
```

La primera prueba verifica el recorrido a diferentes frecuencias, las bifurcaciones, la velocidad y los fallos. La segunda comprueba la integración de la escena, entradas, pausa y final.

## Exportar a macOS

Instala en Godot las plantillas de exportación de la misma versión. Con el preajuste macOS incluido puedes exportar desde el editor o con este comando.

```sh
godot --headless --export-release macOS "../Cuando vuelva la luz.zip"
```

El preajuste produce una aplicación universal con firma local de prueba. Los avisos de Godot y componentes se encuentran en `Godot.txt`. Los de las tipografías están en `arte/letras/`.
