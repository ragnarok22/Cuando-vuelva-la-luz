extends RefCounted
## Conductor de prueba. Solo usa lo que percibe un jugador: la calle, los
## coches y sus luces, los baches y charcos iluminados, las fachadas, el
## espejo, el cristal y los subtítulos. Nunca lee el resultado esperado de un
## momento. Pulsa teclas digitales, como con un teclado.
##
## perfil "prudente": esquiva, guarda distancia y responde a las señales.
## perfil "temerario": va a fondo por su carril, no esquiva ni frena.

const Trazado := preload("res://scripts/trazado.gd")

var perfil := "prudente"
## En la bifurcación final: "rojo" sigue al coche, "portal" toma el paso junto al portal.
var camino := "rojo"
var crucero := 13.2
## false: nunca pulsa L (para comprobar que las escobillas automáticas no cuentan).
var usa_limpiador := true
var _luces := 0.0
var _claxon := 0.0
var _toques := 0
var _ultimo_rojo := false
var _limpio := 0.0
var _quieto := 0.0
var _cine_visto := -1.0
var _esquina_vista := -1.0
var _recuerdo := false
var _vuelta := -1


func _init(p := "prudente", c := "rojo") -> void:
	perfil = p
	camino = c


func mandos(v, dt: float) -> Dictionary:
	var m := {
		"acelerar": 0.0,
		"frenar": 0.0,
		"girar": 0.0,
		"luces": false,
		"claxon": false,
		"limpiar": false,
		"espejo": false
	}
	var c = v.coche
	if v.vuelta != _vuelta:
		_vuelta = v.vuelta
		_cine_visto = -1.0
		_esquina_vista = -1.0
		_recuerdo = false
		_toques = 0
	_luces = maxf(0.0, _luces - dt)
	_claxon = maxf(0.0, _claxon - dt)
	_limpio = maxf(0.0, _limpio - dt)
	var carril: float = Trazado.CARRIL_CENTRO
	var meta := crucero
	if perfil == "temerario":
		return _conducir(v, m, carril, 16.0)
	# Baches a la vista: apartar las dos huellas del agujero, lejos del charco.
	for b in v.baches:
		var d: float = b.s - c.s
		if d > -3.0 and d < 48.0:
			var opciones := [b.x - 1.6, b.x + 1.6]
			var mejor: float = opciones[0]
			var distancia := -INF
			for x in opciones:
				var seco := 99.0
				for ch in v.charcos:
					if absf(ch.s - b.s) < 8.0:
						seco = minf(seco, absf(x - ch.x) - ch.rx)
				if seco > distancia:
					distancia = seco
					mejor = x
			carril = mejor
	# Agua del lado del mar: pegarse a los portales.
	for ch in v.charcos:
		var d: float = ch.s - c.s
		if d > -5.0 and d < 40.0 and ch.rx > 2.0:
			carril = Trazado.CARRIL_PORTAL
	# El coche rojo: distancia prudente y freno cuando enciende los pilotos.
	var r = v.rojo
	if r.activo:
		var hueco: float = r.s - c.s - r.largo
		# Cuenta tanto el carril al que va como el que ocupa ahora.
		if hueco > -1.0 and minf(absf(r.x - carril), absf(r.x - c.lateral())) < 2.2:
			var deseado: float = 6.0 + 1.7 * c.v
			meta = minf(meta, r.v + (hueco - deseado) * 0.45)
			if r.freno_luz > 0.5 and hueco < 22.0:
				meta = minf(meta, r.v - 1.0)
		# Señales de luces del rojo a la vista: responder con un cambio de luces.
		var parpadea: bool = r.senal > 0.0
		if parpadea and not _ultimo_rojo and hueco > 0.0 and hueco < 55.0:
			_pedir_luces(m)
		_ultimo_rojo = parpadea
	# La fachada del cine parpadea al fondo: hacerle luces una vez.
	if (
		v.cine.parpadeo > 0.5
		and not v.cine.abierto
		and v.cine.s - c.s < 170.0
		and v.cine.s - c.s > 20.0
		and _cine_visto < 0.0
	):
		_cine_visto = v.reloj
		_pedir_luces(m)
	# Cine iluminado en una calle a oscuras: entrar despacio por los portales.
	if v.cine.luz > 0.3 and v.cine.s - c.s > -4.0 and v.cine.s - c.s < 150.0:
		carril = Trazado.CARRIL_PORTAL
		if v.vuelta == 2 and not _recuerdo:
			meta = minf(meta, _parar_en(c, v.cine.s + 1.0))
		elif v.cine.s - c.s < 45.0:
			meta = minf(meta, 4.2)
	# Olas saltando el muro: bajar la velocidad.
	var ola_d: float = v.ola.s - c.s
	if ola_d > -2.0 and ola_d < 110.0 and v.ola.t < 0.5:
		meta = minf(meta, 6.4)
	# Cristal tapado por el agua: limpiar.
	if usa_limpiador and v.cristal_cubierto() > 0.25 and _limpio <= 0.0:
		m.limpiar = true
		_limpio = 1.2
	# El asiento de atrás vacío en el espejo: mirar y parar hasta que vuelva.
	if v.chico < 0.5:
		m.espejo = true
		meta = 0.0
	# La vieja esquina: saludar con el claxon al pasar.
	if v.lugares.has("esquina") and _esquina_vista < 0.0:
		var d: float = v.lugares.esquina - c.s
		if d < 30.0 and d > -4.0:
			_esquina_vista = v.reloj
			_pedir_claxon(m)
	# Bifurcación: elegir uno de los dos pasos alrededor de la isleta.
	for i in v.isletas:
		var d: float = i.s - c.s
		if d > -i.largo * 0.5 - 4.0 and d < i.largo * 0.5 + 60.0:
			carril = 6.0 if camino == "portal" else Trazado.CARRIL_CENTRO
			if camino == "portal":
				meta = minf(meta, 8.0)
	# Llegar a casa: parar frente a la puerta y dar dos piticos.
	if v.lugares.has("casa"):
		var d: float = v.lugares.casa - c.s
		if d < 160.0:
			carril = Trazado.CARRIL_PORTAL
			meta = minf(meta, _parar_en(c, v.lugares.casa))
			if c.v < 0.3 and absf(d) < 10.0:
				_quieto += dt
				if _quieto > 1.3 and _toques < 2 and _claxon <= 0.0:
					_toques += 1
					_pedir_claxon(m)
					_claxon = 0.45
	# Coches parados en el carril elegido: pasar por uno libre o frenar detrás.
	for o in v.otros:
		if not o.activo:
			continue
		var d: float = o.s - c.s
		if d > -6.0 and d < 75.0 and absf(o.x - carril) < 2.0 and o.v < 1.0:
			carril = _carril_libre(v, o)
			if absf(c.lateral() - o.x) < 2.0 and d > 0.0:
				meta = minf(meta, _parar_en(c, o.s - o.largo - 4.0) + 2.0)
	# Esperar a que termine un recuerdo cuando se está parado bajo el cine.
	if (
		v.vuelta == 2
		and not _recuerdo
		and v.cine.luz > 0.3
		and absf(v.cine.s + 1.0 - c.s) < 6.0
		and c.v < 0.5
	):
		_quieto += dt
		if _quieto < 1.6 or v.duracion_texto > 0.0:
			meta = 0.0
		else:
			_recuerdo = true
	elif not v.lugares.has("casa"):
		_quieto = 0.0
	return _conducir(v, m, carril, meta)


func _pedir_luces(m: Dictionary) -> void:
	if _luces <= 0.0:
		m.luces = true
		_luces = 0.6


func _pedir_claxon(m: Dictionary) -> void:
	m.claxon = true


func _parar_en(c, s_meta: float) -> float:
	var resto: float = s_meta - c.s
	if resto <= 0.4:
		return 0.0
	return minf(crucero, sqrt(2.0 * 2.2 * resto))


func _carril_libre(v, obstaculo) -> float:
	for x in [Trazado.CARRIL_CENTRO, Trazado.CARRIL_MAR, Trazado.CARRIL_PORTAL]:
		if absf(x - obstaculo.x) < 2.0:
			continue
		var libre := true
		for o in v.otros:
			if (
				o != obstaculo
				and o.activo
				and absf(o.x - x) < 2.0
				and absf(o.s - obstaculo.s) < 25.0
			):
				libre = false
		if libre:
			return x
	return Trazado.CARRIL_CENTRO


## Persecución pura hacia un punto adelantado del carril, con teclas digitales.
func _conducir(v, m: Dictionary, carril: float, meta: float) -> Dictionary:
	var c = v.coche
	var mira: float = 9.0 + c.v * 0.85
	var sp: float = c.s + mira
	var dx: float = Trazado.centro(sp) + carril - c.X
	var error := wrapf(atan2(dx, mira) - c.rumbo, -PI, PI)
	var distancia := sqrt(dx * dx + mira * mira)
	var ruedas := atan(2.0 * c.a.batalla * sin(error) / distancia)
	var deseado: float = clampf(ruedas / maxf(c.giro_disponible(), 0.001), -1.0, 1.0)
	var resto: float = deseado - c.volante
	if resto > 0.04:
		m.girar = 1.0
	elif resto < -0.04:
		m.girar = -1.0
	if c.v < meta - 0.3:
		m.acelerar = 1.0
	elif c.v > meta + 1.2 or meta <= 0.0:
		m.frenar = 1.0
	return m
