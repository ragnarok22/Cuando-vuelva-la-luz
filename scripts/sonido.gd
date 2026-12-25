extends Node
## Mezcla local de la cabina con los Ogg del proyecto, sin archivos nuevos.
## El motor responde a las rpm y a la carga del pedal, no a la velocidad de las
## ruedas: al soltar el acelerador baja el empuje aunque el carro siga rodando,
## y cada cambio de marcha corta y recupera el sonido. Las ruedas, el agua, los
## baches y los roces son capas distintas. El mar suena a la izquierda y los
## portales a la derecha; un limitador en el bus principal evita la saturación.

const FONDOS := {
	"bloque": preload("res://audio/bloque.ogg"),
	"asfalto": preload("res://audio/asfalto.ogg"),
	"cristal": preload("res://audio/cristal.ogg"),
	"rompiente": preload("res://audio/rompiente.ogg"),
	"sombra": preload("res://audio/sombra.ogg")
}

## nombre: [flujo, volumen, bus, tono mínimo, tono máximo, duración (0 = entera)]
const EVENTOS := {
	"luces": [preload("res://audio/luces.ogg"), 0.48, "Master", 0.96, 1.04, 0.0],
	"bocina": [preload("res://audio/bocina.ogg"), 0.56, "Master", 1.0, 1.0, 0.0],
	"acierto": [preload("res://audio/acierto.ogg"), 0.5, "Master", 1.0, 1.0, 0.0],
	"error": [preload("res://audio/error.ogg"), 0.45, "Master", 1.0, 1.0, 0.0],
	"radio": [preload("res://audio/radio.ogg"), 0.51, "Master", 1.0, 1.0, 0.0],
	"golpe": [preload("res://audio/golpe.ogg"), 0.62, "Lateral", 0.92, 1.05, 0.0],
	"choque": [preload("res://audio/golpe.ogg"), 0.85, "Lateral", 0.72, 0.78, 0.0],
	"bache": [preload("res://audio/golpe.ogg"), 0.6, "Lateral", 0.55, 0.66, 0.0],
	"puerta": [preload("res://audio/golpe.ogg"), 0.34, "Portal", 1.25, 1.35, 0.0],
	"apagon": [preload("res://audio/luces.ogg"), 0.42, "Portal", 0.52, 0.58, 0.0],
	"roce": [preload("res://audio/asfalto.ogg"), 0.55, "Lateral", 1.8, 2.1, 0.45],
	"raspa": [preload("res://audio/asfalto.ogg"), 0.38, "Lateral", 2.2, 2.5, 0.22],
	"chapoteo": [preload("res://audio/rompiente.ogg"), 0.5, "Lateral", 1.55, 1.8, 0.7],
	"salpica": [preload("res://audio/rompiente.ogg"), 0.62, "Mar", 1.15, 1.25, 1.6],
	"ola": [preload("res://audio/rompiente.ogg"), 0.75, "Mar", 0.82, 0.9, 2.6],
	"oleaje": [preload("res://audio/rompiente.ogg"), 0.4, "Mar", 0.95, 1.0, 2.2],
	"ausencia": [preload("res://audio/sombra.ogg"), 0.5, "Master", 0.8, 0.8, 2.4],
	"final": [preload("res://audio/final.ogg"), 0.73, "Master", 1.0, 1.0, 0.0],
	"motor": [preload("res://audio/motor.ogg"), 0.49, "Master", 1.0, 1.0, 0.0],
	"limpia": [preload("res://audio/limpia.ogg"), 0.22, "Master", 0.97, 1.03, 0.0],
	"frenazo": [preload("res://audio/asfalto.ogg"), 0.5, "Master", 1.55, 1.7, 0.8]
}

## Señales del viaje que suenan con otro nombre.
const ALIAS := {"cruce": "acierto", "recuerdo": "acierto"}
## Rpm de la grabación de bloque.ogg.
const RPM_PISTA := 1020.0

var _pistas := {}
var _niveles := {}
var _fin := {}
var _mudo := false
var con_salida := true
var _arranque := 0.0
var _rpm := 720.0
var _carga := 0.0
var _rodar := 0.0
var _agua := 0.0
var _freno := 0.0
var _marcha := 0.0
var _corte := 0.0
var _fondo := 0.0
var _sombra := 0.0
var _salpicadura := 0.0
var _atenuacion := 0.0
var _mezcla_voz := 1.0
var _reloj := 0.0
var _azar := RandomNumberGenerator.new()
var _lateral: AudioEffectPanner


func _ready() -> void:
	# Ahorra decodificación sin dispositivo de audio, salvo al grabar vídeo.
	if AudioServer.has_method("get_driver_name") and not OS.has_feature("movie"):
		con_salida = AudioServer.call("get_driver_name") != "Dummy"
	_azar.seed = 2037
	_buses()
	for nombre in FONDOS:
		var bus := "Mar" if nombre == "rompiente" else "Master"
		var pista := _crear(nombre, FONDOS[nombre], true, bus)
		if con_salida:
			pista.play()
	# Siseo de las gomas al frenar sobre mojado: otra lectura del asfalto, más aguda.
	var siseo := _crear("siseo", FONDOS["asfalto"], true, "Master")
	siseo.pitch_scale = 1.45
	if con_salida:
		siseo.play()
	for nombre in EVENTOS:
		var datos: Array = EVENTOS[nombre]
		_crear(nombre, datos[0], false, datos[2])
		_nivel(nombre, datos[1])


func _buses() -> void:
	var limite := AudioEffectHardLimiter.new()
	limite.ceiling_db = -0.6
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, limite)
	for datos in [["Mar", -0.7], ["Portal", 0.6], ["Lateral", 0.0]]:
		var nombre: String = datos[0]
		var indice := AudioServer.get_bus_index(nombre)
		if indice < 0:
			AudioServer.add_bus()
			indice = AudioServer.bus_count - 1
			AudioServer.set_bus_name(indice, nombre)
			AudioServer.set_bus_send(indice, "Master")
			var panner := AudioEffectPanner.new()
			panner.pan = datos[1]
			AudioServer.add_bus_effect(indice, panner)
		if nombre == "Lateral":
			_lateral = AudioServer.get_bus_effect(indice, 0)


func _crear(
	nombre: String, flujo: AudioStreamOggVorbis, bucle: bool, bus: String
) -> AudioStreamPlayer:
	var pista := AudioStreamPlayer.new()
	pista.name = nombre.capitalize()
	# Los efectos que comparten grabación con un fondo usan su propia copia sin bucle.
	var propio: AudioStreamOggVorbis = flujo if bucle else flujo.duplicate()
	propio.loop = bucle
	pista.stream = propio
	pista.bus = bus
	pista.volume_db = -80.0
	add_child(pista)
	_pistas[nombre] = pista
	_niveles[nombre] = 0.0
	return pista


func _nivel(nombre: String, amplitud: float) -> void:
	_niveles[nombre] = amplitud
	var pista: AudioStreamPlayer = _pistas[nombre]
	pista.volume_db = -80.0 if _mudo else linear_to_db(maxf(0.0001, amplitud))


## Motor y ruedas a partir del estado físico del carro, en cada paso fijo.
func conducir(coche, activo: bool, dt: float) -> void:
	var paso := maxf(0.0, dt)
	_marcha = lerpf(_marcha, float(activo), 1.0 - exp(-4.0 * paso))
	_rpm = lerpf(_rpm, coche.rpm if activo else 0.0, 1.0 - exp(-14.0 * paso))
	var objetivo_carga: float = coche.pedal if coche.cambio <= 0.0 else 0.0
	_carga = lerpf(_carga, objetivo_carga, 1.0 - exp(-9.0 * paso))
	_corte = 1.0 if coche.cambio > 0.0 else maxf(0.0, _corte - paso * 5.0)
	_rodar = lerpf(_rodar, clampf(coche.v / 18.0, 0.0, 1.0), 1.0 - exp(-6.0 * paso))
	_agua = lerpf(
		_agua, clampf(maxf(coche.agua_izq, coche.agua_der), 0.0, 1.0), 1.0 - exp(-8.0 * paso)
	)
	var frenando: float = coche.freno * clampf(coche.v / 6.0, 0.0, 1.0) if activo else 0.0
	_freno = lerpf(_freno, frenando, 1.0 - exp(-12.0 * paso))
	_lateral.pan = lerpf(_lateral.pan, 0.0, 1.0 - exp(-1.5 * paso))


func actualizar(
	salpicadura: float, oscuridad: float, activo: bool, delta: float, habla: bool
) -> void:
	var paso := maxf(0.0, delta)
	_reloj += paso
	_sombra = lerpf(_sombra, clampf(oscuridad, 0.0, 1.0), 1.0 - exp(-2.0 * paso))
	_salpicadura = lerpf(_salpicadura, clampf(salpicadura, 0.0, 1.0), 1.0 - exp(-3.0 * paso))
	_fondo = minf(1.0, _fondo + paso * 1.8)
	_arranque = maxf(0.0, _arranque - paso)
	_atenuacion *= exp(-1.9 * paso)
	for nombre in _fin:
		if _reloj >= _fin[nombre]:
			_pistas[nombre].stop()
	for nombre in _fin.keys():
		if not _pistas[nombre].playing:
			_fin.erase(nombre)

	# La pista del V8 está grabada a unas 1.020 rpm: el tono sigue a las rpm reales.
	var motor: AudioStreamPlayer = _pistas["bloque"]
	var ruedas: AudioStreamPlayer = _pistas["asfalto"]
	motor.pitch_scale = clampf(_rpm / RPM_PISTA, 0.6, 2.4)
	ruedas.pitch_scale = 0.62 + 0.62 * _rodar - 0.12 * _agua
	var entrada := 1.0 - smoothstep(0.4, 1.36, _arranque)
	# Deja espacio a la voz sin ocultar las señales de juego.
	var ritmo := 25.0 if habla else 3.5
	_mezcla_voz = lerpf(_mezcla_voz, 0.5 if habla else 1.0, 1.0 - exp(-ritmo * paso))
	for nombre in ["motor", "radio", "final"]:
		_nivel(nombre, EVENTOS[nombre][1] * _mezcla_voz)
	var ambiente := _mezcla_voz * _fondo * (0.56 + 0.44 * _marcha) * (1.0 - _atenuacion)
	var traccion := _mezcla_voz * _marcha * (1.0 - _atenuacion * 0.6) * entrada
	# Ralentí audible; la carga empuja el volumen y el corte del cambio lo hunde.
	var empuje := 0.16 + 0.1 * clampf((_rpm - 700.0) / 1600.0, 0.0, 1.0) + 0.14 * _carga
	_nivel("bloque", empuje * (1.0 - 0.55 * _corte) * traccion)
	# Rodar mojado: más siseo con agua bajo las ruedas.
	_nivel("asfalto", (0.2 * sqrt(_rodar) + 0.12 * _agua * sqrt(_rodar)) * traccion)
	_nivel("siseo", 0.3 * _freno * sqrt(_rodar) * traccion)
	_nivel("cristal", (0.16 + 0.07 * _rodar + 0.1 * _salpicadura) * ambiente)
	_nivel("rompiente", (0.2 + 0.1 * _sombra) * ambiente)
	_nivel("sombra", 0.27 * _sombra * ambiente)


func efecto(nombre: String, fuerza := 1.0, lado := 0.0) -> void:
	var clave: String = ALIAS.get(nombre, nombre)
	if not EVENTOS.has(clave):
		return
	var datos: Array = EVENTOS[clave]
	var pista: AudioStreamPlayer = _pistas[clave]
	if pista.playing and pista.get_playback_position() < 0.09:
		return
	var f := clampf(fuerza, 0.0, 1.5)
	match clave:
		"motor":
			_arranque = 2.28
		"acierto", "error", "bocina", "radio":
			_atenuacion = 0.43
		"choque":
			_atenuacion = 0.5
		"final":
			_atenuacion = 0.73
	if datos[2] == "Lateral":
		_lateral.pan = clampf(lado, -1.0, 1.0) * 0.8
	var base: float = datos[1]
	if (
		clave
		in [
			"golpe",
			"bache",
			"roce",
			"raspa",
			"chapoteo",
			"salpica",
			"ola",
			"oleaje",
			"puerta",
			"apagon"
		]
	):
		base *= clampf(0.35 + 0.65 * f, 0.2, 1.2)
	_nivel(clave, base)
	pista.pitch_scale = _azar.randf_range(datos[3], datos[4])
	if datos[5] > 0.0:
		_fin[clave] = _reloj + float(datos[5])
	else:
		_fin.erase(clave)
	if not _mudo and con_salida:
		pista.play()


func silenciar(valor: bool) -> void:
	_mudo = valor
	for nombre in _pistas:
		_nivel(nombre, _niveles[nombre])


func detener() -> void:
	for nombre in _pistas:
		var pista: AudioStreamPlayer = _pistas[nombre]
		pista.stop()


func interrumpir(v: bool) -> void:
	for nombre in _pistas:
		_pistas[nombre].stream_paused = v


func volver() -> void:
	for nombre in EVENTOS:
		_pistas[nombre].stop()
	_fin.clear()
	_arranque = 0.0
