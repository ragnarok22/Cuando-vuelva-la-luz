extends RefCounted
## Un coche ajeno con progreso, velocidad, carril y luces propios.
## El almendrón rojo usa esta clase; también los coches detenidos.
## No lee la entrada ni el reloj: recibe órdenes de los sucesos.

const Trazado := preload("res://scripts/trazado.gd")

var id := "rojo"
var modelo := "chevrolet"
var s := 0.0
var x := Trazado.CARRIL_CENTRO
var v := 0.0
var activo := false
## Velocidad que quiere llevar y aceleraciones disponibles.
var crucero := 0.0
var acel := 1.5
var decel := 2.0
var x_objetivo := Trazado.CARRIL_CENTRO
var lateral_v := 0.0
## Luces: pilotos (0..1), freno (0..1), destellos de emergencia o señal.
var pilotos := 1.0
var freno_luz := 0.0
var senal := 0.0
var senal_ritmo := 0.0
var intermitente := 0
var largo := 4.97
var ancho := 1.88
## Frenada programada: tiempo restante y velocidad a la que baja.
var frenada := 0.0
var frenada_v := 0.0
var frenada_decel := 4.5
## Distancia mínima que respeta con quien vaya delante en su carril.
var prudencia := 9.0
var _reloj := 0.0


func colocar(s0: float, x0: float, v0: float, crucero0 := -1.0) -> void:
	s = s0
	x = x0
	x_objetivo = x0
	v = v0
	crucero = v0 if crucero0 < 0.0 else crucero0
	activo = true
	frenada = 0.0
	senal = 0.0
	intermitente = 0
	lateral_v = 0.0


func estacionar(s0: float, x0: float) -> void:
	colocar(s0, x0, 0.0, 0.0)
	pilotos = 0.25


func frenar(hasta: float, duracion: float, fuerza := 4.5) -> void:
	frenada = duracion
	frenada_v = hasta
	frenada_decel = fuerza


func cambiar_carril(destino: float) -> void:
	x_objetivo = destino
	intermitente = int(signf(destino - x))


func senalar(duracion: float, ritmo := 2.6) -> void:
	senal = duracion
	senal_ritmo = ritmo


func rumbo() -> float:
	return Trazado.rumbo(s) + atan2(lateral_v, maxf(v, 0.8))


func centro() -> Vector2:
	return Vector2(Trazado.centro(s) + x, s)


func adelante() -> Vector2:
	var r := rumbo()
	return Vector2(sin(r), cos(r))


func velocidad() -> Vector2:
	return adelante() * v


func cuerpo() -> Dictionary:
	return {
		"centro": centro(),
		"adelante": adelante(),
		"medio": Vector2(largo * 0.5, ancho * 0.5),
		"velocidad": velocidad(),
		"movil": v > 0.1 or crucero > 0.0,
		"id": id
	}


## Encendido de los pilotos traseros (0..1) en este instante.
func luz_trasera() -> float:
	var parpadeo := 0.0
	if senal > 0.0:
		parpadeo = float(fmod(_reloj * senal_ritmo, 1.0) < 0.5)
	return clampf(maxf(pilotos * 0.32 + freno_luz * 0.68, parpadeo), 0.0, 1.0)


## delante: {s, x, v} del cuerpo más cercano por delante en su carril (o {}).
func paso(dt: float, delante: Dictionary) -> void:
	_reloj += dt
	senal = maxf(0.0, senal - dt)
	if not activo:
		return
	var objetivo := crucero
	var fuerza := decel
	if frenada > 0.0:
		frenada -= dt
		objetivo = minf(objetivo, frenada_v)
		fuerza = frenada_decel
	if not delante.is_empty():
		var hueco: float = delante.s - s - largo
		if hueco < prudencia * 2.5:
			# Se acomoda a la velocidad de quien va delante.
			var permitido: float = maxf(0.0, delante.v + (hueco - prudencia) * 0.45)
			if permitido < objetivo:
				objetivo = permitido
				fuerza = maxf(fuerza, 4.0 if hueco < prudencia else 2.6)
	var antes := v
	if v < objetivo:
		v = move_toward(v, objetivo, acel * dt)
	else:
		v = move_toward(v, objetivo, fuerza * dt)
	var desacelera := (antes - v) / dt
	var meta_freno := 1.0 if desacelera > 0.9 or (v < 0.15 and crucero > 0.0) else 0.0
	freno_luz = move_toward(freno_luz, meta_freno, dt * (14.0 if meta_freno > freno_luz else 5.0))
	# Cambio de carril suave, solo en marcha.
	var resto := x_objetivo - x
	var deseo := clampf(resto * 0.9, -1.4, 1.4) * minf(1.0, v / 3.0)
	lateral_v = move_toward(lateral_v, deseo, dt * 1.6)
	x += lateral_v * dt
	if absf(resto) < 0.08:
		intermitente = 0
	s += v * dt


func guardar() -> Dictionary:
	return {
		"s": s,
		"x": x,
		"v": v,
		"activo": activo,
		"crucero": crucero,
		"x_objetivo": x_objetivo,
		"pilotos": pilotos,
		"acel": acel,
		"decel": decel,
		"prudencia": prudencia,
		"id": id,
		"modelo": modelo,
		"largo": largo,
		"ancho": ancho,
		"senal": senal,
		"senal_ritmo": senal_ritmo
	}


func restaurar(d: Dictionary) -> void:
	id = d.id
	modelo = d.modelo
	largo = d.largo
	ancho = d.ancho
	s = d.s
	x = d.x
	v = d.v
	activo = d.activo
	crucero = d.crucero
	x_objetivo = d.x_objetivo
	pilotos = d.pilotos
	acel = d.acel
	decel = d.decel
	prudencia = d.prudencia
	frenada = 0.0
	senal = d.senal
	senal_ritmo = d.senal_ritmo
	intermitente = 0
	lateral_v = 0.0
	freno_luz = 0.0
