extends Node
## Conecta la simulación, los controles, el sonido y los gráficos.
## La simulación avanza en _physics_process a paso fijo; _process solo
## representa, interpolando entre los dos últimos pasos.

const Viaje := preload("res://scripts/viaje.gd")
const Costa := preload("res://scripts/costa.gd")
const Cabina := preload("res://scripts/cabina.gd")
const Tablero := preload("res://scripts/tablero.gd")
const Sonido := preload("res://scripts/sonido.gd")
const Trazado := preload("res://scripts/trazado.gd")
const Nino := preload("res://scripts/nino.gd")
const TOMAS := ["uno", "dos", "tres", "cuatro", "cinco", "fin"]
const ACCIONES := {
	"acelerar": [["fisica", KEY_W], ["fisica", KEY_UP]],
	"frenar": [["fisica", KEY_S], ["fisica", KEY_DOWN]],
	"izquierda": [["fisica", KEY_A], ["fisica", KEY_LEFT]],
	"derecha": [["fisica", KEY_D], ["fisica", KEY_RIGHT]],
	"luces": [["tecla", KEY_SPACE]],
	"limpiar": [["tecla", KEY_L]],
	"claxon": [["tecla", KEY_H]],
	"espejo": [["tecla", KEY_R], ["raton", MOUSE_BUTTON_RIGHT]],
	"pantalla": [["tecla", KEY_F], ["tecla", KEY_F11]],
	"indicadores": [["tecla", KEY_V]],
	"silencio": [["tecla", KEY_M]],
	"pausa": [["tecla", KEY_ESCAPE], ["tecla", KEY_P]],
	"menu": [["tecla", KEY_Q]],
	"corta": [["tecla", KEY_T]],
	"confirmar": [["tecla", KEY_ENTER], ["tecla", KEY_KP_ENTER]],
	"movimiento": [["tecla", KEY_N]],
}

var juego := Viaje.new()
var nino := Nino.new()
var calle := Costa.new()
var cabina := Cabina.new()
var ui := Tablero.new()
var sonido := Sonido.new()
var locutor := AudioStreamPlayer.new()
var pausa := false
var oculto := false
var mudo := false
var reducido := false
var cerrando := false
var vista := Vector2.ZERO
var raton := Vector2.ZERO
var enfocar := 0.0
var t := 0.0
var espera := -1.0
var emision := -1
var temblor := 0.0

# Resortes de la carrocería, integrados a paso fijo.
var cabeceo := 0.0
var cabeceo_v := 0.0
var balanceo := 0.0
var balanceo_v := 0.0
var salto := 0.0
var salto_v := 0.0
var cabeza := Vector2.ZERO

var _previo := {}
var _actual := {}
var _pendiente := {}


static func registrar_acciones() -> void:
	for accion in ACCIONES:
		if InputMap.has_action(accion):
			continue
		InputMap.add_action(accion, 0.2)
		for e in ACCIONES[accion]:
			var ev: InputEvent
			match e[0]:
				"fisica":
					ev = InputEventKey.new()
					ev.physical_keycode = e[1]
				"tecla":
					ev = InputEventKey.new()
					ev.keycode = e[1]
				"raton":
					ev = InputEventMouseButton.new()
					ev.button_index = e[1]
			InputMap.action_add_event(accion, ev)


func _ready() -> void:
	registrar_acciones()
	get_tree().auto_accept_quit = false
	add_child(locutor)
	add_child(calle)
	add_child(cabina)
	add_child(sonido)
	var capa := CanvasLayer.new()
	capa.layer = 5
	add_child(capa)
	ui.viaje = juego
	capa.add_child(ui)
	get_window().focus_exited.connect(_sin_foco)
	_actual = _foto()
	_previo = _actual
	_representar(0.0, 1.0)


func _sin_foco() -> void:
	if juego.estado == Viaje.Estado.RUTA:
		_pausar(true)


func _pausar(valor: bool) -> void:
	pausa = valor
	sonido.interrumpir(valor)
	locutor.stream_paused = valor
	ui.pausa = pausa
	raton = Vector2.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pausa else Input.MOUSE_MODE_HIDDEN


func iniciar(corta: bool) -> void:
	sonido.volver()
	locutor.stop()
	espera = -1.0
	juego.iniciar(corta)
	nino.iniciar(juego.semilla)
	_pausar(false)
	oculto = false
	t = 0.0
	vista = Vector2.ZERO
	enfocar = 0.0
	cabeceo = 0.0
	cabeceo_v = 0.0
	balanceo = 0.0
	balanceo_v = 0.0
	salto = 0.0
	salto_v = 0.0
	_pendiente.clear()
	_actual = _foto()
	_previo = _actual


func portada() -> void:
	sonido.volver()
	locutor.stop()
	espera = -1.0
	juego = Viaje.new()
	ui.viaje = juego
	pausa = false
	ui.pausa = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	enfocar = 0.0
	vista = Vector2.ZERO
	raton = Vector2.ZERO
	t = 0.0
	_actual = _foto()
	_previo = _actual


func _audio() -> void:
	mudo = not mudo
	sonido.silenciar(mudo)
	locutor.volume_db = -80.0 if mudo else -1.2
	ui.mudo = mudo


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		ui.puntero = event.position
		if not pausa and juego.estado == Viaje.Estado.RUTA:
			raton = (event.position / Vector2(800, 450) - Vector2.ONE).clamp(
				Vector2(-1, -1), Vector2(1, 1)
			)
		return
	var en_ruta: bool = juego.estado == Viaje.Estado.RUTA and not pausa
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if ui.SONIDO.has_point(event.position) and not en_ruta:
			_audio()
		elif en_ruta:
			_pendiente["luces"] = true
		elif ui.CARRETERA.has_point(event.position):
			_orden("confirmar")
		elif ui.CORTO.has_point(event.position):
			_orden("corta" if juego.estado == Viaje.Estado.PORTADA else "menu")
		return
	if event.is_echo() or not event.is_pressed():
		return
	for accion in [
		"silencio",
		"pantalla",
		"movimiento",
		"pausa",
		"menu",
		"corta",
		"confirmar",
		"indicadores",
		"luces",
		"claxon",
		"limpiar"
	]:
		if event.is_action_pressed(accion):
			_orden(accion)
			return


func _orden(accion: String) -> void:
	match accion:
		"silencio":
			_audio()
			return
		"pantalla":
			var vent := get_window()
			vent.mode = (
				Window.MODE_WINDOWED
				if vent.mode == Window.MODE_FULLSCREEN
				else Window.MODE_FULLSCREEN
			)
			return
		"movimiento":
			reducido = not reducido
			ui.reducido = reducido
			return
	if pausa:
		if accion in ["pausa", "confirmar"]:
			_pausar(false)
		elif accion == "menu":
			portada()
		return
	match juego.estado:
		Viaje.Estado.PORTADA:
			if accion in ["confirmar", "luces"]:
				iniciar(false)
			elif accion == "corta":
				iniciar(true)
			elif accion == "pausa":
				_salir()
		Viaje.Estado.RUTA, Viaje.Estado.CRUCE, Viaje.Estado.RECUPERA:
			match accion:
				"pausa":
					_pausar(true)
				"indicadores":
					oculto = not oculto
				"luces", "claxon", "limpiar":
					_pendiente[accion] = true
		Viaje.Estado.FIN:
			if accion == "confirmar":
				iniciar(juego.corta)
			elif accion in ["pausa", "menu"]:
				portada()


## Mandos del paso actual: ejes continuos más las pulsaciones pendientes.
func leer_mandos() -> Dictionary:
	var m := {
		"acelerar": Input.get_action_strength("acelerar"),
		"frenar": Input.get_action_strength("frenar"),
		"girar": Input.get_action_strength("derecha") - Input.get_action_strength("izquierda"),
		"espejo": Input.is_action_pressed("espejo"),
		"luces": _pendiente.get("luces", false),
		"claxon": _pendiente.get("claxon", false),
		"limpiar": _pendiente.get("limpiar", false),
	}
	_pendiente.clear()
	return m


func _physics_process(dt: float) -> void:
	if cerrando or pausa:
		return
	_previo = _actual
	var m := leer_mandos()
	juego.paso(dt, m)
	nino.paso(dt, juego, juego.salidas, juego.impulsos)
	_resortes(dt)
	for salida in juego.salidas:
		var nombre: String = salida.nombre
		if nombre.begins_with("voz"):
			emision = int(nombre.right(1))
			espera = 0.34 if emision != 5 else 0.65
		else:
			sonido.efecto(nombre, salida.fuerza, salida.lado)
			if nombre == "motor":
				temblor = 1.0
	juego.salidas.clear()
	sonido.conducir(
		juego.coche, juego.estado == Viaje.Estado.RUTA or juego.estado == Viaje.Estado.CRUCE, dt
	)
	_actual = _foto()


## Cabeceo por aceleración longitudinal, balanceo por lateral y saltos por baches.
func _resortes(dt: float) -> void:
	var c = juego.coche
	var meta_cabeceo: float = clampf(c.acel_long * 0.0058, -0.04, 0.02)
	var meta_balanceo: float = clampf(c.acel_lat * 0.0042, -0.03, 0.03)
	for imp in juego.impulsos:
		var f: float = imp.fuerza
		salto_v += 0.55 * f
		cabeceo_v += 0.22 * f * imp.eje
		balanceo_v += 0.26 * f * imp.lado
	juego.impulsos.clear()
	# Muelles subamortiguados: tardan en asentarse, como un coche pesado.
	cabeceo_v += ((meta_cabeceo - cabeceo) * 95.0 - cabeceo_v * 7.0) * dt
	cabeceo += cabeceo_v * dt
	balanceo_v += ((meta_balanceo - balanceo) * 80.0 - balanceo_v * 7.5) * dt
	balanceo += balanceo_v * dt
	salto_v += (-salto * 210.0 - salto_v * 8.5) * dt
	salto += salto_v * dt
	# La cabeza se queda atrás un instante al acelerar o frenar.
	cabeza = cabeza.lerp(Vector2(-c.acel_lat, c.acel_long) * 0.6, 1.0 - exp(-dt * 6.0))


func _foto() -> Dictionary:
	var c = juego.coche
	var r = juego.rojo
	return {
		"X": c.X,
		"s": c.s,
		"rumbo": c.rumbo,
		"volante": c.volante,
		"v": c.v,
		"rojo_s": r.s,
		"rojo_x": r.x,
		"rojo_rumbo": r.rumbo(),
		"cabeceo": cabeceo,
		"balanceo": balanceo,
		"salto": salto,
		"cabeza": cabeza,
		"nino_cuerpo": nino.cuerpo,
		"nino_cabeza": nino.cabeza,
		"nino_inclina": nino.inclina,
		"nino_cerca": nino.cerca,
		"nino_giro": nino.giro,
		"nino_mirada": nino.mirada,
		"nino_parpado": nino.parpado,
		"nino_respira": nino.respira,
		"nino_boca": nino.boca,
		"nino_asiente": nino.asiente,
		"nino_cejas": nino.cejas,
		"nino_redondea": nino.redondea,
		"nino_miedo": nino.miedo,
	}


func _process(delta: float) -> void:
	if cerrando:
		return
	var dt := minf(0.12, delta)
	var ruta: bool = juego.estado == Viaje.Estado.RUTA
	if not pausa:
		t += dt
		temblor = move_toward(temblor, 0.0, dt * 1.4)
		var mirando: bool = ruta and juego.mirando
		enfocar = lerpf(enfocar, float(mirando), 1.0 - exp(-dt * 8.0))
		raton = raton.move_toward(Vector2.ZERO, dt * 0.62)
		vista = vista.lerp(raton if ruta else Vector2.ZERO, 1.0 - exp(-dt * 6.0))
		if juego.estado == Viaje.Estado.FIN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if espera >= 0.0:
			espera -= dt
			if espera < 0.0:
				_habla(emision)
		_representar(dt, Engine.get_physics_interpolation_fraction())
	sonido.actualizar(
		juego.salpicadura, 1.0 - juego.corriente, ruta and not pausa, dt, locutor.playing
	)
	ui.oculto = oculto
	ui.queue_redraw()


func _mezcla(clave: String, f: float) -> Variant:
	var a = _previo.get(clave, _actual[clave])
	var b = _actual[clave]
	if clave.ends_with("rumbo"):
		return a + wrapf(b - a, -PI, PI) * f
	return lerp(a, b, f)


func _representar(dt: float, f: float) -> void:
	var p := {}
	for clave in _actual:
		p[clave] = _mezcla(clave, f)
	var suave := 0.3 if reducido else 1.0
	p.cabeceo *= suave
	p.balanceo = clampf(p.balanceo * suave, -0.035, 0.035)
	p.salto *= suave
	p.vista = vista
	p.zoom = 1.0 + enfocar * 0.24
	p.t = t
	calle.conducir(juego, p, dt)
	cabina.mostrar(juego, p, enfocar, temblor, suave)
	ui.pulso = t
	var noche := 0.0
	match juego.estado:
		Viaje.Estado.CRUCE:
			var dura: float = Viaje.TRANSICION * (0.7 if juego.corta else 1.0)
			noche = (
				smoothstep(0.0, 0.5, juego.tiempo_estado)
				* (1.0 - smoothstep(dura - 0.4, dura, juego.tiempo_estado))
			)
		Viaje.Estado.RECUPERA:
			noche = sin(PI * clampf(juego.tiempo_estado / Viaje.RECUPERACION, 0.0, 1.0)) * 0.96
		Viaje.Estado.RUTA:
			noche = (
				clampf(1.0 - juego.tiempo_estado * 1.6, 0.0, 1.0)
				if juego.vuelta > 0 or juego.errores > 0
				else 0.0
			)
	ui.noche = noche


func _habla(indice: int) -> void:
	var nombre: String = "res://voz/" + TOMAS[indice] + ".ogg"
	if ResourceLoader.exists(nombre):
		locutor.stream = load(nombre)
		locutor.volume_db = -80.0 if mudo else -1.2
		locutor.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_salir()


func _salir() -> void:
	if cerrando:
		return
	cerrando = true
	locutor.stop()
	sonido.detener()
	# Dos ciclos del mezclador para retirar los streams Ogg antes de cerrar el dispositivo.
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()
