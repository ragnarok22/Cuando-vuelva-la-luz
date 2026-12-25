extends SceneTree
## Integración con la escena real: teclas, pausa, silencio, cabeza, faros,
## ritmo de imagen, final, repetición y voces.
## godot --headless --path . --script res://pruebas/cabina.gd

const Piloto := preload("res://pruebas/piloto.gd")
const PASO := 1.0 / 60.0

var escena
var puntos := 0
var fallos := 0
var _resto := 0.0


func verificar(ok: bool, texto: String) -> void:
	puntos += 1
	if not ok:
		printerr("FALLO ", texto)
		fallos += 1


func tecla(codigo: Key) -> void:
	for pulsada in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = codigo
		ev.physical_keycode = codigo
		ev.pressed = pulsada
		escena._input(ev)


func mantener(accion: String, valor: bool) -> void:
	if valor:
		Input.action_press(accion)
	else:
		Input.action_release(accion)


func soltar_todo() -> void:
	for a in ["acelerar", "frenar", "izquierda", "derecha", "espejo"]:
		Input.action_release(a)


## Un cuadro de imagen de duración dt: los pasos fijos que tocan y luego el dibujo.
func cuadro(dt: float) -> void:
	_resto += dt
	while _resto >= PASO - 1e-9:
		escena._physics_process(PASO)
		_resto -= PASO
	escena._process(dt)


func segundos(s: float, fps := 60.0) -> void:
	for i in int(round(s * fps)):
		cuadro(1.0 / fps)


func _initialize() -> void:
	verificar_juego.call_deferred()


func nueva_escena() -> void:
	if escena:
		escena.free()
	escena = load("res://malecon.tscn").instantiate()
	root.add_child(escena)
	current_scene = escena
	escena.set_process(false)
	escena.set_physics_process(false)
	_resto = 0.0


func verificar_juego() -> void:
	nueva_escena()
	var r = escena.juego
	verificar(r.estado == 0, "portada")
	verificar(escena.TOMAS.size() == r.RADIO.size(), "una grabación por subtítulo")
	for toma in escena.TOMAS:
		var voz = load("res://voz/" + toma + ".ogg")
		verificar(
			(
				voz is AudioStreamOggVorbis
				and not voz.loop
				and voz.get_length() > 0.
				and voz.get_length() < 5.
			),
			"voz " + toma
		)
	# Controles registrados en el mapa de entrada.
	for accion in escena.ACCIONES:
		verificar(
			(
				InputMap.has_action(accion)
				and InputMap.action_get_events(accion).size() == escena.ACCIONES[accion].size()
			),
			"acción " + accion
		)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	verificar(InputMap.event_is_action(ev, "acelerar"), "W acelera (tecla física)")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_RIGHT
	verificar(InputMap.event_is_action(clic, "espejo"), "botón derecho mira el espejo")

	tecla(KEY_T)
	r = escena.juego
	verificar(r.corta and r.estado == 1, "T: prueba corta con la conducción nueva")
	# El niño del retrovisor está vivo aunque el carro esté parado.
	var nino: Polygon2D = escena.cabina.nino
	verificar(
		nino != null and nino.get_parent() == escena.cabina.espejo,
		"el niño es una capa del retrovisor"
	)
	var antes: PackedVector2Array = nino.polygon.duplicate()
	var parpado := 0.0
	for i in 60 * 7:
		cuadro(1.0 / 60.0)
		parpado = maxf(parpado, escena.cabina.nino_mat.get_shader_parameter("parpado"))
	verificar(nino.polygon != antes, "respira y se mueve con el carro parado")
	verificar(parpado > 0.9, "parpadea en pantalla")
	tecla(KEY_M)
	verificar(escena.mudo and escena.ui.mudo, "sonido desactivado")
	tecla(KEY_M)
	verificar(not escena.mudo, "sonido activado")
	# Diez segundos sin tocar nada: el carro sigue parado.
	var s0: float = r.coche.s
	segundos(10.0)
	verificar(r.coche.s == s0 and r.coche.v == 0.0, "10 s sin teclas: no se mueve")
	# W acelera; al soltar, decelera.
	mantener("acelerar", true)
	segundos(3.0)
	var v1: float = r.coche.v
	verificar(v1 > 3.0, "W mueve el carro (%.1f m/s)" % v1)
	verificar(
		escena.cabina.cabina.get_shader_parameter("aguja") > deg_to_rad(-45.0), "la aguja responde"
	)
	mantener("acelerar", false)
	segundos(1.0)
	verificar(r.coche.v < v1 and r.coche.v > 0.5, "al soltar W rueda y decelera")
	# El volante gira y se queda girado mientras se mantiene la dirección.
	mantener("derecha", true)
	segundos(0.6)
	verificar(escena.cabina.giro > deg_to_rad(10.0), "el volante dibujado gira a la derecha")
	mantener("derecha", false)
	segundos(1.2)
	verificar(absf(escena.cabina.giro) < deg_to_rad(3.0), "y vuelve al centro")
	mantener("frenar", true)
	segundos(2.5)
	verificar(r.coche.v == 0.0, "S detiene el carro")
	segundos(1.0)
	verificar(r.coche.v == 0.0, "S lo mantiene parado, sin marcha atrás")
	mantener("frenar", false)
	tecla(KEY_L)
	segundos(0.1)
	verificar(r.limpiador < 0.2, "L limpia el cristal")
	tecla(KEY_V)
	verificar(escena.oculto, "V oculta los indicadores")
	tecla(KEY_V)
	tecla(KEY_N)
	verificar(escena.reducido and escena.ui.reducido, "N: movimiento reducido")
	tecla(KEY_N)
	# Mover la cabeza no cambia la trayectoria ni los faros.
	var mov := InputEventMouseMotion.new()
	mov.relative = Vector2(420, -160)
	escena._input(mov)
	mantener("acelerar", true)
	segundos(1.0)
	verificar(escena.vista.length() > 0.05, "el ratón mueve la cabeza")
	var faro: Vector2 = escena.calle.asfalto.get_shader_parameter("faro_dir")
	verificar(
		faro.distance_to(r.coche.adelante()) < 0.02, "los faros siguen al carro, no a la cabeza"
	)
	mantener("acelerar", false)
	# Pausa: la simulación se congela.
	tecla(KEY_ESCAPE)
	var reloj: float = r.reloj
	var pos: Vector2 = r.coche.posicion()
	segundos(1.0)
	verificar(
		escena.pausa and r.reloj == reloj and r.coche.posicion() == pos, "Esc congela el viaje"
	)
	tecla(KEY_ESCAPE)
	verificar(not escena.pausa, "Esc reanuda")

	probar_ritmo()
	probar_partida()
	print("Integración: ", puntos, " comprobaciones, ", fallos, " fallos")
	escena.free()
	escena = null
	quit(1 if fallos else 0)


## La misma secuencia de teclas a 30, 60 y 120 cuadros por segundo.
func probar_ritmo() -> void:
	var finales := []
	for fps in [30.0, 60.0, 120.0]:
		nueva_escena()
		tecla(KEY_T)
		soltar_todo()
		var guion := [
			[0.0, "acelerar", true],
			[4.0, "izquierda", true],
			[4.5, "izquierda", false],
			[6.0, "derecha", true],
			[6.4, "derecha", false],
			[8.0, "acelerar", false],
			[8.0, "frenar", true]
		]
		var t := 0.0
		var dt: float = 1.0 / fps
		var k := 0
		while t < 10.0 - 1e-6:
			while k < guion.size() and guion[k][0] <= t + 1e-6:
				mantener(guion[k][1], guion[k][2])
				k += 1
			cuadro(dt)
			t += dt
		soltar_todo()
		var c = escena.juego.coche
		finales.append([c.posicion(), c.rumbo, c.v])
	var igual: bool = (
		finales[0][0].distance_to(finales[1][0]) < 0.25
		and finales[2][0].distance_to(finales[1][0]) < 0.25
	)
	verificar(igual, "la conducción es la misma a 30/60/120 FPS (%s)" % str(finales))


## Partida corta completa con teclas, conduciendo como el piloto de pruebas.
func probar_partida() -> void:
	nueva_escena()
	tecla(KEY_T)
	var r = escena.juego
	var p := Piloto.new("prudente")
	var pasos := 0
	while r.estado != 4 and pasos < 60 * 300:
		var m: Dictionary = p.mandos(r, PASO)
		mantener("acelerar", m.acelerar > 0.5)
		mantener("frenar", m.frenar > 0.5)
		mantener("izquierda", m.girar < -0.5)
		mantener("derecha", m.girar > 0.5)
		mantener("espejo", m.espejo)
		if m.luces:
			tecla(KEY_SPACE)
		if m.claxon:
			tecla(KEY_H)
		if m.limpiar:
			tecla(KEY_L)
		escena._physics_process(PASO)
		pasos += 1
		if pasos % 2 == 0:
			escena._process(PASO * 2.0)
	soltar_todo()
	verificar(r.estado == 4, "partida corta terminada con teclas (%s)" % r.crono())
	verificar(r.momentos.historial.size() == 15, "15 momentos vividos")
	verificar(r.errores == 0, "sin repeticiones al conducir con cuidado")
	segundos(1.5)
	verificar(
		(
			escena.locutor.stream != null
			and escena.locutor.stream.resource_path == "res://voz/fin.ogg"
			and r.narracion == r.RADIO[5]
		),
		"voz y subtítulo al llegar a casa"
	)
	escena.locutor.stop()
	escena.sonido.detener()
	tecla(KEY_ENTER)
	r = escena.juego
	verificar(
		r.estado == 1 and r.vuelta == 0 and r.errores == 0 and r.corta, "Enter repite el viaje"
	)
	# Solo W: choca, repite desde un punto seguro y nunca queda bloqueado.
	mantener("acelerar", true)
	var recuperado := false
	for i in 60 * 40:
		cuadro(1.0 / 60.0)
		if r.errores > 0 and r.estado == 1:
			recuperado = true
			break
	mantener("acelerar", false)
	verificar(recuperado, "tras chocar vuelve a la ruta")
	tecla(KEY_ESCAPE)
	tecla(KEY_Q)
	verificar(escena.juego.estado == 0, "Q vuelve al menú")
	tecla(KEY_ENTER)
	verificar(not escena.juego.corta and escena.juego.longitud() == 1080.0, "Enter: viaje completo")
	escena._sin_foco()
	verificar(escena.pausa, "pausa automática al perder el foco")
	escena.locutor.stop()
	escena.sonido.detener()
