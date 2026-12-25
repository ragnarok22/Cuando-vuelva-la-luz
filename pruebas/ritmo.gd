extends SceneTree
## Conduce con el bucle real del motor y escribe dónde acaba el carro.
## Se ejecuta con --fixed-fps 30, 60 y 120: las tres posiciones deben coincidir.
## godot --headless --path . --fixed-fps 30 --script res://pruebas/ritmo.gd

const GUION := [
	[0, "acelerar", true],
	[240, "izquierda", true],
	[270, "izquierda", false],
	[360, "derecha", true],
	[384, "derecha", false],
	[480, "acelerar", false],
	[480, "frenar", true]
]

var escena
var paso := 0
var k := 0


func _initialize() -> void:
	escena = load("res://malecon.tscn").instantiate()
	root.add_child(escena)
	physics_frame.connect(_fisica)
	_empezar.call_deferred()


func _empezar() -> void:
	escena._orden("corta")


func _fisica() -> void:
	if escena.juego.estado != 1:
		return
	while k < GUION.size() and GUION[k][0] <= paso:
		if GUION[k][2]:
			Input.action_press(GUION[k][1])
		else:
			Input.action_release(GUION[k][1])
		k += 1
	paso += 1
	if paso == 600:
		var c = escena.juego.coche
		print(
			(
				"RITMO fps=%d pasos=%d X=%.4f s=%.4f rumbo=%.5f v=%.4f"
				% [Engine.get_frames_per_second(), paso, c.X, c.s, c.rumbo, c.v]
			)
		)
		escena.locutor.stop()
		escena.sonido.detener()
		quit()
