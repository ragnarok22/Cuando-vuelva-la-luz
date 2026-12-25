extends Control
# Draw the interface at 1600 × 900 and let the viewport scale it.
const Journey := preload("res://scripts/journey.gd")
const TITLE_FONT := preload("res://art/fonts/BebasNeue_400Regular.ttf")
const BODY_FONT := preload("res://art/fonts/Inter_400Regular.ttf")
const MONO := preload("res://art/fonts/DMMono_400Regular.ttf")
const IVORY := Color("#fff2d6")
const GOLD := Color("#ffb863")
const AQUA := Color("#9bdbcd")
const GRAY := Color("#bec4c1")
const BLACK := Color("#071017")
const START_BUTTON := Rect2(100, 628, 480, 67)
const SHORT_BUTTON := Rect2(100, 707, 480, 61)
const AUDIO_BUTTON := Rect2(1325, 818, 223, 53)
var journey: Journey
var paused := false
var muted := false
var reduced_motion := false
var hud_hidden := false
var pulse := 0.
var night := 0.
var pointer := Vector2.ZERO
var background_gradient := GradientTexture2D.new()
var shadow := GradientTexture2D.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1600, 900)
	for g in [background_gradient, shadow]:
		g.width = 256
		g.height = 256
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray(
			[Color("#050c12f4"), Color("#050c12cf"), Color("#050c1200")]
		)
		g.gradient.offsets = PackedFloat32Array([0., .36, 1.])
	background_gradient.fill_to = Vector2(1, 0)
	shadow.fill_from = Vector2(.5, 1)
	shadow.fill_to = Vector2(.5, 0)


func label_text(
	s: String,
	x: float,
	y: float,
	font_size: int,
	color := IVORY,
	font: Font = BODY_FONT,
	align: int = 0
) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := Vector2(roundf(x - w * .5 * align), roundf(y))
	draw_string(font, origin, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func centered_text(
	s: String, y: float, font_size: int, color := IVORY, font: Font = BODY_FONT
) -> void:
	label_text(s, 800, y, font_size, color, font, 1)


func menu_background() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color(0., .008, .024, .15))
	draw_texture_rect(background_gradient, Rect2(0, 0, 1130, 900), false)
	draw_texture_rect(shadow, Rect2(0, 747, 1600, 153), false, Color(1, 1, 1, .5))


func button(r: Rect2, key_code: String, action: String, detail: String, primary: bool) -> void:
	var hovered := r.has_point(pointer)
	var ink := BLACK if primary else IVORY
	var background := (
		(IVORY if hovered else GOLD)
		if primary
		else (Color("#35434a") if hovered else Color("#0c1820c2"))
	)
	draw_rect(r, background)
	if not primary:
		draw_rect(r, Color("#667179"), false, 1.3)
	var x := r.position.x
	var y := r.get_center().y
	var c := Rect2(x + 17, y - 15, 68, 30)
	draw_rect(c, Color(ink, .55), false, 1.2, true)
	label_text(key_code, c.get_center().x, y + 6, 16, ink, MONO, 1)
	label_text(action, x + 108, y + 10, 29, ink, TITLE_FONT)
	if detail != "":
		label_text(detail, r.end.x - 20, y + 6, 17, ink, MONO, 2)


func footer() -> void:
	label_text("F  ·  PANTALLA COMPLETA", 100, 856, 17, GRAY, MONO)
	label_text(
		"M  ·  " + ("ACTIVAR AUDIO" if muted else "SILENCIAR"),
		1530,
		856,
		17,
		GOLD if AUDIO_BUTTON.has_point(pointer) else GRAY,
		MONO,
		2
	)


func title_screen() -> void:
	menu_background()
	draw_rect(Rect2(102, 133, 46, 2), GOLD)
	label_text("LA HABANA    /    02:37 A. M.", 165, 140, 20, GOLD, MONO)
	label_text("CUANDO VUELVA", 96, 296, 138, IVORY, TITLE_FONT)
	label_text("LA LUZ", 94, 443, 179, GOLD, TITLE_FONT)
	label_text("El niño del retrovisor eres tú a los ocho años.", 102, 514, 24)
	label_text(
		"Maneja tú. La calle, el espejo y los otros carros te dirán qué hacer.", 102, 552, 23, GRAY
	)
	button(START_BUTTON, "ENTER", "Arrancar", "9-10 MIN", true)
	button(SHORT_BUTTON, "T", "Prueba corta", "2-3 MIN", false)
	footer()


func pause_menu() -> void:
	menu_background()
	label_text(
		"VUELTA  %02d / 05     ·     %s" % [journey.lap + 1, journey.time_string()],
		101,
		114,
		20,
		GOLD,
		MONO
	)
	label_text("Pausa", 98, 230, 110, IVORY, TITLE_FONT)
	var keys_list := ["W  /  S", "A  /  D", "ESPACIO", "R", "L  /  H", "RATÓN", "V  /  N"]
	var info := [
		"Acelerar / frenar (S no da marcha atrás)",
		"Girar el volante",
		"Cambio de luces",
		"Mirar por el retrovisor",
		"Limpiaparabrisas / claxon",
		"Mover la cabeza",
		"Indicadores / movimiento reducido: " + ("sí" if reduced_motion else "no")
	]
	for i in keys_list.size():
		label_text(keys_list[i], 104, 291 + i * 41, 19, GOLD, MONO)
		label_text(info[i], 262, 291 + i * 41, 21, IVORY)
	button(START_BUTTON, "ESC", "Seguir el viaje", "", true)
	button(SHORT_BUTTON, "Q", "Volver al menú", "", false)
	footer()


func status() -> void:
	draw_texture_rect(shadow, Rect2(0, 681, 1600, 219), false, Color(1., 1., 1., .65))
	label_text("VUELTA   %02d / 05" % (journey.lap + 1), 52, 835, 18, GOLD, MONO)
	label_text(journey.TITLES[journey.lap], 51, 867, 23, IVORY)
	var completed := []
	for h in journey.story_events.history:
		if h.lap == journey.lap:
			completed.append(h.result)
	for j in 3:
		var c := Color("#728285")
		if j < completed.size():
			c = AQUA if completed[j] == "success" else GOLD
		draw_circle(Vector2(247. + j * 23, 828), 5., c)
	label_text(
		"%02d km/h    %s" % [int(round(journey.car.kmh())), journey.time_string()],
		1548,
		865,
		17,
		GRAY,
		MONO,
		2
	)
	draw_rect(Rect2(0, 897, 1600, 3), Color("#233438"))
	draw_rect(Rect2(0, 897, 1600. * journey.progress(), 3), GOLD)
	if muted:
		label_text("SIN AUDIO", 1548, 64, 16, GOLD, MONO, 2)


func subtitles() -> void:
	if journey.subtitle_time > 0.:
		var alpha := clampf(journey.subtitle_time * 2., 0., 1.)
		draw_texture_rect(shadow, Rect2(0, 665, 1600, 235), false, Color(1, 1, 1, .82 * alpha))
		centered_text(journey.speaker, 763, 17, Color(GOLD, alpha), MONO)
		centered_text("«" + journey.narration + "»", 806, 23, Color(IVORY, alpha))
	if journey.hint_time > 0.:
		var alpha := clampf(journey.hint_time * 2., 0., 1.)
		var y := 716. if journey.subtitle_time > 0. else 846.
		centered_text(
			journey.hint,
			y,
			19,
			Color(AQUA, alpha),
			MONO if journey.hint.contains("·") else BODY_FONT
		)


func _draw() -> void:
	if journey == null:
		return
	if journey.state == Journey.State.TITLE:
		title_screen()
		return
	if paused:
		pause_menu()
		return
	if night > .001:
		draw_rect(Rect2(0, 0, 1600, 900), Color(.012, .021, .027, night))
	match journey.state:
		Journey.State.DRIVING:
			if not hud_hidden:
				status()
			subtitles()
		Journey.State.RECOVERING:
			var k := sin(PI * clampf(journey.state_time / Journey.RECOVERY_TIME, 0., 1.))
			centered_text("Otra vez la misma curva", 454, 72, Color(IVORY, k), TITLE_FONT)
			centered_text(
				journey.reason.replace(" Otra vez la misma curva.", ""), 510, 23, Color(GRAY, k)
			)
		Journey.State.TRANSITION:
			var k := night
			centered_text("VUELTA   %02d  /  05" % (journey.lap + 2), 409, 20, Color(GOLD, k), MONO)
			centered_text(
				journey.TITLES[mini(journey.lap + 1, 4)], 507, 78, Color(IVORY, k), TITLE_FONT
			)
		Journey.State.ENDING:
			menu_background()
			label_text(
				"LA HABANA    /    " + journey.time_string() + " DE VIAJE", 103, 167, 19, GOLD, MONO
			)
			label_text("Llegó la luz", 99, 332, 139, IVORY, TITLE_FONT)
			label_text("«" + journey.narration + "»", 103, 411, 25, IVORY)
			label_text("Por primera vez en veinticinco años, oyes a tu padre", 103, 471, 21, GRAY)
			label_text("cerrar la puerta del carro frente a tu casa.", 103, 505, 21, GRAY)
			label_text(
				"5 VUELTAS    /    15 MOMENTOS    /    %d REPETICIONES" % journey.mistakes,
				102,
				576,
				17,
				AQUA,
				MONO
			)
			button(START_BUTTON, "ENTER", "Otra carrera", "", true)
			button(SHORT_BUTTON, "ESC", "Volver al menú", "", false)
			footer()
