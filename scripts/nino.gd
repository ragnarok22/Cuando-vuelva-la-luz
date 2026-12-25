extends RefCounted
## El niño del asiento trasero, visto en el retrovisor. Calcula su postura a
## paso fijo:
## - inercia del cuerpo y de la cabeza con la marcha del carro;
## - respiración, parpadeo y una mirada que busca lo que pasa fuera;
## - reacciones a baches, frenazos, bocina, olas y al apagón;
## - la boca cuando habla.
## No decide nada del juego. Es determinista con semilla para las pruebas.
## Desplazamientos en píxeles del arte (1672 × 941), ángulos en radianes.

var azar := RandomNumberGenerator.new()

# Postura que dibuja la cabina.
var cuerpo := Vector2.ZERO
var cabeza := Vector2.ZERO
var inclina := 0.0
var cerca := 0.0
## Giro de la cara: −1 hacia el mar (izquierda), 1 hacia los portales.
var giro := 0.0
## Mirada de los ojos, de −1 a 1 en cada eje. (0, 0) es mirar al espejo, a ti.
var mirada := Vector2.ZERO
## 0 abierto, 1 cerrado.
var parpado := 0.0
## −1 a 1: fase de la respiración.
var respira := 0.0
var boca := 0.0
var miedo := 0.0

var _cuerpo_v := Vector2.ZERO
var _cabeza_v := Vector2.ZERO
var _inclina_v := 0.0
var _cerca_v := 0.0
var _fase := 0.0
var _proximo_parpadeo := 2.0
var _en_parpadeo := -1.0
var _repite := false
var _proxima_mirada := 2.5
var _meta := Vector2.ZERO
var _meta_giro := 0.0
var _habla := 0.0
var _reloj := 0.0
## Fases del desasosiego: un niño nunca se queda del todo quieto.
var _inquieto := PackedFloat32Array([0, 0, 0, 0, 0])


func iniciar(semilla: int) -> void:
	azar.seed = semilla
	cuerpo = Vector2.ZERO
	cabeza = Vector2.ZERO
	inclina = 0.0
	cerca = 0.0
	giro = 0.0
	mirada = Vector2.ZERO
	parpado = 0.0
	respira = 0.0
	boca = 0.0
	miedo = 0.0
	_cuerpo_v = Vector2.ZERO
	_cabeza_v = Vector2.ZERO
	_inclina_v = 0.0
	_cerca_v = 0.0
	_fase = azar.randf() * TAU
	_proximo_parpadeo = azar.randf_range(1.2, 3.0)
	_en_parpadeo = -1.0
	_proxima_mirada = azar.randf_range(2.0, 4.0)
	_meta = Vector2.ZERO
	_meta_giro = 0.0
	_reloj = 0.0
	for i in _inquieto.size():
		_inquieto[i] = azar.randf() * TAU


## v: el viaje. eventos: sus salidas de este paso. golpes: sus impulsos.
func paso(dt: float, v, eventos: Array, golpes: Array) -> void:
	_reloj += dt
	var c = v.coche
	miedo = move_toward(miedo, 1.0 - v.corriente, dt * 0.8)
	_inercia(dt, c)
	for g in golpes:
		var f: float = g.fuerza
		_cuerpo_v.y -= 55.0 * f
		_cabeza_v.y -= 30.0 * f
		_inclina_v += 0.5 * f * float(g.lado)
		if f > 0.3 and azar.randf() < 0.6:
			_parpadear()
	for e in eventos:
		match e.nombre:
			"bocina":
				_sobresalto(0.45)
			"golpe", "choque":
				_sobresalto(1.0)
			"frenazo":
				_cerca_v += 0.25
			"apagon":
				miedo = maxf(miedo, 0.6)
				_proxima_mirada = minf(_proxima_mirada, 0.2)
	_respirar(dt)
	_parpados(dt)
	_mirar(dt, v)
	_hablar(dt, v)


## Resortes amortiguados: el cuerpo se mueve con la inercia y la cabeza llega tarde.
func _inercia(dt: float, c) -> void:
	var lateral: float = clampf(c.acel_lat, -5.0, 5.0)
	var longitudinal: float = clampf(c.acel_long, -7.0, 4.0)
	# En una curva a la derecha el cuerpo se va a la izquierda del carro, que en
	# el retrovisor también queda a la izquierda. Al frenar se acerca al espejo.
	var meta_cuerpo := Vector2(-lateral * 1.1, -longitudinal * 0.35 + miedo * 1.6)
	var meta_cerca := clampf(-longitudinal * 0.006, -0.015, 0.035)
	var meta_inclina := -lateral * 0.02
	# Se acomoda en el asiento: derivas lentas que no se repiten igual.
	var t := _reloj
	var deriva := Vector2(sin(t * 0.37 + _inquieto[0]) * 1.1 + sin(t * 0.83 + _inquieto[1]) * 0.45, sin(t * 0.51 + _inquieto[2]) * 0.5)
	meta_cuerpo += deriva * (1.0 + miedo)
	meta_inclina += sin(t * 0.29 + _inquieto[3]) * 0.03 + sin(t * 0.71 + _inquieto[4]) * 0.012
	_cuerpo_v += ((meta_cuerpo - cuerpo) * 38.0 - _cuerpo_v * 7.5) * dt
	cuerpo += _cuerpo_v * dt
	# La cabeza sigue al cuerpo con algo de retraso y se balancea un poco.
	var arrastre := (meta_cuerpo - cuerpo) * 0.55
	_cabeza_v += ((arrastre - cabeza) * 26.0 - _cabeza_v * 4.2) * dt
	cabeza += _cabeza_v * dt
	_inclina_v += ((meta_inclina - inclina) * 22.0 - _inclina_v * 4.0) * dt
	inclina += _inclina_v * dt
	_cerca_v += ((meta_cerca - cerca) * 30.0 - _cerca_v * 7.0) * dt
	cerca += _cerca_v * dt
	cuerpo = cuerpo.clamp(Vector2(-6, -7), Vector2(6, 6))
	cabeza = cabeza.clamp(Vector2(-4, -5), Vector2(4, 4))
	inclina = clampf(inclina, -0.09, 0.09)
	cerca = clampf(cerca, -0.02, 0.045)


func _sobresalto(f: float) -> void:
	_cuerpo_v.y -= 40.0 * f
	_cabeza_v += Vector2(azar.randf_range(-12.0, 12.0), -25.0) * f
	_meta = Vector2(azar.randf_range(-0.2, 0.2), -0.1)
	_proxima_mirada = 1.2
	_parpadear()


func _respirar(dt: float) -> void:
	_fase += dt * TAU * (0.27 + 0.2 * miedo)
	respira = sin(_fase) * (1.0 + 0.6 * miedo)


func _parpadear() -> void:
	if _en_parpadeo < 0.0:
		_en_parpadeo = 0.0


func _parpados(dt: float) -> void:
	if _en_parpadeo >= 0.0:
		_en_parpadeo += dt
		# Cierra en 0,07 s, se queda 0,04 s y abre en 0,11 s.
		var t := _en_parpadeo
		if t < 0.07:
			parpado = t / 0.07
		elif t < 0.11:
			parpado = 1.0
		elif t < 0.22:
			parpado = 1.0 - (t - 0.11) / 0.11
		else:
			parpado = 0.0
			_en_parpadeo = -1.0
			if _repite:
				_repite = false
				_proximo_parpadeo = 0.12
			else:
				_proximo_parpadeo = azar.randf_range(2.2, 5.5) * (1.0 - 0.45 * miedo)
				_repite = azar.randf() < 0.18
		return
	_proximo_parpadeo -= dt
	if _proximo_parpadeo <= 0.0:
		_parpadear()


## Lo que pasa fuera atrae su mirada. Si no pasa nada, mira por las ventanas o a ti.
func _mirar(dt: float, v) -> void:
	var s: float = v.coche.s
	var motivo := false
	var meta := _meta
	var meta_giro := _meta_giro
	if v.mirando:
		# Le sostiene la mirada a quien lo mira por el espejo.
		meta = Vector2.ZERO
		meta_giro = 0.0
		motivo = true
	elif v.ola.t > -2.6 and v.ola.t < 2.2 and absf(v.ola.s - s) < 95.0:
		meta = Vector2(-1.0, -0.15)
		meta_giro = -0.9
		motivo = true
	elif v.cine.luz > 0.3 and v.cine.s - s > -6.0 and v.cine.s - s < 150.0:
		meta = Vector2(0.95, -0.1)
		meta_giro = 0.75
		motivo = true
	elif v.lugares.has("casa") and absf(v.lugares.casa - s) < 60.0:
		meta = Vector2(1.0, 0.0)
		meta_giro = 0.85
		motivo = true
	elif v.rojo.activo and v.rojo.senal > 0.0 and v.rojo.s - s < 70.0 and v.rojo.s > s:
		# Mira por encima de tu hombro, hacia el carro que hace luces.
		meta = Vector2(0.3, 0.35)
		meta_giro = 0.15
		motivo = true
	if not motivo:
		_proxima_mirada -= dt * (1.0 + 1.5 * miedo)
		if _proxima_mirada <= 0.0:
			var r := azar.randf()
			if r < 0.5:
				_meta = Vector2(azar.randf_range(-0.12, 0.12), azar.randf_range(-0.1, 0.1))
				_meta_giro = 0.0
			elif r < 0.72:
				_meta = Vector2(-0.9, azar.randf_range(-0.1, 0.2))
				_meta_giro = -0.55
			elif r < 0.94:
				_meta = Vector2(0.9, azar.randf_range(-0.1, 0.2))
				_meta_giro = 0.55
			else:
				_meta = Vector2(azar.randf_range(-0.3, 0.3), 0.8)
				_meta_giro = 0.0
			_proxima_mirada = azar.randf_range(2.0, 5.0)
			# Al cambiar de sitio la mirada suele venir con un parpadeo.
			if azar.randf() < 0.35:
				_parpadear()
		meta = _meta
		meta_giro = _meta_giro
	# Los ojos saltan rápido; la cara gira detrás.
	mirada = mirada.move_toward(meta, dt * 9.0)
	giro = move_toward(giro, meta_giro, dt * 2.4)


func _hablar(dt: float, v) -> void:
	var hablando: bool = v.emisor == "NIÑO" and v.duracion_texto > 0.3
	_habla = move_toward(_habla, 1.0 if hablando else 0.0, dt * 6.0)
	if _habla <= 0.0:
		boca = move_toward(boca, 0.0, dt * 8.0)
		return
	# Sílabas: dos ritmos que no coinciden y una pausa de vez en cuando.
	var t := _reloj
	var silabas := absf(sin(t * 17.0) * 0.65 + sin(t * 9.3 + 1.1) * 0.35)
	var pausa := smoothstep(-0.6, 0.2, sin(t * 2.1))
	boca = silabas * pausa * _habla
