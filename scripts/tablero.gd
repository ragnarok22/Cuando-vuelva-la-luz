extends Control
# Interfaz dibujada a 1600 x 900 y escalada por el viewport.
const Viaje := preload("res://scripts/viaje.gd")
const TITULO := preload("res://arte/letras/BebasNeue_400Regular.ttf")
const TEXTO := preload("res://arte/letras/Inter_400Regular.ttf")
const MONO := preload("res://arte/letras/DMMono_400Regular.ttf")
const MARFIL := Color("#fff2d6")
const ORO := Color("#ffb863")
const AGUA := Color("#9bdbcd")
const GRIS := Color("#bec4c1")
const NEGRO := Color("#071017")
const CARRETERA := Rect2(100, 628, 480, 67)
const CORTO := Rect2(100, 707, 480, 61)
const SONIDO := Rect2(1325, 818, 223, 53)
var viaje: Viaje
var pausa := false
var mudo := false
var reducido := false
var oculto := false
var pulso := 0.
var noche := 0.
var puntero := Vector2.ZERO
var gradiente := GradientTexture2D.new()
var sombra := GradientTexture2D.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1600, 900)
	for g in [gradiente, sombra]:
		g.width = 256
		g.height = 256
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray(
			[Color("#050c12f4"), Color("#050c12cf"), Color("#050c1200")]
		)
		g.gradient.offsets = PackedFloat32Array([0., .36, 1.])
	gradiente.fill_to = Vector2(1, 0)
	sombra.fill_from = Vector2(.5, 1)
	sombra.fill_to = Vector2(.5, 0)


func texto(
	s: String, x: float, y: float, tam: int, color := MARFIL, fuente: Font = TEXTO, alinear: int = 0
) -> void:
	var w := fuente.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var origin := Vector2(roundf(x - w * .5 * alinear), roundf(y))
	draw_string(fuente, origin, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


func centro(s: String, y: float, tam: int, color := MARFIL, fuente: Font = TEXTO) -> void:
	texto(s, 800, y, tam, color, fuente, 1)


func fondo_menu() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color(0., .008, .024, .15))
	draw_texture_rect(gradiente, Rect2(0, 0, 1130, 900), false)
	draw_texture_rect(sombra, Rect2(0, 747, 1600, 153), false, Color(1, 1, 1, .5))


func boton(r: Rect2, tecla: String, accion: String, dato: String, primario: bool) -> void:
	var sobre := r.has_point(puntero)
	var tinta := NEGRO if primario else MARFIL
	var fondo := (
		(MARFIL if sobre else ORO)
		if primario
		else (Color("#35434a") if sobre else Color("#0c1820c2"))
	)
	draw_rect(r, fondo)
	if not primario:
		draw_rect(r, Color("#667179"), false, 1.3)
	var x := r.position.x
	var y := r.get_center().y
	var c := Rect2(x + 17, y - 15, 68, 30)
	draw_rect(c, Color(tinta, .55), false, 1.2, true)
	texto(tecla, c.get_center().x, y + 6, 16, tinta, MONO, 1)
	texto(accion, x + 108, y + 10, 29, tinta, TITULO)
	if dato != "":
		texto(dato, r.end.x - 20, y + 6, 17, tinta, MONO, 2)


func pie() -> void:
	texto("F  ·  PANTALLA COMPLETA", 100, 856, 17, GRIS, MONO)
	texto(
		"M  ·  " + ("ACTIVAR AUDIO" if mudo else "SILENCIAR"),
		1530,
		856,
		17,
		ORO if SONIDO.has_point(puntero) else GRIS,
		MONO,
		2
	)


func portada() -> void:
	fondo_menu()
	draw_rect(Rect2(102, 133, 46, 2), ORO)
	texto("LA HABANA    /    02:37 A. M.", 165, 140, 20, ORO, MONO)
	texto("CUANDO VUELVA", 96, 296, 138, MARFIL, TITULO)
	texto("LA LUZ", 94, 443, 179, ORO, TITULO)
	texto("El niño del retrovisor eres tú a los ocho años.", 102, 514, 24)
	texto(
		"Maneja tú. La calle, el espejo y los otros carros te dirán qué hacer.", 102, 552, 23, GRIS
	)
	boton(CARRETERA, "ENTER", "Arrancar", "9-10 MIN", true)
	boton(CORTO, "T", "Prueba corta", "2-3 MIN", false)
	pie()


func menu_pausa() -> void:
	fondo_menu()
	texto(
		"VUELTA  %02d / 05     ·     %s" % [viaje.vuelta + 1, viaje.crono()],
		101,
		114,
		20,
		ORO,
		MONO
	)
	texto("Pausa", 98, 230, 110, MARFIL, TITULO)
	var teclas := ["W  /  S", "A  /  D", "ESPACIO", "R", "L  /  H", "RATÓN", "V  /  N"]
	var info := [
		"Acelerar / frenar (S no da marcha atrás)",
		"Girar el volante",
		"Cambio de luces",
		"Mirar por el retrovisor",
		"Limpiaparabrisas / claxon",
		"Mover la cabeza",
		"Indicadores / movimiento reducido: " + ("sí" if reducido else "no")
	]
	for i in teclas.size():
		texto(teclas[i], 104, 291 + i * 41, 19, ORO, MONO)
		texto(info[i], 262, 291 + i * 41, 21, MARFIL)
	boton(CARRETERA, "ESC", "Seguir el viaje", "", true)
	boton(CORTO, "Q", "Volver al menú", "", false)
	pie()


func status() -> void:
	draw_texture_rect(sombra, Rect2(0, 681, 1600, 219), false, Color(1., 1., 1., .65))
	texto("VUELTA   %02d / 05" % (viaje.vuelta + 1), 52, 835, 18, ORO, MONO)
	texto(viaje.TITULOS[viaje.vuelta], 51, 867, 23, MARFIL)
	var hechos := []
	for h in viaje.momentos.historial:
		if h.vuelta == viaje.vuelta:
			hechos.append(h.resultado)
	for j in 3:
		var c := Color("#728285")
		if j < hechos.size():
			c = AGUA if hechos[j] == "bien" else ORO
		draw_circle(Vector2(247. + j * 23, 828), 5., c)
	texto(
		"%02d km/h    %s" % [int(round(viaje.coche.kmh())), viaje.crono()],
		1548,
		865,
		17,
		GRIS,
		MONO,
		2
	)
	draw_rect(Rect2(0, 897, 1600, 3), Color("#233438"))
	draw_rect(Rect2(0, 897, 1600. * viaje.fraccion(), 3), ORO)
	if mudo:
		texto("SIN AUDIO", 1548, 64, 16, ORO, MONO, 2)


func subtitulos() -> void:
	if viaje.duracion_texto > 0.:
		var alfa := clampf(viaje.duracion_texto * 2., 0., 1.)
		draw_texture_rect(sombra, Rect2(0, 665, 1600, 235), false, Color(1, 1, 1, .82 * alfa))
		centro(viaje.emisor, 763, 17, Color(ORO, alfa), MONO)
		centro("«" + viaje.narracion + "»", 806, 23, Color(MARFIL, alfa))
	if viaje.ayuda_t > 0.:
		var alfa := clampf(viaje.ayuda_t * 2., 0., 1.)
		var y := 716. if viaje.duracion_texto > 0. else 846.
		centro(viaje.ayuda, y, 19, Color(AGUA, alfa), MONO if viaje.ayuda.contains("·") else TEXTO)


func _draw() -> void:
	if viaje == null:
		return
	if viaje.estado == Viaje.Estado.PORTADA:
		portada()
		return
	if pausa:
		menu_pausa()
		return
	if noche > .001:
		draw_rect(Rect2(0, 0, 1600, 900), Color(.012, .021, .027, noche))
	match viaje.estado:
		Viaje.Estado.RUTA:
			if not oculto:
				status()
			subtitulos()
		Viaje.Estado.RECUPERA:
			var k := sin(PI * clampf(viaje.tiempo_estado / Viaje.RECUPERACION, 0., 1.))
			centro("Otra vez la misma curva", 454, 72, Color(MARFIL, k), TITULO)
			centro(viaje.motivo.replace(" Otra vez la misma curva.", ""), 510, 23, Color(GRIS, k))
		Viaje.Estado.CRUCE:
			var k := noche
			centro("VUELTA   %02d  /  05" % (viaje.vuelta + 2), 409, 20, Color(ORO, k), MONO)
			centro(viaje.TITULOS[mini(viaje.vuelta + 1, 4)], 507, 78, Color(MARFIL, k), TITULO)
		Viaje.Estado.FIN:
			fondo_menu()
			texto("LA HABANA    /    " + viaje.crono() + " DE VIAJE", 103, 167, 19, ORO, MONO)
			texto("Llegó la luz", 99, 332, 139, MARFIL, TITULO)
			texto("«" + viaje.narracion + "»", 103, 411, 25, MARFIL)
			texto("Por primera vez en veinticinco años, oyes a tu padre", 103, 471, 21, GRIS)
			texto("cerrar la puerta del carro frente a tu casa.", 103, 505, 21, GRIS)
			texto(
				"5 VUELTAS    /    15 MOMENTOS    /    %d REPETICIONES" % viaje.errores,
				102,
				576,
				17,
				AGUA,
				MONO
			)
			boton(CARRETERA, "ENTER", "Otra carrera", "", true)
			boton(CORTO, "ESC", "Volver al menú", "", false)
			pie()
