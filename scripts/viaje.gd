extends RefCounted
## Simulación del viaje, independiente de los gráficos, la entrada y el reloj
## de pared. Se avanza con paso(dt, mandos) a paso fijo. Todo el azar sale de
## una semilla, así que la misma semilla y las mismas acciones dan la misma partida.

const Trazado := preload("res://scripts/trazado.gd")
const Vehiculo := preload("res://scripts/vehiculo.gd")
const Coche := preload("res://scripts/trafico.gd")
const Choques := preload("res://scripts/choques.gd")
const Momentos := preload("res://scripts/momentos.gd")

enum Estado { PORTADA, RUTA, RECUPERA, CRUCE, FIN }
const TITULOS := [
	"La misma curva", "El último botero", "La matiné", "El apagón", "De vuelta a casa"
]
## Grabadas en voz/. No cambiar sin regrabar.
const RADIO := [
	"¿Me copias, mijo? Si ves algo raro, dame un cambio de luces.",
	"Fíjate bien, mi vida. Ese carro de alante es el mío.",
	"¿Te acuerdas de la matiné? ¡No nos perdíamos un domingo tú y yo!",
	"Tranquilo, mijo. Se fue la luz. Mira por el espejo.",
	"Ya estamos llegando a casa. Esta vez… no me sueltes la mano.",
	"Llegamos, mi niño. Ya puedes apagar el carro."
]
const NINO := [
	[
		"¿Por dónde te llevo, chama?",
		"Tú sabes el camino… tú también vivías ahí.",
		"Oye, ¿no acabamos de pasar por aquí?"
	],
	[
		"Mi papá manejaba uno igualito al tuyo.",
		"Tenía un reloj como ese. Hasta la misma correa.",
		"Mira la matrícula. Ese carro lleva años en el fondo del mar."
	],
	[
		"En esa esquina había un solar. ¿De dónde salió el cine?",
		"Papá me compraba un helado de mantecado al salir.",
		"Hoy es domingo. Y esa película se estrenó en el 58."
	],
	[
		"Dicen que cuando se va la luz uno ve a los que se fueron.",
		"Cuando vuelva la corriente, no mires para atrás.",
		"Yo me acuerdo de ti. Tú eres yo cuando sea grande."
	],
	[
		"Hace veinticinco años que nadie me decía «mijo».",
		"El carro no cayó al mar solo. Papá me sacó por la ventanilla.",
		"Esta noche sí vamos a llegar los tres."
	]
]
const PASO := 1.0 / 60.0
const TRANSICION := 1.7
const RECUPERACION := 2.1

var estado := Estado.PORTADA
var corta := false
var semilla := 0
var azar := RandomNumberGenerator.new()
var vuelta := 0
var reloj := 0.0
var recorrido := 0.0
var tiempo_estado := 0.0
var errores := 0
var leves := 0
var motivo := ""

var coche := Vehiculo.new()
var rojo := Coche.new()
var otros: Array = []
var baches: Array = []
var charcos: Array = []
## Separadores físicos (isletas): {s, x, largo, ancho}.
var isletas: Array = []
var momentos := Momentos.new()

# Estado visible del mundo para la presentación.
var apagon := Vector2(INF, INF)
var corriente := 1.0
var epoca := 0.0
var chico := 1.0
var luna := 0.0
var cine := {"s": -1000.0, "luz": 0.0, "parpadeo": 0.0, "abierto": false}
var esquina_luz := 0.0
var casa_luz := 0.0
var ola := {"s": -1000.0, "t": 99.0, "fuerza": 0.0}
## Referencias visibles del mundo: fachadas reconocibles por su posición.
var lugares := {}
var largas := 0.0
var bloqueo_luces := 0.0
## Agua del parabrisas: lluvia base, salpicadura y escobillas.
var lluvia := 0.55
var salpicadura := 0.0
var limpiador := 9.0
## Segundos desde la última vez que el jugador limpió con L (las automáticas no cuentan).
var limpieza := 99.0
var limpiador_auto := 0.0
var mirando := false
var claxon := 0.0

# Subtítulos y ayudas.
var emisor := ""
var narracion := ""
var duracion_texto := 0.0
var ayuda := ""
var ayuda_t := 0.0
var aprendido := {}

## Salidas para sonido y efectos: diccionarios {nombre, fuerza, lado}.
var salidas: Array[Dictionary] = []
## Impulsos de suspensión desde el último paso: {fuerza, lado, eje}.
var impulsos: Array[Dictionary] = []

var _contactos := {}
var _control := {}
var _anterior_rueda := []
var _en_charco := [false, false, false, false]
var _frenando := false


func longitud() -> float:
	return 225.0 if corta else 1080.0


func fraccion() -> float:
	return clampf(coche.s / longitud(), 0.0, 1.0)


func iniciar(breve: bool, nueva_semilla := 20260237) -> void:
	corta = breve
	semilla = nueva_semilla
	azar.seed = semilla
	reloj = 0.0
	recorrido = 0.0
	vuelta = 0
	errores = 0
	leves = 0
	aprendido.clear()
	salidas.clear()
	_comenzar_vuelta(0.0)
	emitir("motor")


func _comenzar_vuelta(v0: float) -> void:
	var x0 := Trazado.CARRIL_CENTRO
	if vuelta > 0:
		x0 = clampf(coche.lateral(), Trazado.CARRIL_MAR, Trazado.CARRIL_PORTAL)
	coche.colocar(0.0, x0, v0)
	_reiniciar_mundo()
	momentos.preparar(self)
	estado = Estado.RUTA
	tiempo_estado = 0.0
	linea("RADIO   /   630 AM", RADIO[vuelta], 4.6 if corta else 6.2)
	emitir("radio")
	emitir("voz" + str(vuelta))
	guardar_control()


func _reiniciar_mundo() -> void:
	rojo = Coche.new()
	rojo.activo = false
	otros.clear()
	baches.clear()
	charcos.clear()
	isletas.clear()
	apagon = Vector2(INF, INF)
	corriente = 0.0 if vuelta == 3 else 1.0
	epoca = 1.0 if vuelta == 2 else 0.0
	chico = 1.0
	luna = 0.0
	cine = {"s": -1000.0, "luz": 0.0, "parpadeo": 0.0, "abierto": false}
	esquina_luz = 0.0
	casa_luz = 0.0
	ola = {"s": -1000.0, "t": 99.0, "fuerza": 0.0}
	salpicadura = 0.0
	lugares = {}
	_contactos.clear()
	_en_charco = [false, false, false, false]


func linea(quien: String, texto: String, duracion: float) -> void:
	emisor = quien
	narracion = texto
	duracion_texto = duracion


func avisar(texto: String, duracion := 3.2) -> void:
	ayuda = texto
	ayuda_t = duracion


## Enseña un control la primera vez que hace falta.
func ensenar(clave: String, texto: String, duracion := 4.0) -> void:
	if aprendido.has(clave):
		return
	aprendido[clave] = true
	avisar(texto, duracion)


func emitir(nombre: String, fuerza := 1.0, lado := 0.0) -> void:
	salidas.append({"nombre": nombre, "fuerza": fuerza, "lado": lado})


## Un paso fijo de simulación. mandos: {acelerar, frenar, girar, luces, claxon, limpiar, espejo}.
func paso(dt: float, mandos: Dictionary) -> void:
	tiempo_estado += dt
	duracion_texto = maxf(0.0, duracion_texto - dt)
	ayuda_t = maxf(0.0, ayuda_t - dt)
	largas = move_toward(largas, 0.0, dt * 1.6)
	bloqueo_luces = maxf(0.0, bloqueo_luces - dt)
	claxon = maxf(0.0, claxon - dt)
	ola.t += dt
	limpiador += dt
	limpieza += dt
	if estado == Estado.PORTADA:
		return
	if estado == Estado.FIN:
		momentos.final(self, dt)
		return
	reloj += dt
	match estado:
		Estado.CRUCE:
			_mover(dt, {"acelerar": 0.0, "frenar": 0.0, "girar": 0.0})
			if tiempo_estado >= (TRANSICION * 0.7 if corta else TRANSICION):
				vuelta += 1
				_comenzar_vuelta(minf(coche.v, 11.0))
			return
		Estado.RECUPERA:
			if (
				tiempo_estado >= RECUPERACION * 0.5
				and not _control.is_empty()
				and _control.get("pendiente", false)
			):
				restaurar_control()
			if tiempo_estado >= RECUPERACION:
				estado = Estado.RUTA
				tiempo_estado = 0.0
			return
	_mandos(mandos)
	_mover(dt, mandos)
	_frenazo()
	_agua_y_baches()
	_trafico(dt)
	_cristal(dt)
	momentos.paso(self, dt)
	if estado == Estado.RUTA and coche.s >= longitud():
		if vuelta == 4:
			coche.s = longitud()
			coche.v = 0.0
		else:
			estado = Estado.CRUCE
			tiempo_estado = 0.0
			emitir("cruce")


func _mandos(m: Dictionary) -> void:
	mirando = m.get("espejo", false)
	if m.get("luces", false) and bloqueo_luces <= 0.0:
		bloqueo_luces = 0.4
		largas = 1.0
		emitir("luces")
		momentos.luces(self)
	if m.get("claxon", false):
		claxon = 0.35
		emitir("bocina")
		momentos.claxon(self)
	if m.get("limpiar", false) and limpiador > 1.0:
		limpiar()
		limpieza = 0.0


func limpiar() -> void:
	limpiador = 0.0
	emitir("limpia")


func _mover(dt: float, m: Dictionary) -> void:
	var tramos := maxi(1, ceili(coche.v * dt / 0.3))
	var h := dt / tramos
	var s0 := coche.s
	for i in tramos:
		coche.paso(h, m.get("acelerar", 0.0), m.get("frenar", 0.0), m.get("girar", 0.0))
		_contacto(Choques.limites(coche, h), h)
		for cuerpo in cuerpos():
			_contacto(Choques.cuerpo(coche, cuerpo, h), h)
		if estado != Estado.RUTA and estado != Estado.CRUCE:
			break
	recorrido += maxf(0.0, coche.s - s0)
	for clave in _contactos.keys():
		_contactos[clave] -= dt
		if _contactos[clave] < -1.5:
			_contactos.erase(clave)


## Frenazo fuerte: las gomas chillan en el asfalto mojado, una vez por frenada.
func _frenazo() -> void:
	if not _frenando and coche.freno > 0.75 and coche.v > 5.0 and coche.acel_long < -4.5:
		_frenando = true
		emitir("frenazo", clampf(coche.v / 14.0, 0.35, 1.0))
	elif _frenando and (coche.freno < 0.3 or coche.v < 0.5):
		_frenando = false


## Cuerpos sólidos que el Chevrolet puede tocar.
func cuerpos() -> Array:
	var lista := []
	if rojo.activo:
		lista.append(rojo.cuerpo())
	for o in otros:
		if o.activo:
			lista.append(o.cuerpo())
	# La isleta sigue la curva de la calle: tramos cortos en vez de una caja recta.
	for i in isletas:
		var tramos := maxi(1, ceili(i.largo / 4.0))
		var paso: float = i.largo / tramos
		for k in tramos:
			var s: float = i.s - i.largo * 0.5 + paso * (k + 0.5)
			var r := Trazado.rumbo(s)
			lista.append(
				{
					"centro": Vector2(Trazado.centro(s) + i.x, s),
					"adelante": Vector2(sin(r), cos(r)),
					"medio": Vector2(paso * 0.5, i.ancho * 0.5),
					"id": "isleta"
				}
			)
	return lista


func _contacto(c: Dictionary, h: float) -> void:
	if c.is_empty():
		return
	var clave: String = c.contra
	# Un mismo contacto: separarse menos de 1,4 s no cuenta como otro golpe.
	var nuevo: bool = not _contactos.has(clave) or _contactos[clave] < -1.4
	_contactos[clave] = 0.0
	if c.has("empuje") and clave == "rojo":
		rojo.s -= c.empuje.y
		rojo.v += c.get("acercamiento", 0.0) * 0.25
	if c.tipo == "choque":
		emitir("choque", 1.0, c.lado)
		impulsos.append({"fuerza": 1.4, "lado": c.lado, "eje": 1})
		momentos.contacto(self, c)
		recuperar("Choque. Otra vez la misma curva.")
		return
	if nuevo:
		emitir("golpe" if c.tipo == "golpe" else "roce", c.fuerza, c.lado)
		impulsos.append(
			{
				"fuerza": c.fuerza * (0.9 if c.tipo == "golpe" else 0.35),
				"lado": c.lado,
				"eje": 1 if clave != "muro" and clave != "bordillo" else 0
			}
		)
		momentos.contacto(self, c)
	else:
		# Raspón continuo: el sonido sigue mientras dura el contacto.
		emitir("raspa", clampf(coche.v / 12.0, 0.1, 1.0) * h * 60.0, c.lado)


func _agua_y_baches() -> void:
	var izq := 0.0
	var der := 0.0
	for i in 4:
		var p := Trazado.local(coche.rueda(i))
		var mojada := false
		for ch in charcos:
			if _dentro(p, ch):
				mojada = true
		if mojada:
			if i % 2 == 0:
				izq += 0.5
			else:
				der += 0.5
		if mojada and not _en_charco[i] and coche.v > 3.0 and i < 2:
			var f := clampf(coche.v / 14.0, 0.2, 1.0)
			emitir("chapoteo", f, -1.0 if i % 2 == 0 else 1.0)
			salpicadura = maxf(salpicadura, 0.22 * f)
		_en_charco[i] = mojada
		for b in baches:
			var dentro := _dentro(p, b)
			if dentro and not b.pisado[i]:
				var f := clampf(coche.v / 13.0, 0.18, 1.1)
				var lado := -1.0 if i % 2 == 0 else 1.0
				emitir("bache", f, lado)
				impulsos.append({"fuerza": f, "lado": lado, "eje": 1 if i < 2 else -1})
				coche.v = maxf(0.0, coche.v - 0.45 * f)
				coche.rumbo += lado * 0.012 * f
				b.golpes += 1
			b.pisado[i] = dentro
	coche.agua_izq = izq
	coche.agua_der = der
	coche.agarre = lerpf(1.0, coche.a.agarre_charco, (izq + der) * 0.5)


func _dentro(p: Vector2, zona: Dictionary) -> bool:
	var ds: float = (p.x - zona.s) / zona.rs
	var dx: float = (p.y - zona.x) / zona.rx
	return ds * ds + dx * dx < 1.0


func _trafico(dt: float) -> void:
	var todos := [rojo] + otros
	for c in todos:
		if not c.activo:
			continue
		var delante := {}
		var mejor := INF
		# El jugador cuenta como obstáculo si va delante en su carril.
		if coche.s > c.s and absf(coche.lateral() - c.x) < (coche.a.ancho + c.ancho) * 0.5 + 0.25:
			mejor = coche.s - c.s
			delante = {"s": coche.s, "v": coche.v}
		for o in todos:
			if o == c or not o.activo:
				continue
			if (
				o.s > c.s
				and o.s - c.s < mejor
				and absf(o.x - c.x) < (o.ancho + c.ancho) * 0.5 + 0.25
			):
				mejor = o.s - c.s
				delante = {"s": o.s, "v": o.v}
		c.paso(dt, delante)


func _cristal(dt: float) -> void:
	# Escobillas automáticas con la lluvia; L las adelanta.
	limpiador_auto += dt
	if limpiador_auto > 10.5 and limpiador > 2.0:
		limpiador_auto = 0.0
		limpiar()
	# Una pasada completa dura 0,94 s y despeja lo acumulado.
	if limpiador < 0.94:
		salpicadura = move_toward(salpicadura, 0.0, dt * 1.9)
	else:
		salpicadura = move_toward(salpicadura, 0.0, dt * 0.012)


## Cuánto tapa el agua la vista (0 a 1), lo que percibe el jugador.
func cristal_cubierto() -> float:
	return clampf(salpicadura, 0.0, 1.0)


func salpicar(fuerza: float) -> void:
	salpicadura = clampf(salpicadura + fuerza, 0.0, 1.0)
	emitir("salpica", fuerza, -1.0)


# Puntos de control.


func guardar_control() -> void:
	var lista := []
	for o in otros:
		lista.append(o.guardar())
	_control = {
		"coche": coche.guardar(),
		"rojo": rojo.guardar(),
		"otros": lista,
		"momentos": momentos.guardar(),
		"x": clampf(coche.lateral(), Trazado.CARRIL_MAR, Trazado.CARRIL_PORTAL),
		"mundo":
		{
			"apagon": apagon,
			"corriente": corriente,
			"epoca": epoca,
			"chico": chico,
			"luna": luna,
			"cine": cine.duplicate(),
			"esquina_luz": esquina_luz,
			"casa_luz": casa_luz,
			"ola": ola.duplicate(),
			"baches": baches.duplicate(true),
			"charcos": charcos.duplicate(true),
			"isletas": isletas.duplicate(true),
			"lugares": lugares.duplicate(),
		},
		"pendiente": false,
	}


func recuperar(razon: String) -> void:
	if estado != Estado.RUTA:
		return
	motivo = razon
	errores += 1
	estado = Estado.RECUPERA
	tiempo_estado = 0.0
	_control["pendiente"] = true
	emitir("error")


func restaurar_control() -> void:
	_control["pendiente"] = false
	var c: Dictionary = _control.coche.duplicate()
	coche.restaurar(c)
	# Reaparece alineado en un carril, con velocidad prudente.
	coche.X = Trazado.centro(coche.s) + _control.x
	coche.rumbo = Trazado.rumbo(coche.s)
	coche.curso = coche.rumbo
	coche.v = minf(coche.v, 8.0)
	rojo.restaurar(_control.rojo)
	otros.clear()
	for d in _control.otros:
		var o := Coche.new()
		o.restaurar(d)
		otros.append(o)
	var w: Dictionary = _control.mundo
	apagon = w.apagon
	corriente = w.corriente
	epoca = w.epoca
	chico = w.chico
	luna = w.luna
	cine = w.cine.duplicate()
	esquina_luz = w.esquina_luz
	casa_luz = w.casa_luz
	ola = w.ola.duplicate()
	baches = w.baches.duplicate(true)
	charcos = w.charcos.duplicate(true)
	isletas = w.isletas.duplicate(true)
	lugares = w.lugares.duplicate()
	momentos.restaurar(self, _control.momentos)
	salpicadura = 0.0
	_contactos.clear()
	_lugar_libre()
	for b in baches:
		b.pisado = [false, false, false, false]
	_en_charco = [false, false, false, false]


## Si el punto guardado toca otro cuerpo, retrocede por el carril hasta un sitio libre.
func _lugar_libre() -> void:
	for intento in 40:
		var libre := true
		for cuerpo in cuerpos():
			var o: Dictionary = cuerpo
			# medio = (media longitud, media anchura) del otro cuerpo.
			var mitad: Vector2 = o.medio + Vector2(1.2, 0.6)
			var d: Vector2 = o.centro - coche.posicion()
			if (
				absf(d.dot(o.adelante)) < mitad.x + coche.a.largo * 0.5
				and absf(d.cross(o.adelante)) < mitad.y + coche.a.ancho * 0.5
			):
				libre = false
				break
		if libre:
			_velocidad_segura()
			return
		var x := coche.lateral()
		coche.s -= 1.5
		coche.X = Trazado.centro(coche.s) + x
		coche.rumbo = Trazado.rumbo(coche.s)
		coche.curso = coche.rumbo


## Al reaparecer detrás de otro carro, llega con velocidad para frenar a tiempo.
func _velocidad_segura() -> void:
	for cuerpo in cuerpos():
		var o: Dictionary = cuerpo
		var d: Vector2 = o.centro - coche.posicion()
		var delante: float = d.dot(coche.adelante()) - o.medio.x - coche.a.largo * 0.5
		if delante > -1.0 and absf(d.cross(coche.adelante())) < 2.4:
			coche.v = minf(coche.v, sqrt(2.0 * 3.0 * maxf(0.0, delante - 6.0)))


func llegar() -> void:
	estado = Estado.FIN
	tiempo_estado = 0.0
	emitir("final")
	emitir("voz5")
	linea("PAPÁ   /   630 AM", RADIO[5], 6.5)


func crono() -> String:
	return "%02d:%02d" % [int(reloj / 60.0), int(fmod(reloj, 60.0))]
