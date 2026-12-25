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
## Cabeceo voluntario: positivo al bajar el mentón.
var asiente := 0.0
## Mirada de los ojos, de −1 a 1 en cada eje. (0, 0) es mirar al espejo, a ti.
var mirada := Vector2.ZERO
## 0 abierto, 1 cerrado.
var parpado := 0.0
## −1 a 1: fase de la respiración.
var respira := 0.0
var boca := 0.0
var redondea := 0.0
var cejas := 0.0
var miedo := 0.0

var _cuerpo_v := Vector2.ZERO
var _cabeza_v := Vector2.ZERO
var _inclina_v := 0.0
var _cerca_v := 0.0
var _giro_v := 0.0
var _asiente_v := 0.0
var _fase := 0.0
var _proximo_parpadeo := 2.0
var _en_parpadeo := -1.0
var _repite := false
var _proxima_mirada := 2.5
var _meta := Vector2.ZERO
var _meta_giro := 0.0
var _detalle := Vector2.ZERO
var _fijacion := 0.0
var _contacto := 0.0
var _escucha := 0.0
var _susto := 0.0
var _frase := ""
var _gestos := PackedVector2Array()
var _duracion := 0.0
var _voz := 0.0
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
	asiente = 0.0
	mirada = Vector2.ZERO
	parpado = 0.0
	respira = 0.0
	boca = 0.0
	redondea = 0.0
	cejas = 0.0
	miedo = 0.0
	_cuerpo_v = Vector2.ZERO
	_cabeza_v = Vector2.ZERO
	_inclina_v = 0.0
	_cerca_v = 0.0
	_giro_v = 0.0
	_asiente_v = 0.0
	_fase = azar.randf() * TAU
	_proximo_parpadeo = azar.randf_range(1.2, 3.0)
	_en_parpadeo = -1.0
	_repite = false
	_proxima_mirada = azar.randf_range(1.4, 2.6)
	_meta = Vector2.ZERO
	_meta_giro = 0.0
	_detalle = Vector2.ZERO
	_fijacion = 0.4
	_contacto = 0.0
	_escucha = 0.0
	_susto = 0.0
	_frase = ""
	_gestos.clear()
	_voz = 0.0
	_duracion = 0.0
	_reloj = 0.0
	for i in _inquieto.size():
		_inquieto[i] = azar.randf() * TAU


## v: el viaje. eventos: sus salidas de este paso. golpes: sus impulsos.
func paso(dt: float, v, eventos: Array, golpes: Array) -> void:
	_reloj += dt
	_contacto = _contacto + dt if v.mirando else 0.0
	_escucha = maxf(0.0, _escucha - dt)
	_susto = maxf(0.0, _susto - dt * 0.95)
	miedo = move_toward(miedo, 1.0 - v.corriente, dt * 0.8)
	for g in golpes:
		var f: float = g.fuerza
		_cuerpo_v.y -= 55.0 * f
		_cabeza_v.y -= 30.0 * f
		_inclina_v += 0.5 * f * float(g.lado)
		if f > 0.3 and azar.randf() < 0.6:
			_parpadear()
	for e in eventos:
		match e.nombre:
			"radio":
				_escucha = 2.5
			"bocina":
				_sobresalto(0.65)
			"ola":
				_sobresalto(0.7)
			"golpe", "choque":
				_sobresalto(1.0)
			"frenazo":
				_cerca_v += 0.25
			"apagon":
				_susto = 0.8
				_proxima_mirada = minf(_proxima_mirada, 0.2)
	_respirar(dt)
	_hablar(dt, v)
	_mirar(dt, v)
	_parpados(dt)
	_inercia(dt, v.coche)


## Resortes amortiguados: el cuerpo se mueve con la inercia y la cabeza llega tarde.
func _inercia(dt: float, c) -> void:
	var lateral: float = clampf(c.acel_lat, -5.0, 5.0)
	var longitudinal: float = clampf(c.acel_long, -7.0, 4.0)
	# En una curva a la derecha el cuerpo se va a la izquierda del carro, que en
	# el retrovisor también queda a la izquierda. Al frenar se acerca al espejo.
	var meta_cuerpo := Vector2(-lateral * 1.1, -longitudinal * 0.35 + miedo * 1.6)
	var meta_cerca := -longitudinal * 0.006 - _susto * 0.042
	var meta_inclina := -lateral * 0.02
	# Se acomoda en el asiento: derivas lentas que no se repiten igual.
	var t := _reloj
	var deriva := Vector2(
		sin(t * 0.37 + _inquieto[0]) * 1.1 + sin(t * 0.83 + _inquieto[1]) * 0.45,
		sin(t * 0.51 + _inquieto[2]) * 0.5
	)
	meta_cuerpo += deriva * (1.25 + miedo)
	meta_cuerpo.x += 2.4 * giro
	meta_inclina += sin(t * 0.49 + _inquieto[3]) * 0.041 + sin(t * 0.83 + _inquieto[4]) * 0.021
	# Al reconocer al conductor se endereza y se acerca un poco para verlo.
	var atento := smoothstep(0.06, 0.48, _contacto)
	meta_cerca += atento * (0.048 - 0.022 * smoothstep(1.1, 2.8, _contacto))
	meta_inclina += atento * 0.055 + giro * 0.065 - asiente * 0.046
	_cuerpo_v += ((meta_cuerpo - cuerpo) * 38.0 - _cuerpo_v * 7.5) * dt
	cuerpo += _cuerpo_v * dt
	# La cabeza sigue al cuerpo con algo de retraso y se balancea un poco.
	var arrastre := (cuerpo - meta_cuerpo) * 0.45 + Vector2(giro * 3.0, asiente * 2.5)
	_cabeza_v += ((arrastre - cabeza) * 26.0 - _cabeza_v * 4.2) * dt
	cabeza += _cabeza_v * dt
	_inclina_v += ((meta_inclina - inclina) * 22.0 - _inclina_v * 4.0) * dt
	inclina += _inclina_v * dt
	_cerca_v += ((meta_cerca - cerca) * 30.0 - _cerca_v * 7.0) * dt
	cerca += _cerca_v * dt
	cuerpo = cuerpo.clamp(Vector2(-6, -7), Vector2(6, 6))
	cabeza = cabeza.clamp(Vector2(-4, -5), Vector2(4, 4))
	inclina = clampf(inclina, -0.135, 0.16)
	cerca = clampf(cerca, -0.045, 0.075)


func _sobresalto(f: float) -> void:
	_susto = maxf(_susto, f)
	_cuerpo_v.y -= 40.0 * f
	_cabeza_v += Vector2(azar.randf_range(-12.0, 12.0), -25.0) * f
	_meta = Vector2(azar.randf_range(-0.2, 0.2), -0.1)
	_meta_giro = 0.0
	_proxima_mirada = 1.2
	_parpadear()


func _respirar(dt: float) -> void:
	_fase += dt * TAU * (0.27 + 0.18 * miedo + 0.028 * sin(_reloj * 0.87))
	# La inspiración es más corta que la espiración.
	respira = sin(_fase + 0.24 * sin(_fase)) * (1.0 + 0.35 * miedo)


func _parpadear() -> void:
	if _en_parpadeo < 0.0:
		_en_parpadeo = 0.0


func _parpados(dt: float) -> void:
	if _en_parpadeo >= 0.0:
		_en_parpadeo += dt
		# Cierre rápido, unos instantes de contacto y reapertura más lenta.
		var t := _en_parpadeo
		parpado = smoothstep(0.0, 0.082, t) * (1.0 - smoothstep(0.115, 0.26, t))
		if t >= 0.26:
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
	elif _escucha > 0.0 and _escucha < 1.95 and _susto <= 0.0:
		# Al oír la voz de papá busca la radio, luego vuelve al espejo.
		meta = Vector2(0.48, 0.86) if _escucha > 0.85 else Vector2.ZERO
		meta_giro = meta.x * 0.8
		motivo = true
	elif _voz < _duracion:
		meta = Vector2.ZERO
		meta_giro = 0.0
		motivo = true
	if not motivo:
		_proxima_mirada -= dt * (1.0 + 1.5 * miedo)
		if _proxima_mirada <= 0.0:
			var r := azar.randf()
			if r < 0.3:
				_meta = Vector2(azar.randf_range(-0.12, 0.12), azar.randf_range(-0.1, 0.1))
				_meta_giro = 0.0
			elif r < 0.84:
				var lado := -1.0 if r < 0.57 else 1.0
				_meta = Vector2(lado * 0.9, azar.randf_range(-0.38, 0.25))
				_meta_giro = lado * azar.randf_range(0.48, 0.77)
			else:
				_meta = Vector2(azar.randf_range(-0.3, 0.3), 0.8)
				_meta_giro = 0.0
			_proxima_mirada = azar.randf_range(1.55, 3.6)
			# Al cambiar de sitio la mirada suele venir con un parpadeo.
			if azar.randf() < 0.35:
				_parpadear()
		meta = _meta
		meta_giro = _meta_giro
	# Pequeñas fijaciones dentro del mismo punto de interés, incluso al mirarnos.
	_fijacion -= dt
	if _fijacion <= 0.0:
		_detalle = Vector2(azar.randf_range(-1.0, 1.0), azar.randf_range(-0.8, 0.8))
		_fijacion = azar.randf_range(0.4, 1.45)
	var objetivo := meta + _detalle * (0.07 if v.mirando else 0.16)
	mirada = mirada.lerp(objetivo.limit_length(), 1.0 - exp(-dt * 26.0))
	# Los ojos llegan primero. El cuello acelera y frena sin saltar de pose.
	var reconoce := smoothstep(0.0, 0.18, _contacto) * (1.0 - smoothstep(0.32, 1.2, _contacto))
	var habla := _voz < _duracion
	var enfasis := sin(_voz * 6.2) * 0.13 + boca * 0.1 if habla else 0.0
	var cabeceo := meta.y * 0.92 + _detalle.y * 0.14 + enfasis
	cabeceo += sin(_reloj * 1.2 + _inquieto[2]) * 0.12 - reconoce * 0.36 + _susto * 0.45
	meta_giro += _detalle.x * 0.09 + sin(_reloj * 0.8 + _inquieto[0]) * 0.065
	_giro_v += ((meta_giro - giro) * 95.0 - _giro_v * 16.5) * dt
	_asiente_v += ((cabeceo - asiente) * 88.0 - _asiente_v * 15.0) * dt
	giro += _giro_v * dt
	asiente += _asiente_v * dt
	var expresion := reconoce * 0.68 + miedo * 0.78 + _susto * 1.6 + enfasis * 1.9
	cejas = lerpf(cejas, clampf(expresion, -0.25, 1.0), 1.0 - exp(-dt * 9.0))


func _hablar(dt: float, v) -> void:
	var frase: String = v.narracion if v.emisor == "NIÑO" and v.duracion_texto > 0.0 else ""
	if frase != _frase:
		_frase = frase
		_articular(frase)
		_voz = 0.0
		_duracion = minf(v.duracion_texto - 0.18, _gestos.size() * 0.105)
	_voz += dt
	var gesto := Vector2.ZERO
	if _voz < _duracion and not _frase.is_empty():
		var indice := _voz / _duracion * (_gestos.size() - 1)
		var i := int(indice)
		gesto = _gestos[i].lerp(_gestos[i + 1], smoothstep(0.0, 1.0, indice - i))
	boca = lerpf(boca, gesto.x, 1.0 - exp(-dt * 32.0))
	redondea = lerpf(redondea, gesto.y, 1.0 - exp(-dt * 24.0))


## El niño solo tiene subtítulos. Cada vocal marca una apertura y una forma
## de los labios; las bilabiales los juntan y la puntuación deja una pausa.
func _articular(texto: String) -> void:
	_gestos = PackedVector2Array([Vector2.ZERO])
	for letra in texto.to_lower():
		match letra:
			"a", "á":
				_gestos.append(Vector2(1.0, 0.0))
			"e", "é":
				_gestos.append(Vector2(0.58, -0.45))
			"i", "í":
				_gestos.append(Vector2(0.34, -0.8))
			"o", "ó":
				_gestos.append(Vector2(0.8, 0.82))
			"u", "ú":
				_gestos.append(Vector2(0.46, 1.0))
			"m", "b", "p":
				_gestos.append(Vector2.ZERO)
			".", ",", "…", "!", "?":
				_gestos.append(Vector2.ZERO)
				_gestos.append(Vector2.ZERO)
			_:
				_gestos.append(Vector2(0.15, 0.0))
	_gestos.append(Vector2.ZERO)
