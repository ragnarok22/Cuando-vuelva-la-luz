extends SceneTree
## Pruebas deterministas de la conducción, los choques y las dos rutas.
## godot --headless --path . --script res://pruebas/ruta.gd

const Viaje := preload("res://scripts/viaje.gd")
const Vehiculo := preload("res://scripts/vehiculo.gd")
const Trazado := preload("res://scripts/trazado.gd")
const Piloto := preload("res://pruebas/piloto.gd")
const Nino := preload("res://scripts/nino.gd")
const DT := 1.0 / 60.0

var fallos := 0
var pruebas := 0


func comprobar(ok: bool, detalle: String) -> void:
	pruebas += 1
	if not ok:
		fallos += 1
		printerr("FALLO ", detalle)


func mandos(acelerar := 0.0, frenar := 0.0, girar := 0.0) -> Dictionary:
	return {
		"acelerar": acelerar,
		"frenar": frenar,
		"girar": girar,
		"luces": false,
		"claxon": false,
		"limpiar": false,
		"espejo": false
	}


func nuevo(corta := true) -> Viaje:
	var v := Viaje.new()
	v.iniciar(corta)
	v.salidas.clear()
	return v


func correr(v: Viaje, segundos: float, m: Dictionary) -> void:
	for i in int(round(segundos / DT)):
		v.paso(DT, m)


## Carro suelto en línea recta, sin calle ni choques.
## Se construye igual que en el juego: sin argumentos lee datos/conduccion.tres.
func carro() -> Vehiculo:
	var c := Vehiculo.new()
	c.colocar(0.0, 0.0, 0.0)
	return c


func probar_vehiculo() -> void:
	var c := carro()
	comprobar(
		c.a.resource_path == "res://datos/conduccion.tres", "los parámetros salen del recurso"
	)
	comprobar(
		nuevo().coche.a.resource_path == "res://datos/conduccion.tres",
		"el viaje usa el mismo recurso"
	)
	var t := 0.0
	while c.kmh() < 40.0 and t < 20.0:
		c.paso(DT, 1.0, 0.0, 0.0)
		t += DT
	comprobar(t >= 6.0 and t <= 8.0, "0-40 km/h en 6-8 s (%.2f s)" % t)
	for i in 60 * 40:
		c.paso(DT, 1.0, 0.0, 0.0)
	comprobar(c.kmh() >= 60.0 and c.kmh() <= 65.0, "velocidad máxima 60-65 km/h (%.1f)" % c.kmh())
	# Frenada en mojado desde 40 km/h.
	c = carro()
	c.v = 40.0 / 3.6
	c.marcha = 2
	var s0 := c.s
	t = 0.0
	var pico := 0.0
	while c.v > 0.0 and t < 10.0:
		var v0 := c.v
		c.paso(DT, 0.0, 1.0, 0.0)
		pico = maxf(pico, (v0 - c.v) / DT)
		t += DT
	var d := c.s - s0
	comprobar(d >= 9.0 and d <= 13.0, "frena de 40 km/h en 9-13 m (%.2f m)" % d)
	comprobar(pico >= 5.0 and pico <= 7.0, "deceleración en mojado 5-7 m/s² (%.2f)" % pico)
	var parado := c.s
	for i in 180:
		c.paso(DT, 0.0, 1.0, 0.0)
	comprobar(
		c.v == 0.0 and absf(c.s - parado) < 1e-6, "S mantiene el carro parado sin marcha atrás"
	)
	# Girar parado no mueve el carro; las ruedas sí giran.
	c = carro()
	var quieto := [c.s, c.X, c.rumbo]
	for i in 300:
		c.paso(DT, 0.0, 0.0, 1.0)
	comprobar([c.s, c.X, c.rumbo] == quieto, "girar parado no mueve el carro")
	comprobar(c.ruedas > 0.3, "girar parado sí gira las ruedas")
	# La dirección vuelve sola y pierde sensibilidad con la velocidad.
	for i in 120:
		c.paso(DT, 0.0, 0.0, 0.0)
	comprobar(absf(c.volante) < 0.02, "el volante vuelve al centro al soltar")
	c.v = 4.0
	var lento := c.giro_disponible()
	c.v = 16.0
	comprobar(c.giro_disponible() < lento * 0.4, "menos sensibilidad a velocidad")
	# Una corrección corta de teclado gira poco: no hay saltos laterales.
	c = carro()
	c.v = 13.0
	c.marcha = 2
	var x0 := c.X
	for i in 9:
		c.paso(DT, 0.4, 0.0, 1.0)
	for i in 60:
		c.paso(DT, 0.4, 0.0, 0.0)
	var desvio := c.X - x0
	comprobar(desvio > 0.05 and desvio < 1.2, "toque corto: corrección suave (%.2f m)" % desvio)
	# Al soltar W el carro rueda y se va deteniendo.
	c = carro()
	c.v = 50.0 / 3.6
	c.marcha = 3
	c.paso(DT, 0.0, 0.0, 0.0)
	var v1 := c.v
	for i in 60:
		c.paso(DT, 0.0, 0.0, 0.0)
	comprobar(
		c.v < v1 and c.v > v1 * 0.85, "soltar W decelera poco a poco (%.1f km/h tras 1 s)" % c.kmh()
	)
	for i in 60 * 60:
		c.paso(DT, 0.0, 0.0, 0.0)
	comprobar(c.v == 0.0, "rodando sin gas termina parado")


## Con los ojos cerrados: arrancar, frenar fuerte y pisar un charco suenan distinto.
func probar_frenazo() -> void:
	var nombres := {}
	for accion in ["frena", "rueda"]:
		var v := nuevo()
		v.rojo.colocar(300.0, Trazado.CARRIL_CENTRO, 10.8, 10.8)
		v.momentos.ambiente.rojo_sale = true
		v.coche.v = 11.0
		v.coche.marcha = 2
		var oidos := []
		for i in 150:
			v.paso(DT, mandos(0.0, 1.0 if accion == "frena" else 0.0))
			for s in v.salidas:
				oidos.append(s.nombre)
			v.salidas.clear()
		nombres[accion] = oidos
	comprobar(
		nombres.frena.count("frenazo") == 1,
		"frenar fuerte suena una vez (%d)" % nombres.frena.count("frenazo")
	)
	comprobar(not nombres.rueda.has("frenazo"), "soltar el gas no suena a frenazo")


func probar_reposo() -> void:
	var v := nuevo()
	var s0: float = v.coche.s
	var x0: float = v.coche.X
	correr(v, 10.0, mandos())
	comprobar(
		v.coche.s == s0 and v.coche.X == x0 and v.coche.v == 0.0,
		"10 s sin tocar nada: el carro no se mueve"
	)
	comprobar(v.estado == Viaje.Estado.RUTA and v.errores == 0, "parado no se castiga")
	comprobar(v.ayuda.contains("W"), "pista discreta para arrancar")
	var hay_motor := false
	var v2 := Viaje.new()
	v2.iniciar(true)
	for s in v2.salidas:
		hay_motor = hay_motor or s.nombre == "motor"
	comprobar(hay_motor, "arranque del motor al entrar")


func probar_solo_w() -> void:
	var v := nuevo()
	var choques := 0
	var t := 0.0
	while t < 150.0 and v.estado != Viaje.Estado.FIN:
		v.paso(DT, mandos(1.0))
		for s in v.salidas:
			if s.nombre in ["choque", "golpe", "roce"]:
				choques += 1
		v.salidas.clear()
		t += DT
	comprobar(v.estado != Viaje.Estado.FIN, "solo W no termina el juego")
	comprobar(choques > 0, "la curva exige corregir: solo W acaba contra el muro o el bordillo")
	comprobar(
		v.vuelta == 0 and v.errores > 0,
		"solo W se queda en la primera vuelta y repite (%d)" % v.errores
	)


func probar_continuidad() -> void:
	# Sin saltos: cada paso avanza como mucho lo que permite la velocidad.
	var v := nuevo()
	var p := Piloto.new("prudente")
	var peor := 0.0
	var anterior: Vector2 = v.coche.posicion()
	for i in 60 * 40:
		var estado_previo := v.estado
		v.paso(DT, p.mandos(v, DT))
		v.salidas.clear()
		var ahora: Vector2 = v.coche.posicion()
		if estado_previo == Viaje.Estado.RUTA and v.estado == Viaje.Estado.RUTA:
			peor = maxf(peor, ahora.distance_to(anterior) - v.coche.v * DT)
		anterior = ahora
	comprobar(peor < 0.05, "sin desplazamientos laterales bruscos (%.3f m)" % peor)


## El mismo bache con la misma semilla: frenar, acelerar o cambiar de carril.
func pasar_bache(semilla: int, accion: String) -> Dictionary:
	var v := Viaje.new()
	v.iniciar(true, semilla)
	var b: Dictionary = v.baches[0]
	var ch: Dictionary = v.charcos[0]
	# El rojo ya se fue: aquí solo cuenta el bache.
	v.rojo.colocar(b.s + 90.0, Trazado.CARRIL_CENTRO, 10.8, 10.8)
	v.momentos.ambiente.rojo_sale = true
	var carril: float = b.x + 0.75 * signf(b.x - Trazado.CARRIL_CENTRO)
	if accion == "esquiva":
		carril = b.x + 1.9 * signf(b.x - ch.x)
	v.coche.colocar(b.s - 28.0, carril, 9.0)
	v.coche.marcha = 2
	var golpes := []
	var impulsos := 0.0
	while v.coche.s < b.s + 8.0 and v.reloj < 30.0:
		var m := mandos()
		# Mantener la huella con precisión: corrección proporcional analógica.
		var c = v.coche
		var error_rumbo: float = c.rumbo - Trazado.rumbo(c.s)
		m.girar = clampf(1.2 * (carril - c.lateral()) - 9.0 * error_rumbo, -1.0, 1.0)
		if accion == "frena" and v.coche.s > b.s - 18.0:
			# Frena y pasa despacio, con un poco de gas para no quedarse.
			m.frenar = 1.0 if v.coche.v > 3.8 else 0.0
			m.acelerar = 0.45 if v.coche.v < 3.0 else 0.0
		elif accion != "frena":
			m.acelerar = 1.0
		v.paso(DT, m)
		for s in v.salidas:
			if s.nombre == "bache":
				golpes.append(s)
		for imp in v.impulsos:
			impulsos += absf(imp.fuerza)
		v.salidas.clear()
		v.impulsos.clear()
	var fuerza := 0.0
	for g in golpes:
		fuerza = maxf(fuerza, g.fuerza)
	return {
		"golpes": golpes.size(),
		"fuerza": fuerza,
		"impulsos": impulsos,
		"lado": golpes[0].lado if golpes.size() > 0 else 0.0,
		"historial": v.momentos.historial,
		"b": b
	}


func probar_bache() -> void:
	for semilla in [20260237, 7]:
		var frena := pasar_bache(semilla, "frena")
		var acelera := pasar_bache(semilla, "acelera")
		var esquiva := pasar_bache(semilla, "esquiva")
		print(
			(
				"  bache %d: frena %s · acelera %s · esquiva %s"
				% [
					semilla,
					[frena.golpes, snappedf(frena.fuerza, 0.01)],
					[acelera.golpes, snappedf(acelera.fuerza, 0.01)],
					[esquiva.golpes, esquiva.impulsos]
				]
			)
		)
		comprobar(frena.golpes > 0 and acelera.golpes > 0, "pisar el bache suena (%d)" % semilla)
		comprobar(
			acelera.fuerza > frena.fuerza * 1.6,
			"a más velocidad, golpe más fuerte (%.2f vs %.2f)" % [acelera.fuerza, frena.fuerza]
		)
		comprobar(acelera.impulsos > frena.impulsos, "la sacudida crece con la velocidad")
		comprobar(
			esquiva.golpes == 0 and esquiva.impulsos == 0.0,
			"esquivar: ni sonido ni sacudida (%d)" % semilla
		)
		# El carro va por fuera del bache: lo pisan las ruedas del lado interior.
		var lado_rueda: float = -signf(acelera.b.x - Trazado.CARRIL_CENTRO)
		comprobar(signf(acelera.lado) == lado_rueda, "el golpe llega del lado de la rueda que pisa")
		var bien := false
		for h in esquiva.historial:
			bien = bien or (h.id == "bache" and h.resultado == "bien")
		comprobar(bien, "esquivar resuelve el momento")


func probar_choques() -> void:
	# Roce lento contra el muro: cuesta velocidad, un solo aviso por contacto.
	var v := nuevo()
	v.coche.colocar(20.0, Trazado.MURO + 1.6, 5.0)
	v.coche.rumbo = Trazado.rumbo(20.0) - 0.18
	v.coche.curso = v.coche.rumbo
	var avisos := 0
	var v_antes: float = v.coche.v
	for i in 90:
		v.paso(DT, mandos(0.3))
		for s in v.salidas:
			if s.nombre in ["roce", "golpe"]:
				avisos += 1
		v.salidas.clear()
	comprobar(avisos == 1, "un roce largo avisa una sola vez (%d)" % avisos)
	comprobar(v.coche.v < v_antes, "el roce cuesta velocidad")
	comprobar(v.estado == Viaje.Estado.RUTA and v.errores == 0, "un roce no reinicia")
	comprobar(v.coche.lateral() > Trazado.MURO + v.coche.a.ancho * 0.45, "no atraviesa el muro")
	# No queda pegado: soltar el volante y seguir.
	for i in 180:
		v.paso(DT, mandos(0.5, 0.0, 0.4))
		v.salidas.clear()
	comprobar(
		v.coche.v > 2.0 and v.coche.lateral() > Trazado.MURO + 1.2,
		"sale del roce sin quedar atrapado"
	)
	# Choque frontal fuerte: vuelve a un punto seguro.
	v = nuevo()
	v.coche.colocar(14.0, 2.0, 15.0)
	v.coche.rumbo = Trazado.rumbo(14.0) - 0.95
	v.coche.curso = v.coche.rumbo
	var choque := false
	for i in 120:
		v.paso(DT, mandos(1.0))
		for s in v.salidas:
			choque = choque or s.nombre == "choque"
		v.salidas.clear()
		if v.estado == Viaje.Estado.RECUPERA:
			break
	comprobar(
		choque and v.estado == Viaje.Estado.RECUPERA and v.errores == 1,
		"choque grave: recuperación"
	)
	correr(v, Viaje.RECUPERACION + 0.1, mandos())
	comprobar(v.estado == Viaje.Estado.RUTA, "vuelve a la ruta")
	var x: float = v.coche.lateral()
	comprobar(x > Trazado.MURO + 1.5 and x < Trazado.BORDILLO - 1.5, "reaparece en un punto seguro")
	var p := Piloto.new("prudente")
	var errores: int = v.errores
	for i in 60 * 6:
		v.paso(DT, p.mandos(v, DT))
		v.salidas.clear()
	comprobar(v.errores == errores, "tras reaparecer se puede seguir sin volver a chocar")
	# Contra el carro rojo detenido.
	v = nuevo()
	v.rojo.colocar(v.coche.s + 14.0, v.coche.lateral(), 0.0, 0.0)
	v.momentos.ambiente.rojo_sale = true
	v.rojo.crucero = 0.0
	v.coche.v = 9.0
	var toque := ""
	for i in 120:
		v.paso(DT, mandos(1.0))
		for s in v.salidas:
			if s.nombre in ["choque", "golpe", "roce"] and toque == "":
				toque = s.nombre
		v.salidas.clear()
	comprobar(toque != "", "alcanzar al rojo detenido es un contacto")
	comprobar(v.coche.s < v.rojo.s + 0.5, "los carros no se atraviesan")


func probar_cabeza() -> void:
	# La simulación no conoce la cabeza: mirar no cambia nada. La prueba de
	# integración verifica además que los faros siguen al carro.
	var a := nuevo()
	var b := nuevo()
	var pa := Piloto.new("prudente")
	var pb := Piloto.new("prudente")
	for i in 60 * 20:
		var m := pa.mandos(a, DT)
		var n := pb.mandos(b, DT)
		n["vista"] = Vector2(1.0, -0.4)
		a.paso(DT, m)
		b.paso(DT, n)
		a.salidas.clear()
		b.salidas.clear()
	comprobar(
		a.coche.posicion() == b.coche.posicion() and a.coche.rumbo == b.coche.rumbo,
		"mirar no cambia la trayectoria"
	)


func probar_ritmos() -> void:
	# A 30, 60 y 120 pasos por segundo el carro hace lo mismo.
	var finales := []
	for hz in [30.0, 60.0, 120.0]:
		var c := carro()
		var dt: float = 1.0 / hz
		for i in int(hz * 6.0):
			c.paso(dt, 1.0, 0.0, 0.0)
		for i in int(hz * 1.5):
			c.paso(dt, 0.6, 0.0, 0.7)
		for i in int(hz * 2.0):
			c.paso(dt, 0.0, 1.0, 0.0)
		finales.append(c.posicion())
	comprobar(
		finales[0].distance_to(finales[1]) < 0.6 and finales[2].distance_to(finales[1]) < 0.3,
		"la conducción no depende del ritmo de pasos (%s)" % str(finales)
	)


func probar_ruta(corta: bool, perfil: String, camino: String) -> Dictionary:
	var v := Viaje.new()
	v.iniciar(corta)
	var p := Piloto.new(perfil, camino)
	var limite := 400.0 if corta else 1200.0
	var vueltas := []
	var vuelta := -1
	while v.estado != Viaje.Estado.FIN and v.reloj < limite:
		v.paso(DT, p.mandos(v, DT))
		v.salidas.clear()
		v.impulsos.clear()
		if v.vuelta != vuelta:
			vuelta = v.vuelta
			vueltas.append(snappedf(v.reloj, 0.1))
	var momentos: Array = v.momentos.historial
	var ids := {}
	for h in momentos:
		ids[h.id] = h.resultado
	var bien := 0
	for h in momentos:
		if h.resultado == "bien":
			bien += 1
	print(
		(
			"  %s %s %s: fin=%s t=%s errores=%d momentos=%d bien=%d vueltas=%s"
			% [
				"corta" if corta else "larga",
				perfil,
				camino,
				v.estado == Viaje.Estado.FIN,
				v.crono(),
				v.errores,
				momentos.size(),
				bien,
				str(vueltas)
			]
		)
	)
	return {
		"fin": v.estado == Viaje.Estado.FIN,
		"t": v.reloj,
		"errores": v.errores,
		"momentos": momentos.size(),
		"bien": bien,
		"v": v
	}


func probar_rutas() -> void:
	for corta in [true, false]:
		for camino in ["rojo", "portal"]:
			var r := probar_ruta(corta, "prudente", camino)
			var nombre: String = ("corta " if corta else "larga ") + camino
			comprobar(r.fin, "ruta %s: se termina con acciones reales" % nombre)
			comprobar(r.momentos == 15, "ruta %s: 15 momentos" % nombre)
			comprobar(
				r.bien >= 12,
				"ruta %s: conducción prudente resuelve casi todo (%d)" % [nombre, r.bien]
			)
			comprobar(r.errores == 0, "ruta %s: sin repeticiones" % nombre)
			if corta:
				comprobar(r.t > 90.0 and r.t < 170.0, "ruta corta de unos 2 min (%.0f s)" % r.t)
			else:
				comprobar(r.t > 400.0 and r.t < 780.0, "ruta larga de unos 10 min (%.0f s)" % r.t)
			if corta and camino == "rojo":
				var v: Viaje = r.v
				comprobar(v.narracion == Viaje.RADIO[5], "subtítulo final de la radio")
				comprobar(
					v.momentos.historial[14].id == "casa", "el último momento es llegar a casa"
				)
	# Temerario: sin bloqueos aunque falle; vuelve a puntos coherentes.
	var t := probar_ruta(true, "temerario", "rojo")
	comprobar(t.errores > 0, "conducir a fondo sin esquivar tiene consecuencias")
	var v: Viaje = t.v
	comprobar(v.estado != Viaje.Estado.FIN or t.errores > 0, "temerario no gana gratis")


func probar_sin_limpiar() -> void:
	var v := Viaje.new()
	v.iniciar(true)
	var p := Piloto.new("prudente")
	p.usa_limpiador = false
	while v.estado != Viaje.Estado.FIN and v.reloj < 400.0:
		v.paso(DT, p.mandos(v, DT))
		v.salidas.clear()
		v.impulsos.clear()
	var despejada := ""
	for h in v.momentos.historial:
		if h.id == "despejada":
			despejada = h.resultado
	comprobar(v.estado == Viaje.Estado.FIN, "sin limpiar también se puede terminar")
	comprobar(
		despejada != "" and despejada != "bien",
		"las escobillas automáticas no resuelven el momento del cristal (%s)" % despejada
	)


## El niño del retrovisor: n pasos con la aceleración del carro fijada.
func animar(
	n: Nino,
	v: Viaje,
	segundos: float,
	lateral := 0.0,
	longitudinal := 0.0,
	eventos := [],
	golpes := []
) -> Dictionary:
	var minimo := {"respira": 9.0, "cuerpo_x": 99.0, "cuerpo_y": 99.0, "boca": 9.0}
	var maximo := {"respira": -9.0, "cuerpo_x": -99.0, "cerca": -9.0, "boca": -9.0, "parpado": 0.0}
	var cerrados := 0
	var cerrado := false
	for i in int(round(segundos / DT)):
		v.coche.acel_lat = lateral
		v.coche.acel_long = longitudinal
		n.paso(DT, v, eventos if i == 0 else [], golpes if i == 0 else [])
		minimo.respira = minf(minimo.respira, n.respira)
		maximo.respira = maxf(maximo.respira, n.respira)
		minimo.cuerpo_x = minf(minimo.cuerpo_x, n.cuerpo.x)
		minimo.cuerpo_y = minf(minimo.cuerpo_y, n.cuerpo.y)
		maximo.cuerpo_x = maxf(maximo.cuerpo_x, n.cuerpo.x)
		maximo.cerca = maxf(maximo.cerca, n.cerca)
		minimo.boca = minf(minimo.boca, n.boca)
		maximo.boca = maxf(maximo.boca, n.boca)
		if n.parpado > 0.95 and not cerrado:
			cerrados += 1
		cerrado = n.parpado > 0.95
	return {"min": minimo, "max": maximo, "parpadeos": cerrados}


func probar_nino() -> void:
	var v := nuevo()
	var n := Nino.new()
	# Gemelo con la misma semilla y sin fuerzas: separa la inercia del desasosiego.
	var gemelo := Nino.new()
	n.iniciar(1)
	gemelo.iniciar(1)
	var quieto := animar(n, v, 12.0)
	animar(gemelo, v, 12.0)
	comprobar(quieto.min.respira < -0.8 and quieto.max.respira > 0.8, "el niño respira")
	comprobar(
		quieto.parpadeos >= 2 and quieto.parpadeos <= 8,
		"parpadea de vez en cuando (%d en 12 s)" % quieto.parpadeos
	)
	comprobar(quieto.max.cuerpo_x - quieto.min.cuerpo_x > 0.8, "parado se acomoda en el asiento")
	comprobar(n.cuerpo.length() < 3.0, "sin salirse de su sitio (%.2f px)" % n.cuerpo.length())
	# Curva a la derecha: el cuerpo se va a la izquierda del espejo.
	animar(n, v, 1.5, 3.0)
	animar(gemelo, v, 1.5)
	comprobar(
		n.cuerpo.x - gemelo.cuerpo.x < -2.5,
		"en la curva se inclina hacia fuera (%.2f px)" % (n.cuerpo.x - gemelo.cuerpo.x)
	)
	comprobar(n.inclina - gemelo.inclina < -0.03, "y ladea la cabeza")
	animar(n, v, 2.5)
	animar(gemelo, v, 2.5)
	comprobar(n.cuerpo.distance_to(gemelo.cuerpo) < 0.3, "al salir de la curva vuelve a su sitio")
	animar(n, v, 1.0, 0.0, -6.0)
	animar(gemelo, v, 1.0)
	comprobar(n.cerca - gemelo.cerca > 0.015, "al frenar se va hacia delante, hacia el espejo")
	animar(n, v, 2.5)
	animar(gemelo, v, 2.5)
	var salto := 0.0
	for i in 90:
		n.paso(DT, v, [], [{"fuerza": 0.9, "lado": 1.0, "eje": 1}] if i == 0 else [])
		gemelo.paso(DT, v, [], [])
		salto = minf(salto, n.cuerpo.y - gemelo.cuerpo.y)
	comprobar(
		salto < -1.0 and absf(n.cuerpo.y - gemelo.cuerpo.y) < 0.5,
		"un bache lo hace saltar y vuelve a sentarse"
	)
	# La ola atrae la mirada hacia el mar.
	v.ola = {"s": v.coche.s + 40.0, "t": -1.0, "fuerza": 0.5}
	animar(n, v, 0.8)
	comprobar(n.mirada.x < -0.6 and n.giro < -0.3, "mira hacia la ola, del lado del mar")
	v.ola = {"s": -1000.0, "t": 99.0, "fuerza": 0.0}
	# Si lo miras por el espejo, te devuelve la mirada.
	v.mirando = true
	animar(n, v, 0.6)
	comprobar(n.mirada.length() < 0.1, "sostiene la mirada cuando lo miras")
	v.mirando = false
	# Habla solo cuando la línea es suya.
	v.linea("NIÑO", "Por ahí, por donde estaba el cine.", 3.0)
	var habla := animar(n, v, 1.5)
	comprobar(habla.max.boca > 0.4, "mueve la boca cuando habla")
	v.duracion_texto = 0.0
	animar(n, v, 1.0)
	comprobar(n.boca < 0.01, "y la cierra al callar")
	v.linea("RADIO", "¿Me copias, mijo?", 3.0)
	var radio := animar(n, v, 1.0)
	comprobar(radio.max.boca < 0.01, "no habla cuando habla la radio")
	# Determinista.
	var a := Nino.new()
	var b := Nino.new()
	a.iniciar(5)
	b.iniciar(5)
	animar(a, v, 6.0, 1.0)
	animar(b, v, 6.0, 1.0)
	comprobar(
		a.cuerpo == b.cuerpo and a.parpado == b.parpado and a.mirada == b.mirada,
		"misma semilla, mismos gestos"
	)


func probar_semilla() -> void:
	var a := probar_ruta(true, "prudente", "rojo")
	var b := probar_ruta(true, "prudente", "rojo")
	comprobar(a.t == b.t and a.bien == b.bien, "misma semilla, mismo viaje")


func _initialize() -> void:
	probar_vehiculo()
	probar_reposo()
	probar_frenazo()
	probar_solo_w()
	probar_continuidad()
	probar_bache()
	probar_choques()
	probar_cabeza()
	probar_ritmos()
	probar_rutas()
	probar_sin_limpiar()
	probar_nino()
	probar_semilla()
	print("Comprobaciones: ", pruebas, ", fallos: ", fallos)
	quit(1 if fallos else 0)
