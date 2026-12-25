extends RefCounted
## Chevrolet del 55. Modelo cinemático de bicicleta con dirección suavizada,
## pedales progresivos, tres marchas, resistencias y agarre limitado.
## Trabaja en el mundo (X, s) con rumbo propio: puede salirse de la línea ideal.

const Trazado := preload("res://scripts/trazado.gd")
const Ajustes := preload("res://scripts/ajustes_conduccion.gd")
const G := 9.81

var a: Ajustes

# Estado físico.
var X := 0.0
var s := 0.0
var rumbo := 0.0
## Dirección real del movimiento. Se separa del rumbo cuando falta agarre.
var curso := 0.0
var v := 0.0
## Posición normalizada del volante (−1 a 1). Es lo que se ve en la cabina.
var volante := 0.0
## Ángulo de las ruedas delanteras.
var ruedas := 0.0
var pedal := 0.0
var freno := 0.0
var marcha := 1
var cambio := 0.0
var rpm := 720.0
## Agarre relativo bajo las cuatro ruedas (1 = asfalto mojado normal).
var agarre := 1.0
## Agua bajo las ruedas izquierdas y derechas (0 a 1).
var agua_izq := 0.0
var agua_der := 0.0

# Lecturas para la cabina, el sonido y las pruebas.
var acel_long := 0.0
var acel_lat := 0.0
var tasa_giro := 0.0
var deslizamiento := 0.0
var carga := 0.0
var retenido := false


func _init(ajustes: Ajustes = null) -> void:
	a = ajustes if ajustes else load("res://datos/conduccion.tres")


func colocar(s0: float, x0: float, v0 := 0.0) -> void:
	s = s0
	X = Trazado.centro(s0) + x0
	rumbo = Trazado.rumbo(s0)
	curso = rumbo
	v = v0
	volante = 0.0
	ruedas = 0.0
	pedal = 0.0
	freno = 0.0
	marcha = _marcha_para(v0)
	cambio = 0.0
	acel_long = 0.0
	acel_lat = 0.0
	tasa_giro = 0.0
	deslizamiento = 0.0


func lateral() -> float:
	return X - Trazado.centro(s)


func relativo() -> float:
	return wrapf(rumbo - Trazado.rumbo(s), -PI, PI)


func posicion() -> Vector2:
	return Vector2(X, s)


func adelante() -> Vector2:
	return Vector2(sin(rumbo), cos(rumbo))


func derecha() -> Vector2:
	return Vector2(cos(rumbo), -sin(rumbo))


func kmh() -> float:
	return v * 3.6


## Rueda i: 0 delantera izquierda, 1 delantera derecha, 2 trasera izquierda, 3 trasera derecha.
func rueda(i: int) -> Vector2:
	var largo := a.batalla * (0.5 if i < 2 else -0.5)
	var lado := a.via * (-0.5 if i % 2 == 0 else 0.5)
	return posicion() + adelante() * largo + derecha() * lado


func esquinas() -> PackedVector2Array:
	var f := adelante() * (a.largo * 0.5)
	var r := derecha() * (a.ancho * 0.5)
	var c := posicion()
	return PackedVector2Array([c + f - r, c + f + r, c - f + r, c - f - r])


func giro_disponible() -> float:
	var q := v / a.giro_referencia
	return a.giro_maximo / (1.0 + q * q)


func _marcha_para(vel: float) -> int:
	if vel > a.cambio_arriba[1]:
		return 3
	if vel > a.cambio_arriba[0]:
		return 2
	return 1


## Un paso fijo. acelerar y frenar van de 0 a 1; girar de −1 (mar) a 1 (portales).
func paso(dt: float, acelerar: float, frenar: float, girar: float) -> void:
	_pedales(dt, clampf(acelerar, 0.0, 1.0), clampf(frenar, 0.0, 1.0))
	_direccion(dt, clampf(girar, -1.0, 1.0))
	var v0 := v
	var curso0 := curso
	_longitudinal(dt)
	_lateral(dt)
	X += v * sin(curso) * dt
	s += v * cos(curso) * dt
	acel_long = (v - v0) / dt
	acel_lat = v * wrapf(curso - curso0, -PI, PI) / dt


func _pedales(dt: float, acelerar: float, frenar: float) -> void:
	var tasa: float = a.subida_pedal if acelerar > pedal else a.bajada_pedal
	pedal = move_toward(pedal, acelerar, dt * tasa)
	tasa = a.subida_freno if frenar > freno else a.bajada_freno
	freno = move_toward(freno, frenar, dt * tasa)


func _direccion(dt: float, girar: float) -> void:
	if absf(girar) > 0.01:
		# Contravolante más rápido que el giro inicial.
		var tasa: float = a.giro_subida
		if signf(girar) != signf(volante) and absf(volante) > 0.02:
			tasa += a.giro_retorno
		volante = move_toward(volante, girar, dt * tasa)
	else:
		volante = move_toward(volante, 0.0, dt * a.giro_retorno)
	# La columna tiene holgura: las ruedas solo siguen cuando se supera.
	var mando := volante * giro_disponible()
	var objetivo := ruedas
	if mando > ruedas + a.holgura:
		objetivo = mando - a.holgura
	elif mando < ruedas - a.holgura:
		objetivo = mando + a.holgura
	if absf(volante) < 0.001 and absf(ruedas) < a.holgura * 2.0:
		objetivo = 0.0
	ruedas = lerpf(ruedas, objetivo, 1.0 - exp(-dt / a.retardo_ruedas))


func _longitudinal(dt: float) -> void:
	var mu: float = a.agarre_mojado * agarre
	# Cambios de marcha: subida con corte de empuje, bajada sin pausa.
	if cambio > 0.0:
		cambio = maxf(0.0, cambio - dt)
	elif marcha < 3 and v > a.cambio_arriba[marcha - 1] and pedal > 0.15:
		marcha += 1
		cambio = a.tiempo_cambio
	if marcha > 1 and v < a.cambio_arriba[marcha - 2] - 1.6:
		marcha -= 1
	var empuje := 0.0
	if cambio <= 0.0:
		var techo := clampf(v / a.velocidad_maxima, 0.0, 1.0)
		empuje = pedal * a.empuje[marcha - 1] * (1.0 - techo * techo * techo)
		empuje = minf(empuje, mu * G * 0.6)
	var resistencia := 0.0
	if v > 0.0:
		var retencion: float = (
			a.retencion * (1.0 - pedal) * (1.25 - 0.25 * marcha) * minf(1.0, v / 3.0)
		)
		resistencia = (
			a.rodadura + a.aire * v * v + retencion + (agua_izq + agua_der) * 0.5 * a.arrastre_agua
		)
	var frenada := freno * minf(a.freno_maximo, mu * G * 0.95)
	carga = clampf(empuje / maxf(0.01, a.empuje[0]), 0.0, 1.0)
	v += (empuje - resistencia - frenada) * dt
	# Sin marcha atrás: el freno o el rozamiento dejan el coche quieto.
	if v <= 0.0:
		v = 0.0
	retenido = v == 0.0 and freno > 0.3
	# Revoluciones para el sonido y la aguja de la cabina.
	var giro_motor: float = a.ralenti + v * a.relacion[marcha - 1]
	if cambio > 0.0:
		giro_motor = (
			lerpf(
				a.ralenti + v * a.relacion[marcha - 1],
				a.ralenti + v * a.relacion[marcha - 2],
				cambio / a.tiempo_cambio
			)
			* (1.0 - 0.15 * sin(PI * cambio / a.tiempo_cambio))
		)
	rpm = lerpf(
		rpm, maxf(a.ralenti + pedal * 260.0 * float(v < 1.0), giro_motor), 1.0 - exp(-dt * 9.0)
	)


func _lateral(dt: float) -> void:
	var mu: float = a.agarre_mojado * agarre
	var deseada := v * tan(ruedas) / a.batalla
	var maxima := mu * G / maxf(v, 1.0)
	tasa_giro = clampf(deseada, -maxima, maxima)
	# Las ruedas mojadas de un lado tiran del coche hacia ese lado.
	tasa_giro += (agua_der - agua_izq) * a.tiron_agua * v
	rumbo += tasa_giro * dt
	# La trayectoria sigue al chasis según el agarre disponible.
	var diferencia := wrapf(rumbo - curso, -PI, PI)
	var k: float = a.recuperacion * agarre * agarre
	var giro := diferencia * (1.0 - exp(-k * dt))
	var limite := mu * G / maxf(v, 0.5) * dt
	curso += clampf(giro, -limite, limite)
	deslizamiento = wrapf(rumbo - curso, -PI, PI)
	if v < 0.05:
		curso = rumbo


## Instantánea para los puntos de control.
func guardar() -> Dictionary:
	return {"X": X, "s": s, "rumbo": rumbo, "curso": curso, "v": v, "marcha": marcha}


func restaurar(d: Dictionary) -> void:
	X = d.X
	s = d.s
	rumbo = d.rumbo
	curso = d.curso
	v = d.v
	marcha = d.marcha
	volante = 0.0
	ruedas = 0.0
	pedal = 0.0
	freno = 0.0
	cambio = 0.0
	agua_izq = 0.0
	agua_der = 0.0
	agarre = 1.0
