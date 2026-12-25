extends Node
## Mezcla local de la cabina. Las cinco capas tienen duraciones distintas
## para que las olas, la lluvia y el asfalto no vuelvan a coincidir en cada vuelta.

const FONDOS := {
	"bloque": preload("res://audio/bloque.ogg"),
	"asfalto": preload("res://audio/asfalto.ogg"),
	"cristal": preload("res://audio/cristal.ogg"),
	"rompiente": preload("res://audio/rompiente.ogg"),
	"sombra": preload("res://audio/sombra.ogg")
}

const EVENTOS := {
	"luces": [preload("res://audio/luces.ogg"), 0.48],
	"bocina": [preload("res://audio/bocina.ogg"), 0.56],
	"acierto": [preload("res://audio/acierto.ogg"), 0.64],
	"error": [preload("res://audio/error.ogg"), 0.53],
	"radio": [preload("res://audio/radio.ogg"), 0.51],
	"golpe": [preload("res://audio/golpe.ogg"), 0.68],
	"final": [preload("res://audio/final.ogg"), 0.73],
	"motor": [preload("res://audio/motor.ogg"), 0.49],
	"limpia": [preload("res://audio/limpia.ogg"), 0.22]
}

var _pistas := {}
var _niveles := {}
var _mudo := false
var con_salida := true
var _arranque := 0.0
var _velocidad := 0.0
var _marcha := 0.0
var _fondo := 0.0
var _sombra := 0.0
var _atenuacion := 0.0
var _mezcla_voz := 1.0
var _azar := RandomNumberGenerator.new()


func _ready() -> void:
	# Ahorra decodificación sin dispositivo de audio, salvo al grabar vídeo.
	if AudioServer.has_method("get_driver_name") and not OS.has_feature("movie"):
		con_salida = AudioServer.call("get_driver_name") != "Dummy"
	for nombre in FONDOS:
		var pista := _crear(nombre, FONDOS[nombre], true)
		if con_salida:
			pista.play()
	for nombre in EVENTOS:
		_crear(nombre, EVENTOS[nombre][0], false)
		_nivel(nombre, EVENTOS[nombre][1])


func _crear(nombre: String, flujo: AudioStreamOggVorbis, bucle: bool) -> AudioStreamPlayer:
	var pista := AudioStreamPlayer.new()
	pista.name = nombre.capitalize()
	flujo.loop = bucle
	pista.stream = flujo
	pista.volume_db = -80.0
	add_child(pista)
	_pistas[nombre] = pista
	_niveles[nombre] = 0.0
	return pista


func _nivel(nombre: String, amplitud: float) -> void:
	_niveles[nombre] = amplitud
	var pista: AudioStreamPlayer = _pistas[nombre]
	pista.volume_db = -80.0 if _mudo else linear_to_db(maxf(0.0001, amplitud))


func actualizar(velocidad: float, oscuridad: float, activo: bool, delta: float, habla: bool) -> void:
	var paso := maxf(0.0, delta)
	var objetivo := clampf(velocidad, 0.0, 1.0) if activo else 0.0
	_velocidad = lerpf(_velocidad, objetivo, 1.0 - exp(-3.1 * paso))
	_sombra = lerpf(_sombra, clampf(oscuridad, 0.0, 1.0), 1.0 - exp(-2.0 * paso))
	_marcha = lerpf(_marcha, float(activo), 1.0 - exp(-4.0 * paso))
	_fondo = minf(1.0, _fondo + paso * 1.8)
	_arranque = maxf(0.0, _arranque - paso)
	_atenuacion *= exp(-1.9 * paso)

	# La pista del V8 está a 1.020 rpm. Varía de 755 en ralentí a 1.940 rpm.
	var motor: AudioStreamPlayer = _pistas["bloque"]
	var ruedas: AudioStreamPlayer = _pistas["asfalto"]
	motor.pitch_scale = 0.74 + 1.16 * _velocidad
	ruedas.pitch_scale = 0.70 + 0.50 * _velocidad
	var carga := clampf((objetivo - _velocidad) * 2.4, -0.33, 0.58)
	var entrada := 1.0 - smoothstep(0.4, 1.36, _arranque)
	# Deja espacio a la voz sin ocultar las señales de juego.
	var ritmo := 25.0 if habla else 3.5
	_mezcla_voz = lerpf(_mezcla_voz, 0.5 if habla else 1.0, 1.0 - exp(-ritmo * paso))
	for nombre in ["motor", "radio", "final"]:
		_nivel(nombre, EVENTOS[nombre][1] * _mezcla_voz)
	var ambiente := _mezcla_voz * _fondo * (0.56 + 0.44 * _marcha) * (1.0 - _atenuacion)
	var traccion := _mezcla_voz * _marcha * (1.0 - _atenuacion) * entrada
	_nivel("bloque", (0.18 + 0.13 * _velocidad) * (1.0 + carga) * traccion)
	_nivel("asfalto", 0.23 * sqrt(_velocidad) * traccion)
	_nivel("cristal", (0.18 + 0.06 * _velocidad) * ambiente)
	_nivel("rompiente", (0.21 + 0.10 * _sombra) * ambiente)
	_nivel("sombra", 0.27 * _sombra * ambiente)


func efecto(nombre: String) -> void:
	if not EVENTOS.has(nombre):
		return
	var pista: AudioStreamPlayer = _pistas[nombre]
	if pista.playing and pista.get_playback_position() < 0.09:
		return
	match nombre:
		"motor":
			_arranque = 2.28
		"luces", "limpia", "golpe":
			pista.pitch_scale = _azar.randf_range(0.96, 1.04)
		"acierto", "error", "bocina", "radio":
			_atenuacion = 0.43
		"final":
			_atenuacion = 0.73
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
	for nombre in EVENTOS:
		_pistas[nombre].stream_paused = v


func volver() -> void:
	for nombre in EVENTOS:
		_pistas[nombre].stop()
	_arranque=0.0
