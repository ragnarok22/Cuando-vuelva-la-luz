extends RefCounted
## Contactos del Chevrolet con el muro, el bordillo y otros cuerpos.
## Sin restitución: el coche se separa, pierde velocidad y se alinea con la
## superficie, así que no rebota de forma continua.

const Trazado := preload("res://scripts/trazado.gd")
const Vehiculo := preload("res://scripts/vehiculo.gd")


## Resuelve muro y bordillo. Devuelve {} o {tipo, lado, fuerza, normal}.
static func limites(c: Vehiculo, dt: float) -> Dictionary:
	var minimo := INF
	var maximo := -INF
	for p in c.esquinas():
		var x := p.x - Trazado.centro(p.y)
		minimo = minf(minimo, x)
		maximo = maxf(maximo, x)
	var lado := 0
	var hundido := 0.0
	if minimo < Trazado.MURO:
		lado = -1
		hundido = Trazado.MURO - minimo
	elif maximo > Trazado.BORDILLO:
		lado = 1
		hundido = maximo - Trazado.BORDILLO
	if lado == 0:
		return {}
	c.X -= lado * hundido
	var tangente := Trazado.rumbo(c.s)
	var angulo := wrapf(c.curso - tangente, -PI, PI)
	# Velocidad hacia la superficie (positiva si se acerca).
	var normal := c.v * sin(angulo) * lado
	var golpe := maxf(0.0, normal)
	var tipo := "roce"
	if golpe >= c.a.choque_grave:
		tipo = "choque"
	elif golpe >= c.a.roce_maximo:
		tipo = "golpe"
	if normal > 0.0:
		# Conserva la componente tangencial y orienta el morro fuera de la superficie.
		c.v *= cos(angulo)
		c.curso = tangente
		var morro := wrapf(c.rumbo - tangente, -PI, PI)
		if morro * lado > 0.0:
			c.rumbo = tangente + morro * 0.35
	# Rozamiento mientras dura el contacto.
	c.v = maxf(0.0, c.v - (2.4 + 1.5 * golpe) * dt - golpe * 0.12)
	return {
		"tipo": tipo,
		"lado": lado,
		"fuerza": clampf(golpe / c.a.choque_grave, 0.15, 1.0),
		"contra": "muro" if lado < 0 else "bordillo"
	}


## Separación entre dos rectángulos orientados. Devuelve el vector mínimo que
## aleja a A de B, o Vector2.ZERO si no se tocan.
static func separacion(
	ca: Vector2, fa: Vector2, ea: Vector2, cb: Vector2, fb: Vector2, eb: Vector2
) -> Vector2:
	var ejes := [fa, Vector2(fa.y, -fa.x), fb, Vector2(fb.y, -fb.x)]
	var mejor := INF
	var eje_mejor := Vector2.ZERO
	var d := ca - cb
	for eje in ejes:
		var ra := _radio(eje, fa, ea)
		var rb := _radio(eje, fb, eb)
		var dist := d.dot(eje)
		var hueco := ra + rb - absf(dist)
		if hueco <= 0.0:
			return Vector2.ZERO
		if hueco < mejor:
			mejor = hueco
			eje_mejor = eje * (1.0 if dist >= 0.0 else -1.0)
	return eje_mejor * mejor


static func _radio(eje: Vector2, f: Vector2, e: Vector2) -> float:
	var r := Vector2(f.y, -f.x)
	return absf(eje.dot(f)) * e.x + absf(eje.dot(r)) * e.y


## Contacto con un cuerpo: {centro, adelante, medio(largo/2, ancho/2), velocidad(Vector2), movil}.
static func cuerpo(c: Vehiculo, o: Dictionary, dt: float) -> Dictionary:
	var medio := Vector2(c.a.largo * 0.5, c.a.ancho * 0.5)
	var mtv := separacion(c.posicion(), c.adelante(), medio, o.centro, o.adelante, o.medio)
	if mtv == Vector2.ZERO:
		return {}
	var n := mtv.normalized()
	var propio := Vector2(sin(c.curso), cos(c.curso)) * c.v
	var ajeno: Vector2 = o.get("velocidad", Vector2.ZERO)
	var acercamiento := -(propio - ajeno).dot(n)
	var reparto := 0.75 if o.get("movil", false) else 1.0
	c.X += mtv.x * reparto
	c.s += mtv.y * reparto
	var golpe := maxf(0.0, acercamiento)
	var tipo := "roce"
	if golpe >= c.a.choque_grave:
		tipo = "choque"
	elif golpe >= c.a.roce_maximo:
		tipo = "golpe"
	if acercamiento > 0.0:
		var resultado := propio + n * acercamiento
		c.v = maxf(0.0, resultado.dot(c.adelante()))
	c.v = maxf(0.0, c.v - (1.8 + golpe) * dt)
	var lado := signi(int(signf(-n.dot(c.derecha()))))
	return {
		"tipo": tipo,
		"lado": lado,
		"fuerza": clampf(golpe / c.a.choque_grave, 0.15, 1.0),
		"contra": o.get("id", "cuerpo"),
		"empuje": mtv * (1.0 - reparto),
		"acercamiento": golpe
	}
