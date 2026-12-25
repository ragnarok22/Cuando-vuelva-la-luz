# Cuando vuelva la luz

Juego de conducción y terror psicológico en primera persona: un Chevrolet de 1955 en el Malecón a las 2:37 a. m., con un niño en el retrovisor. [LEEME.txt](LEEME.txt) contiene la historia y los controles para quien juega.

## Abrir

Importa `project.godot` en Godot 4.8 y ejecuta la escena principal con F5. La escena genera la geometría, la interfaz y las capas de sonido al arrancar, por lo que el lienzo del editor estará vacío antes de ejecutar el juego. No requiere complementos ni red.

En el menú, Enter inicia el viaje completo y T la prueba corta. Las dos usan la misma conducción: nada avanza si no pisas W.

## Diseño

La simulación está separada de la representación. Todo lo que decide el juego vive en clases `RefCounted` sin nodos, sin `Input` y sin reloj global, y avanza a paso fijo de 1/60 s en `_physics_process`. La imagen se interpola entre los dos últimos pasos, de modo que el carro hace lo mismo a 30, 60 o 120 FPS.

- `scripts/trazado.gd` es la única fuente de la forma de la calle (eje, muro a −6,55 m, bordillo a +7,45 m, carriles). Código, cámara y shaders leen las mismas constantes.
- `scripts/vehiculo.gd` es un modelo de bicicleta cinemático arcade en unidades SI. Usa coordenadas del mundo, así que la curva no se aplica dos veces. Tiene pedales progresivos, tres marchas con corte al cambiar, resistencias, freno limitado por la adherencia en mojado, holgura y retardo en la dirección, sensibilidad que baja con la velocidad y pérdida de agarre en los charcos. No hay marcha atrás. Sus parámetros están en `datos/conduccion.tres` (`scripts/ajustes_conduccion.gd`).
- `scripts/choques.gd` resuelve los contactos con el muro, el bordillo, los carros y la isleta mediante rectángulos orientados y subpasos de 0,3 m como máximo. Un roce cuesta velocidad. Un golpe fuerte de frente devuelve el carro a un punto seguro. Cada contacto cuenta una sola vez.
- `scripts/trafico.gd` maneja el carro rojo y los Lada: velocidad propia, distancia, pilotos de freno, cambios de carril y señales de luces.
- `scripts/viaje.gd` dirige el viaje: estados, cinco vueltas, baches, charcos, olas, cristal, puntos de control y sonidos que la escena debe reproducir. Es determinista con semilla.
- `scripts/momentos.gd` contiene los quince momentos de la historia (tres por vuelta). Nadie dice qué tecla pulsar: lo que haces o dejas de hacer queda en el historial y el niño lo comenta. Solo chocar o pasarse de la casa devuelve al punto de control.
- `scripts/anomalias.gd` decide si una vuelta trae algo raro y qué es:
  - **De fuera:** cielo rojo, farolas que se apagan alrededor del carro, el carro de papá estacionado y vacío, la lluvia que para, la aguja clavada.
  - **Del espejo:** el niño mirándote fijo, o el asiento vacío. Solo cambian mientras no miras.

  Lo raro se avisa con un cambio de luces; si el asiento queda vacío, hay que parar. Si no viste algo, o hiciste luces sin motivo, la misma vuelta empieza otra vez. La primera vuelta siempre va limpia. Tras dos fallos seguidos, la siguiente sale limpia para no atascarse.
- `scripts/costa.gd` construye la calle, las fachadas, los carros 3D (el rojo usa la textura trasera original), la parada de guagua, la bicicleta y la isleta. Coloca la cámara en el ojo del conductor sobre el carro. Los faros siguen al carro, no a la cabeza.
- `scripts/cabina.gd` compone la cabina en capas a partir de `arte/cabina.png`: tablero fijo, aro y cubo que giran sobre su eje en el plano del volante, y brazos que se doblan desde el borde del cuadro. También el retrovisor, las escobillas y la aguja calibrada con los rótulos pintados. `herramientas/capas.gd` regenera las capas en `arte/capas/` (`make capas`). El original no se modifica.
- `scripts/nino.gd` da vida al niño del retrovisor a paso fijo y con semilla:
  - inercia del cuerpo y de la cabeza en curvas, frenadas y baches;
  - respiración, parpadeos y cambios de postura en el asiento;
  - los ojos buscan la radio, la ola, el cine iluminado o la casa antes de que gire la cabeza. Si mantienes R, se acerca y te devuelve la mirada;
  - sobresaltos y miedo en el apagón. Al hablar, las vocales y las pausas de sus subtítulos guían el movimiento de la boca.

  La cabina proyecta la ilustración sobre una malla con relieve para que la nariz, las mejillas y las orejas giren a distinta profundidad. `shaders/rostro.gdshaderinc` anima los ojos, párpados, cejas, labios y mentón en las coordenadas del recorte original.
- `shaders/cristal.gdshader` acumula el agua de la lluvia y las salpicaduras. Cada escobilla seca solo el arco que barre, y la humedad vuelve poco a poco.
- `scripts/sonido.gd` reutiliza los Ogg del proyecto. El motor sigue las rpm y la carga, con cortes al cambiar de marcha y retención. Rodadura mojada, chapoteo, bache, roce y golpe suenan distintos. El mar suena a la izquierda y los portales a la derecha. Un limitador evita saturar, y el fondo baja mientras habla la radio. La carpeta [voz](voz/LEEME.txt) contiene las seis intervenciones del padre. El juego se puede terminar aunque falten.
- `scripts/juego.gd` conecta la simulación, los controles (InputMap registrado en código), los resortes de la carrocería, el sonido y los gráficos. La interfaz se dibuja en `scripts/tablero.gd`.

## Tareas de desarrollo

Desde la raíz del proyecto, con Godot 4.8 en el PATH (o `GODOT=/ruta/al/Godot`):

```sh
make help           # lista todas las tareas
make run            # importa los recursos y abre el juego
make format         # aplica el formato a los archivos .gd
make lint           # revisa el código con gdlint
make typecheck      # comprueba la sintaxis y los tipos con Godot
make pruebas        # importa y ejecuta las tres pruebas
make ruta           # solo la simulación
make cabina         # solo la integración con la escena
make ritmo          # la misma conducción a 30, 60 y 120 FPS con el bucle real
```

`format`, `lint` y `typecheck` revisan `scripts/`, `pruebas/` y `herramientas/`. Para `format` y `lint` necesitas [uv](https://docs.astral.sh/uv/): `uvx` descarga `gdtoolkit` la primera vez. Si ya tienes `gdformat` y `gdlint` en el PATH, puedes usar `make GDTOOLKIT= format` o `make GDTOOLKIT= lint`.

- `pruebas/ruta.gd` (91 comprobaciones) cubre la dinámica (0–40 km/h, velocidad máxima, frenada en mojado, rodar sin gas), el reposo durante 10 s, girar parado y las correcciones cortas. También que solo con W no se termina, que no hay saltos laterales y que mirar no cambia la trayectoria. Prueba el bache con la misma semilla al frenar, acelerar o esquivar; roces, choques y reapariciones sin quedar atrapado; las dos rutas completas con un piloto que solo usa lo que ve un jugador y pulsa teclas digitales, y los gestos del niño.
- `pruebas/cabina.gd` (57 comprobaciones) usa la escena real: mapa de controles, el niño que respira y parpadea, voces, pausa, silencio, volante dibujado, aguja, cabeza y faros, 30/60/120 FPS, una partida corta completa con teclas, el final con voz, repetir, menú, viaje completo y pausa al perder el foco.
- `pruebas/ritmo.gd` corre con `--fixed-fps 30`, `60` y `120`; `make ritmo` compara las tres posiciones.

## Exportar a macOS

Instala en Godot las plantillas de exportación macOS de la versión 4.8 y luego ejecuta `make exportar`. Con el preajuste incluido se obtiene `build/0.2.0/Cuando vuelva la luz.app`, una aplicación universal con firma local de prueba y sin notarizar.

Los avisos de Godot y sus componentes están en `Godot.txt`. Los de las tipografías, en `arte/letras/`.
