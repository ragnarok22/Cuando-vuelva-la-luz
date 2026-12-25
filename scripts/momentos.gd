extends RefCounted
## Los quince momentos jugables, tres por vuelta. Cada uno pasa por
## ESPERA → AVISO → OPORTUNIDAD → RESOLUCIÓN → HECHO. El resultado sale de lo
## que hace el coche en el mundo, nunca de una respuesta escrita de antemano.
## Un fallo grave devuelve al punto de control guardado al empezar el aviso.

const Trazado := preload("res://scripts/trazado.gd")
const Coche := preload("res://scripts/trafico.gd")

enum Fase { ESPERA, AVISO, OPORTUNIDAD, RESOLUCION, HECHO }
## Velocidad que se considera parado: 2 km/h.
const PARADO := 2.0 / 3.6
const ISLETA_X := 4.3
const FRASES := {
	"bache_golpe": "¡Ay! Ese hueco lleva ahí desde que yo era chiquito.",
	"bache_libre": "Lo viste a tiempo. Papá también lo esquivaba.",
	"frenada_bien": "Ese carro frena así en la misma curva. Siempre.",
	"frenada_mal": "¡Cuidado! Casi nos lo llevamos.",
	"cine_pista": "Por ahí, por donde estaba el cine.",
	"cine_bien": "Aquí me compraba papá el cartucho de maní.",
	"cine_ayuda": "Entra despacio por el carril de los portales.",
	"seguir_cerca": "No te le pegues tanto, que frena sin avisar.",
	"seguir_lejos": "¡Que no se te pierda!",
	"cruce_bien": "Dobló por donde siempre. Ya sabe que lo vimos.",
	"cruce_mal": "¿Papá? ¿Por dónde se fue?",
	"fachada_bien": "Mira el cartel. Está igualito.",
	"detenido_pista": "Hay un carro parado con las luces puestas.",
	"marquesina_ayuda": "Para bajo la marquesina del cine.",
	"ola_pista": "Las olas están brincando el muro.",
	"despejada_ayuda": "El agua se queda del lado del mar. Pégate a los portales.",
	"espejo_pista": "Si un día no me ves atrás, para el carro y espérame.",
	"espejo_vuelve": "Aquí estoy. No me dejes.",
	"espejo_ayuda": "Si el asiento queda vacío, para.",
	"piticos": "Cuando lleguemos, da dos piticos, como papá.",
	"esquina_pista": "La esquina de Cuqui. Ahí vendían durofrío. Salúdala.",
	"esquina_bien": "Se encendió la luz. Todavía se acuerda de nosotros.",
	"desvio_rojo": "Síguelo. Él sabe por dónde.",
	"desvio_portal": "Por aquí me traía papá cuando había cola.",
	"casa_pista": "Ahí. La casa de la puerta verde.",
	"casa_ayuda": "Dos piticos, como papá.",
	"casa_pasaste": "Te pasaste de la casa.",
}

var lista: Array = []
var indice := 0
## Sucesos de ambiente de la vuelta (la ola de la primera vuelta, frases).
var ambiente := {}
## Resultados de toda la partida: {vuelta, id, resultado}.
var historial: Array = []
var _quieto := 0.0


func actual() -> Dictionary:
	return lista[indice] if indice < lista.size() else {}


## Posición (o distancia de recorrido) en cada modo. Las cifras largas se
## diseñaron para vueltas de 900 m y se estiran a la longitud real de la vuelta.
func _pos(v, largo: float, corto: float) -> float:
	return corto if v.corta else largo * v.longitud() / 900.0


## Dato que no es una distancia del recorrido (tiempos, tamaños de objetos).
func _dato(v, largo: float, corto: float) -> float:
	return corto if v.corta else largo


func preparar(v) -> void:
	lista.clear()
	indice = 0
	ambiente = {"frases": [], "ola": false}
	_quieto = 0.0
	match v.vuelta:
		0:
			_vuelta_curva(v)
		1:
			_vuelta_botero(v)
		2:
			_vuelta_matine(v)
		3:
			_vuelta_apagon(v)
		4:
			_vuelta_casa(v)
	for m in lista:
		m["fase"] = Fase.ESPERA
		m["t"] = 0.0
		m["resultado"] = ""
		m["vuelta"] = v.vuelta
	# Diálogos secundarios: solo en el viaje largo, en tramos sin sucesos.
	if not v.corta:
		var huecos: Array = [[0.33, 0], [0.6, 2], [0.95, 1]]
		for h in huecos:
			ambiente.frases.append(
				{"s": h[0] * v.longitud(), "texto": v.NINO[v.vuelta][h[1]], "dicha": false}
			)


# Vuelta 1 · La misma curva.
func _vuelta_curva(v) -> void:
	var lado: float = -1.0 if v.azar.randf() < 0.5 else 1.0
	var sb: float = _pos(v, 96.0, 58.0) + v.azar.randf_range(-5.0, 5.0)
	var libre: String = "portal" if v.azar.randf() < 0.5 else "mar"
	lista.append({"id": "bache", "s": sb, "lado": lado})
	lista.append(
		{
			"id": "frenada",
			"zona": Vector2(_pos(v, 150.0, 82.0), _pos(v, 260.0, 135.0)),
			"libre": libre
		}
	)
	lista.append(
		{
			"id": "cine",
			"s": _pos(v, 450.0, 150.0),
			"cine": _pos(v, 640.0, 204.0),
			"pista": _pos(v, 120.0, 46.0),
			"ritmo": _dato(v, 1.5, 0.9)
		}
	)
	# Bache en la huella de una rueda y charco al lado, iluminados por los faros.
	var xb := Trazado.CARRIL_CENTRO + lado * 0.72
	v.baches.append(
		{
			"s": sb,
			"x": xb,
			"rx": 0.42,
			"rs": 0.62,
			"pisado": [false, false, false, false],
			"golpes": 0
		}
	)
	v.charcos.append(
		{"s": sb + 2.0, "x": Trazado.CARRIL_CENTRO - lado * 0.55, "rx": 0.95, "rs": 3.4}
	)
	# El almendrón rojo espera delante con las luces puestas.
	v.rojo.colocar(_pos(v, 44.0, 34.0), Trazado.CARRIL_CENTRO, 0.0, 0.0)
	ambiente["rojo_sale"] = false
	# Un Lada estacionado ocupa el carril que no está libre en la zona de frenada.
	var lada := Coche.new()
	lada.id = "lada"
	lada.modelo = "lada"
	lada.largo = 4.1
	lada.ancho = 1.62
	var zona: Vector2 = lista[1].zona
	lada.estacionar(
		zona.x + (zona.y - zona.x) * 0.45,
		Trazado.CARRIL_MAR if libre == "portal" else Trazado.CARRIL_PORTAL
	)
	v.otros.append(lada)
	ambiente["ola_s"] = _pos(v, 345.0, 150.0)


# Vuelta 2 · El último botero.
func _vuelta_botero(v) -> void:
	lista.append({"id": "reconocer", "s": _pos(v, 40.0, 12.0), "limite": _pos(v, 330.0, 82.0)})
	lista.append({"id": "seguir", "fin": _pos(v, 640.0, 165.0)})
	lista.append({"id": "responder", "cruce": _pos(v, 720.0, 196.0)})
	v.rojo.colocar(_pos(v, 75.0, 40.0), Trazado.CARRIL_PORTAL, 9.0, 9.0)
	var lada := Coche.new()
	lada.id = "lada"
	lada.modelo = "lada"
	lada.largo = 4.1
	lada.ancho = 1.62
	lada.colocar(_pos(v, 98.0, 54.0), Trazado.CARRIL_CENTRO, 9.5, 9.5)
	v.otros.append(lada)
	ambiente["senal_t"] = 1.0


# Vuelta 3 · La matiné.
func _vuelta_matine(v) -> void:
	var cine := _pos(v, 640.0, 186.0)
	lista.append(
		{
			"id": "fachada",
			"cine": cine,
			"zona": Vector2(cine - _pos(v, 170.0, 100.0), cine - _pos(v, 80.0, 58.0))
		}
	)
	lista.append({"id": "detenido", "s": cine - _pos(v, 52.0, 40.0)})
	lista.append({"id": "marquesina", "cine": cine})
	v.cine = {"s": cine, "luz": 0.15, "parpadeo": 0.0, "abierto": false}


# Vuelta 4 · El apagón.
func _vuelta_apagon(v) -> void:
	var ola := _pos(v, 250.0, 80.0)
	lista.append({"id": "oleaje", "ola": ola})
	lista.append({"id": "despejada", "ola": ola, "largo": _pos(v, 90.0, 45.0)})
	lista.append({"id": "espejo", "s": _pos(v, 610.0, 160.0), "margen": _pos(v, 150.0, 48.0)})


# Vuelta 5 · De vuelta a casa.
func _vuelta_casa(v) -> void:
	var esquina := _pos(v, 230.0, 68.0)
	var isleta := _pos(v, 480.0, 116.0)
	var casa := _pos(v, 846.0, 202.0)
	lista.append({"id": "esquina", "s": esquina})
	lista.append({"id": "desvio", "s": isleta, "largo": _dato(v, 58.0, 32.0)})
	lista.append({"id": "casa", "s": casa})
	v.lugares["esquina"] = esquina
	v.lugares["casa"] = casa
	var lada := Coche.new()
	lada.id = "lada"
	lada.modelo = "lada"
	lada.largo = 4.1
	lada.ancho = 1.62
	lada.estacionar(esquina - 9.0, Trazado.CARRIL_PORTAL + 0.55)
	v.otros.append(lada)
	ambiente["piticos"] = false


# Ciclo.


func paso(v, dt: float) -> void:
	_frases(v)
	_ayuda_quieto(v, dt)
	match v.vuelta:
		0:
			_ambiente_curva(v, dt)
		1:
			_ambiente_botero(v, dt)
	v.cine.parpadeo = maxf(0.0, v.cine.parpadeo - dt * 0.15) if v.cine.parpadeo < 0.99 else 1.0
	var m := actual()
	if m.is_empty():
		return
	m.t += dt
	call("_" + m.id, v, m, dt)
	if m.fase == Fase.HECHO:
		historial.append({"vuelta": v.vuelta, "id": m.id, "resultado": m.resultado})
		indice += 1


func _fase(v, m: Dictionary, f: int) -> void:
	if f == Fase.AVISO and m.fase == Fase.ESPERA:
		# Punto de control antes de que empiece el aviso.
		v.guardar_control()
	m.fase = f
	m.t = 0.0


func _cerrar(v, m: Dictionary, resultado: String) -> void:
	m.resultado = resultado
	if resultado == "leve":
		v.leves += 1
	_fase(v, m, Fase.HECHO)


func _frases(v) -> void:
	for f in ambiente.frases:
		if not f.dicha and v.coche.s > f.s and v.duracion_texto <= 0.0:
			f.dicha = true
			v.linea("NIÑO", f.texto, 4.6)


func _ayuda_quieto(v, dt: float) -> void:
	_quieto = _quieto + dt if v.coche.v < 0.3 else 0.0
	if _quieto > 7.0 and v.ayuda_t <= 0.0 and not _espera_parado(v):
		v.avisar("W  ·  ACELERAR", 3.0)


func _espera_parado(v) -> bool:
	var m := actual()
	return (
		not m.is_empty()
		and m.id in ["marquesina", "espejo", "casa", "responder"]
		and m.fase >= Fase.OPORTUNIDAD
	)


func _ambiente_curva(v, dt: float) -> void:
	if not ambiente.rojo_sale and (v.coche.v > 1.2 or v.tiempo_estado > 7.0):
		ambiente.rojo_sale = true
		v.rojo.crucero = 10.8
	# Una ola rompe contra el muro, con tiempo de sobra después de la frenada.
	if not ambiente.ola and indice >= 2 and v.coche.s > ambiente.ola_s - 34.0:
		ambiente.ola = true
		v.ola = {"s": ambiente.ola_s, "t": -2.2, "fuerza": 0.45}
		v.emitir("oleaje", 0.5, -1.0)
	if ambiente.ola and v.ola.t >= 0.0 and v.ola.t - dt < 0.0:
		v.emitir("ola", 0.55, -1.0)
		v.salpicar(0.32)
		v.ensenar("limpiar", "L  ·  LIMPIAR EL CRISTAL")


func _ambiente_botero(v, dt: float) -> void:
	# El coche de papá parpadea dos veces cada pocos segundos mientras no se le responda.
	if indice == 0:
		ambiente.senal_t -= dt
		if ambiente.senal_t <= 0.0:
			ambiente.senal_t = 3.6
			v.rojo.senalar(0.95, 2.1)


# Vuelta 1.


func _bache(v, m: Dictionary, _dt: float) -> void:
	var s: float = v.coche.s
	match m.fase:
		Fase.ESPERA:
			if s > m.s - 62.0:
				_fase(v, m, Fase.AVISO)
		Fase.AVISO:
			if s > m.s - 30.0:
				_fase(v, m, Fase.OPORTUNIDAD)
				if absf(v.coche.volante) < 0.05:
					v.ensenar("girar", "A / D  ·  GIRAR EL VOLANTE")
		Fase.OPORTUNIDAD:
			if s > m.s + v.coche.a.batalla + 1.0:
				var golpes: int = v.baches[0].golpes
				v.linea("NIÑO", FRASES.bache_golpe if golpes > 0 else FRASES.bache_libre, 3.4)
				m.golpes = golpes
				_cerrar(v, m, "leve" if golpes > 0 else "bien")


func _frenada(v, m: Dictionary, _dt: float) -> void:
	var r = v.rojo
	var hueco: float = r.s - v.coche.s
	match m.fase:
		Fase.ESPERA:
			# Punto de espera: si el jugador se queda atrás, el rojo afloja antes de la curva.
			if ambiente.rojo_sale:
				r.crucero = 6.0 if hueco > 58.0 else 10.8
			if r.s > m.zona.x and hueco < 42.0 or r.s > m.zona.y:
				_fase(v, m, Fase.AVISO)
				r.crucero = 10.8
				r.frenar(r.v - 2.5, 0.7, 2.2)
		Fase.AVISO:
			if m.t > 1.25:
				_fase(v, m, Fase.OPORTUNIDAD)
				r.frenar(1.2, 2.2 if v.corta else 2.7, 5.4)
				v.ensenar("frenar", "S  ·  FRENAR", 2.6)
				m.toques = 0
		Fase.OPORTUNIDAD:
			if v.coche.s > r.s + r.largo:
				m.adelanto = true
			if m.t > 5.2 or m.get("adelanto", false):
				v.linea("NIÑO", FRASES.frenada_mal if m.toques > 0 else FRASES.frenada_bien, 3.4)
				_cerrar(v, m, "leve" if m.toques > 0 else "bien")
				r.crucero = 11.5


func _cine(v, m: Dictionary, _dt: float) -> void:
	var s: float = v.coche.s
	var cine: float = m.cine
	match m.fase:
		Fase.ESPERA:
			if s > m.s:
				_fase(v, m, Fase.AVISO)
				m.apagadas = 0
				v.apagon = Vector2(cine + 260.0, INF)
		Fase.AVISO:
			# Se apaga una cuadra y luego otra, de lejos hacia el coche.
			var cuadras := int(m.t / m.ritmo)
			if cuadras > m.apagadas and v.apagon.x > s + 70.0:
				m.apagadas = cuadras
				v.apagon.x -= Trazado.CUADRA
				v.emitir("apagon", 0.6, 0.6)
			if m.apagadas >= 2 or s > cine - m.pista:
				v.cine = {"s": cine, "luz": 1.0, "parpadeo": 1.0, "abierto": true}
				v.linea("NIÑO", FRASES.cine_pista, 4.0)
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			var x: float = v.coche.lateral()
			if (
				s > cine - 24.0
				and s < cine + 3.0
				and x > Trazado.DIVISORIAS[2] - 0.3
				and v.coche.v < 22.0 / 3.6
			):
				v.linea("NIÑO", FRASES.cine_bien, 4.2)
				v.emitir("recuerdo")
				v.apagon = Vector2(INF, INF)
				_cerrar(v, m, "bien")
			elif s > cine - 24.0 and s < cine and v.coche.v > 26.0 / 3.6 and v.ayuda_t <= 0.0:
				v.avisar("Más despacio", 1.6)
			elif s > cine + 4.0:
				m.fallos = m.get("fallos", 0) + 1
				v.recuperar("Pasaste el cine. Otra vez la misma curva.")
				ambiente["ayuda_cine"] = true


# Vuelta 2.


func _reconocer(v, m: Dictionary, _dt: float) -> void:
	match m.fase:
		Fase.ESPERA:
			if v.coche.s > m.s:
				_fase(v, m, Fase.AVISO)
				v.ensenar("luces", "ESPACIO  ·  CAMBIO DE LUCES")
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			if m.get("visto", false):
				v.rojo.senalar(1.3, 3.0)
				v.rojo.cambiar_carril(Trazado.CARRIL_CENTRO)
				v.rojo.crucero = 12.0
				v.otros[0].cambiar_carril(Trazado.CARRIL_PORTAL)
				v.otros[0].crucero = 7.0
				v.linea("NIÑO", v.NINO[1][0], 3.6)
				_cerrar(v, m, "bien")
			elif v.coche.s > m.limite:
				v.avisar("Cuando parpadee, dale un cambio de luces.", 3.4)
				v.rojo.cambiar_carril(Trazado.CARRIL_CENTRO)
				v.rojo.crucero = 12.0
				v.otros[0].cambiar_carril(Trazado.CARRIL_PORTAL)
				_cerrar(v, m, "leve")


func _seguir(v, m: Dictionary, dt: float) -> void:
	var r = v.rojo
	var dist: float = r.s - v.coche.s - r.largo
	match m.fase:
		Fase.ESPERA:
			_fase(v, m, Fase.AVISO)
			m.cerca = 0.0
			m.lejos = 0.0
			m.avisos = 0
			_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			# Cambia de ritmo según el tramo: plausible para un botero de noche.
			var ritmo := [12.5, 8.0, 14.5, 9.5, 12.0]
			var paso_ritmo := clampi(int(r.s / (m.fin / 5.0)), 0, 4)
			r.crucero = ritmo[paso_ritmo]
			if paso_ritmo == 3 and not m.get("frenazo", false):
				m.frenazo = true
				r.frenar(3.0, 1.6, 4.2)
			# Separación en segundos; más tolerante si se va muy despacio.
			var separacion := dist / maxf(v.coche.v, 4.0)
			if separacion < 0.6 and v.coche.v > 4.0:
				m.cerca += dt
			else:
				m.cerca = maxf(0.0, m.cerca - dt * 0.5)
			if m.cerca > 2.6:
				m.cerca = 0.0
				m.avisos += 1
				r.frenar(r.v - 2.0, 0.5, 3.0)
				v.linea("NIÑO", FRASES.seguir_cerca, 3.0)
			if dist > 70.0:
				m.lejos += dt
				# Espera en un punto plausible: se arrima y afloja.
				r.crucero = minf(r.crucero, 4.0)
				if m.lejos > 3.5 and v.ayuda_t <= 0.0:
					v.avisar(FRASES.seguir_lejos, 2.6)
			else:
				m.lejos = maxf(0.0, m.lejos - dt)
			if dist > 115.0 and m.lejos > 7.0:
				v.recuperar("Lo perdiste de vista. Otra vez la misma curva.")
				return
			if r.s > m.fin:
				_cerrar(v, m, "leve" if m.avisos > 0 else "bien")


func _responder(v, m: Dictionary, dt: float) -> void:
	var r = v.rojo
	match m.fase:
		Fase.ESPERA:
			r.crucero = 9.0
			if r.s > m.cruce - 60.0:
				_fase(v, m, Fase.AVISO)
				r.cambiar_carril(Trazado.CARRIL_PORTAL)
		Fase.AVISO:
			# Se detiene en el cruce y hace señas con las luces.
			r.crucero = 0.0
			r.decel = 3.0
			if r.s > m.cruce - 2.0:
				r.frenar(0.0, 30.0, 4.0)
			if r.v < 0.3:
				_fase(v, m, Fase.OPORTUNIDAD)
				m.senal = 0.0
		Fase.OPORTUNIDAD:
			m.senal -= dt
			if m.senal <= 0.0:
				m.senal = 2.4
				r.senalar(1.2, 3.2)
			if m.get("visto", false):
				r.frenada = 0.0
				r.crucero = 7.0
				r.cambiar_carril(13.0)
				v.linea("NIÑO", FRASES.cruce_bien, 3.6)
				_fase(v, m, Fase.RESOLUCION)
				m.resultado = "bien"
			elif m.t > 7.0 and v.ayuda_t <= 0.0:
				v.avisar("ESPACIO  ·  RESPÓNDELE CON LAS LUCES", 3.0)
			if v.coche.s > r.s + 2.0:
				r.activo = false
				v.linea("NIÑO", FRASES.cruce_mal, 3.2)
				_cerrar(v, m, "leve")
		Fase.RESOLUCION:
			if r.x > 10.0:
				r.activo = false
				_cerrar(v, m, "bien")


# Vuelta 3.


func _fachada(v, m: Dictionary, _dt: float) -> void:
	var s: float = v.coche.s
	match m.fase:
		Fase.ESPERA:
			# La marquesina parpadea al fondo de la calle: ya se le pueden hacer luces.
			if s > m.zona.x - 80.0:
				_fase(v, m, Fase.AVISO)
				v.cine.parpadeo = 1.0
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			if m.get("visto", false):
				v.cine = {"s": m.cine, "luz": 1.0, "parpadeo": 0.0, "abierto": true}
				v.epoca = 1.0
				v.linea("NIÑO", FRASES.fachada_bien, 3.4)
				_cerrar(v, m, "bien")
			elif s > m.zona.y:
				v.cine.luz = 0.55
				v.cine.parpadeo = 0.0
				v.linea("NIÑO", v.NINO[2][2], 3.6)
				_cerrar(v, m, "leve")


func _detenido(v, m: Dictionary, _dt: float) -> void:
	var s: float = v.coche.s
	match m.fase:
		Fase.ESPERA:
			if s > m.s - 95.0:
				_fase(v, m, Fase.AVISO)
				var parado := Coche.new()
				parado.id = "detenido"
				parado.modelo = "lada"
				parado.largo = 4.1
				parado.ancho = 1.62
				parado.estacionar(m.s, Trazado.CARRIL_PORTAL - 0.2)
				parado.senalar(999.0, 1.6)
				v.otros.append(parado)
				m.toques = 0
				v.linea("NIÑO", FRASES.detenido_pista, 3.0)
		Fase.AVISO:
			if s > m.s - 45.0:
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			if s > m.s + 3.0:
				_cerrar(v, m, "leve" if m.toques > 0 else "bien")


func _marquesina(v, m: Dictionary, dt: float) -> void:
	var s: float = v.coche.s
	var cine: float = m.cine
	match m.fase:
		Fase.ESPERA:
			_fase(v, m, Fase.AVISO)
			m.quieto = 0.0
			_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			var dentro: bool = s > cine - 9.0 and s < cine + 12.0 and v.coche.lateral() > 3.4
			m.quieto = m.quieto + dt if dentro and v.coche.v < PARADO else 0.0
			if m.quieto >= 1.0:
				v.linea("NIÑO", v.NINO[2][1], 5.0)
				v.emitir("recuerdo")
				v.cine.parpadeo = 1.0
				_fase(v, m, Fase.RESOLUCION)
			elif s > cine + 14.0:
				v.recuperar("Pasaste la marquesina. Otra vez la misma curva.")
				ambiente["ayuda_marquesina"] = true
			elif (
				s > cine - 40.0
				and m.t > 2.0
				and ambiente.get("ayuda_marquesina", false)
				and v.ayuda_t <= 0.0
			):
				v.avisar(FRASES.marquesina_ayuda, 3.0)
		Fase.RESOLUCION:
			# Se escucha el recuerdo; el viaje sigue cuando termina.
			if m.t > (2.8 if v.corta else 4.6):
				_cerrar(v, m, "bien")


# Vuelta 4.


func _oleaje(v, m: Dictionary, dt: float) -> void:
	var s: float = v.coche.s
	var ola: float = m.ola
	match m.fase:
		Fase.ESPERA:
			if s > ola - 95.0:
				_fase(v, m, Fase.AVISO)
				v.ola = {"s": ola, "t": -99.0, "fuerza": 0.25}
				v.linea("NIÑO", FRASES.ola_pista, 3.2)
				m.rumor = 0.0
		Fase.AVISO:
			m.rumor -= dt
			if m.rumor <= 0.0:
				m.rumor = 2.2
				v.emitir("oleaje", clampf(1.0 - (ola - s) / 95.0, 0.3, 1.0), -1.0)
			if s > ola - 40.0:
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			if s > ola - 7.0:
				var rapido: bool = v.coche.v > 30.0 / 3.6
				v.ola = {"s": ola, "t": 0.0, "fuerza": 1.0 if rapido else 0.5}
				v.emitir("ola", 1.0 if rapido else 0.6, -1.0)
				v.salpicar(0.92 if rapido else 0.45)
				v.limpiador_auto = 0.0
				m.rapido = rapido
				if rapido:
					# El golpe de agua empuja hacia los portales y quita agarre un momento.
					v.coche.curso += 0.05
					v.coche.rumbo += 0.035
					v.coche.v *= 0.86
				v.ensenar("limpiar", "L  ·  LIMPIAR EL CRISTAL")
				_cerrar(v, m, "leve" if rapido else "bien")


func _despejada(v, m: Dictionary, dt: float) -> void:
	var s: float = v.coche.s
	var desde: float = m.ola + 8.0
	match m.fase:
		Fase.ESPERA:
			_fase(v, m, Fase.AVISO)
			# Tramo inundado del lado del mar; el carril de los portales queda despejado.
			var n := int(m.largo / 9.0)
			for i in n:
				var sc: float = desde + 6.0 + i * 9.0
				v.charcos.append({"s": sc, "x": -1.0 + sin(i * 1.7) * 0.6, "rx": 3.4, "rs": 5.2})
				v.charcos.append(
					{"s": sc + 4.0, "x": 2.0 + cos(i * 2.3) * 0.5, "rx": 1.5, "rs": 3.6}
				)
			m.limpio = false
			m.mojado = 0.0
			m.desde_t = 0.0
		Fase.AVISO:
			m.desde_t += dt
			if v.limpieza < 0.2:
				m.limpio = true
			if m.desde_t > 3.0 and not m.limpio and v.ayuda_t <= 0.0:
				v.avisar("L  ·  LIMPIAR EL CRISTAL", 2.4)
			if s > desde - 25.0:
				_fase(v, m, Fase.OPORTUNIDAD)
				if v.coche.lateral() < 3.0:
					v.linea("NIÑO", FRASES.despejada_ayuda, 3.4)
		Fase.OPORTUNIDAD:
			if v.limpieza < 0.2:
				m.limpio = true
			if v.coche.agua_izq + v.coche.agua_der > 0.0:
				m.mojado += dt
			if s > desde + m.largo:
				_cerrar(v, m, "bien" if m.limpio and m.mojado < 0.6 else "leve")


func _espejo(v, m: Dictionary, dt: float) -> void:
	var s: float = v.coche.s
	match m.fase:
		Fase.ESPERA:
			if s > m.s - 130.0:
				_fase(v, m, Fase.AVISO)
				v.linea("NIÑO", FRASES.espejo_pista, 4.4)
				v.ensenar("espejo", "R  ·  MIRAR POR EL RETROVISOR", 4.0)
		Fase.AVISO:
			if s > m.s:
				# El asiento queda vacío. Solo el espejo lo muestra.
				v.chico = 0.0
				v.emitir("ausencia")
				m.quieto = 0.0
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			m.quieto = m.quieto + dt if v.coche.v < PARADO else 0.0
			if m.quieto >= 1.0:
				v.chico = 1.0
				v.linea("NIÑO", FRASES.espejo_vuelve, 3.4)
				v.emitir("recuerdo")
				_fase(v, m, Fase.RESOLUCION)
			elif s > m.s + m.margen:
				v.recuperar("Seguiste sin él. Otra vez la misma curva.")
				ambiente["ayuda_espejo"] = true
			elif ambiente.get("ayuda_espejo", false) and m.t > 3.0 and v.ayuda_t <= 0.0:
				v.avisar(FRASES.espejo_ayuda, 3.0)
		Fase.RESOLUCION:
			if m.t > (1.0 if v.corta else 1.8):
				v.linea("NIÑO", FRASES.piticos, 4.0)
				_cerrar(v, m, "bien")


# Vuelta 5.


func _esquina(v, m: Dictionary, _dt: float) -> void:
	var s: float = v.coche.s
	match m.fase:
		Fase.ESPERA:
			if s > m.s - 85.0:
				_fase(v, m, Fase.AVISO)
				v.linea("NIÑO", FRASES.esquina_pista, 4.0)
				v.ensenar("claxon", "H  ·  CLAXON", 3.6)
		Fase.AVISO:
			if s > m.s - 42.0:
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			if m.get("saludo", false):
				v.esquina_luz = 1.0
				v.emitir("recuerdo")
				v.linea("NIÑO", FRASES.esquina_bien, 3.4)
				_cerrar(v, m, "bien")
			elif s > m.s + 6.0:
				_cerrar(v, m, "leve")


func _desvio(v, m: Dictionary, _dt: float) -> void:
	var s: float = v.coche.s
	var inicio: float = m.s
	match m.fase:
		Fase.ESPERA:
			if s > inicio - 110.0:
				_fase(v, m, Fase.AVISO)
				# Una isleta de obra abre dos pasos distintos que se juntan después.
				v.isletas.append(
					{"s": inicio + m.largo * 0.5, "x": ISLETA_X, "largo": m.largo, "ancho": 0.6}
				)
				v.rojo.colocar(s + 55.0, Trazado.CARRIL_CENTRO, maxf(v.coche.v, 8.0), 10.0)
				m.toques = 0
		Fase.AVISO:
			if s > inicio - 20.0:
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			if s > inicio + m.largo * 0.5 and not m.has("paso"):
				m.paso = "portal" if v.coche.lateral() > ISLETA_X else "rojo"
			if s > inicio + m.largo + 2.0:
				if m.get("paso", "rojo") == "rojo":
					v.linea("NIÑO", FRASES.desvio_rojo, 3.2)
					v.rojo.crucero = 9.0
				else:
					v.linea("NIÑO", FRASES.desvio_portal, 3.6)
					v.rojo.crucero = 15.0
				ambiente["camino"] = m.get("paso", "rojo")
				_cerrar(v, m, "leve" if m.toques > 0 else "bien")


func _casa(v, m: Dictionary, dt: float) -> void:
	var s: float = v.coche.s
	var casa: float = m.s
	if v.rojo.activo and ambiente.get("camino", "") == "rojo" and m.fase < Fase.RESOLUCION:
		# El rojo se detiene un poco más allá de la casa y espera.
		if v.rojo.s > casa + 18.0:
			v.rojo.crucero = 0.0
			v.rojo.cambiar_carril(Trazado.CARRIL_PORTAL)
	elif v.rojo.activo and v.rojo.s > casa + 120.0:
		v.rojo.activo = false
	match m.fase:
		Fase.ESPERA:
			if s > casa - 125.0:
				_fase(v, m, Fase.AVISO)
				v.linea("NIÑO", FRASES.casa_pista, 3.6)
				m.quieto = 0.0
				m.toques = []
		Fase.AVISO:
			if s > casa - 40.0:
				_fase(v, m, Fase.OPORTUNIDAD)
		Fase.OPORTUNIDAD:
			var dentro: bool = absf(s - casa) < 11.0 and v.coche.lateral() > 3.2
			m.quieto = m.quieto + dt if dentro and v.coche.v < PARADO else 0.0
			var ahora: float = v.reloj
			var validos := []
			for t in m.toques:
				if ahora - t < 3.0:
					validos.append(t)
			m.toques = validos
			if m.quieto >= 1.0 and m.toques.size() >= 2:
				_fase(v, m, Fase.RESOLUCION)
				v.casa_luz = 0.01
			elif m.quieto > 4.0 and v.ayuda_t <= 0.0:
				v.avisar(FRASES.casa_ayuda, 3.0)
			if s > casa + 15.0:
				v.linea("NIÑO", FRASES.casa_pasaste, 2.6)
				v.recuperar("Te pasaste de la casa. Otra vez la misma curva.")
		Fase.RESOLUCION:
			# Se enciende la luz del portal y se oye la puerta.
			v.casa_luz = minf(1.0, v.casa_luz + dt * 0.8)
			if m.t > 1.2 and not m.get("puerta", false):
				m.puerta = true
				v.emitir("puerta", 0.8, 0.7)
			if m.t > 2.8:
				_cerrar(v, m, "bien")
				v.llegar()


# Reacciones a los controles y a los contactos.


func luces(v) -> void:
	var m := actual()
	if m.is_empty() or m.fase != Fase.OPORTUNIDAD:
		return
	var r = v.rojo
	var hueco: float = r.s - v.coche.s
	match m.id:
		"reconocer":
			# Responde si se le hacen luces mientras parpadea o justo después, a la vista.
			if r.activo and hueco > 0.0 and hueco < 62.0 and ambiente.senal_t > 1.05:
				m.visto = true
		"responder":
			if hueco > 0.0 and hueco < 48.0:
				m.visto = true
		"fachada":
			var cine: float = m.cine
			if cine - v.coche.s < 175.0:
				m.visto = true


func claxon(v) -> void:
	var m := actual()
	if m.is_empty() or m.fase != Fase.OPORTUNIDAD:
		return
	match m.id:
		"esquina":
			m.saludo = true
		"casa":
			m.toques.append(v.reloj)


func contacto(_v, c: Dictionary) -> void:
	var m := actual()
	if m.is_empty():
		return
	if m.fase >= Fase.AVISO and m.has("toques") and m.toques is int:
		m.toques += 1


func final(v, dt: float) -> void:
	v.casa_luz = minf(1.0, v.casa_luz + dt * 0.5)


func guardar() -> Dictionary:
	return {"lista": lista.duplicate(true), "indice": indice, "ambiente": ambiente.duplicate(true)}


func restaurar(v, d: Dictionary) -> void:
	lista = d.lista.duplicate(true)
	indice = d.indice
	var conservar := {}
	for clave in ["ayuda_cine", "ayuda_marquesina", "ayuda_espejo"]:
		if ambiente.has(clave):
			conservar[clave] = ambiente[clave]
	ambiente = d.ambiente.duplicate(true)
	ambiente.merge(conservar, true)
	if ambiente.get("ayuda_cine", false) and actual().get("id", "") == "cine":
		v.avisar(FRASES.cine_ayuda, 4.0)
