extends Node3D
# Un tramo continuo de carretera con portales, aceras, postes y muro.
# Las coordenadas longitudinales crecen hacia -Z. El eje sale de trazado.gd y
# el shader recibe los mismos coeficientes. Se comparten los materiales de
# todos los bloques para variar la intensidad de un circuito de una vez.

const Trazado := preload("res://scripts/trazado.gd")
const CUADRAS := 23
const MAX_CHARCOS := 16

var cam := Camera3D.new()
var asfalto := ShaderMaterial.new()
var noche := ShaderMaterial.new()
var niebla := ShaderMaterial.new()
var ola := ShaderMaterial.new()
var ola_grande := ShaderMaterial.new()
var bloques: Array[Node3D] = []
var fondo: MeshInstance3D
var autos: Array = []
var cine := Node3D.new()
var cine_mat := ShaderMaterial.new()
var esquina := Node3D.new()
var esquina_mat := ShaderMaterial.new()
var casa := Node3D.new()
var casa_mat := ShaderMaterial.new()
var casa_luz := ShaderMaterial.new()
var esquina_luz := ShaderMaterial.new()
var isleta := Node3D.new()
var conos: Array[MeshInstance3D] = []
var baliza := ShaderMaterial.new()
var parada := Node3D.new()
var bici := Node3D.new()
var golpe_ola: MeshInstance3D
var _p := PackedVector3Array()
var _u := PackedVector2Array()
var _id := PackedVector2Array()
var _i := PackedInt32Array()


func _ready() -> void:
	asfalto.shader = preload("res://shaders/habana.gdshader")
	asfalto.set_shader_parameter("piedra", preload("res://arte/suelo.png"))
	asfalto.set_shader_parameter("portales", preload("res://arte/portales.png"))
	asfalto.set_shader_parameter("tiendas", preload("res://arte/tiendas.png"))
	Trazado.uniformes(asfalto)
	noche.shader = preload("res://shaders/cielo.gdshader")
	noche.set_shader_parameter("cielo", preload("res://arte/costa.png"))
	niebla.shader = preload("res://shaders/luz.gdshader")
	ola.shader = preload("res://shaders/oleaje.gdshader")
	ola.set_shader_parameter("espuma", preload("res://arte/cabina.png"))
	ola_grande.shader = ola.shader
	ola_grande.set_shader_parameter("espuma", preload("res://arte/cabina.png"))
	cam.near = 0.14
	cam.far = 550.0
	cam.name = "Conductor"
	add_child(cam)
	cam.current = true
	cam.fov = 54.0
	fondo = _plano(cam, Vector3(0, 0, -398), Vector2(721.1, 405.62), noche)
	for idx in range(CUADRAS):
		_barrio(idx)
	_autos()
	_fachadas()
	_utileria()
	golpe_ola = _plano(self, Vector3.ZERO, Vector2(16.0, 9.0), ola_grande)
	golpe_ola.visible = false


func _plano(padre: Node3D, centro: Vector3, dimensiones: Vector2, mat: Material) -> MeshInstance3D:
	var plano := QuadMesh.new()
	plano.size = dimensiones
	var obj := MeshInstance3D.new()
	obj.mesh = plano
	obj.material_override = mat
	obj.position = centro
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(obj)
	return obj


func _v(x: float, h: float, z: float) -> Vector3:
	return Trazado.mundo(z, x, h)


func _cara(
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	tipo: float,
	dato: float = 0.,
	tex := Rect2(0, 0, 1, 1)
) -> void:
	var n := _p.size()
	_p.append_array(PackedVector3Array([a, b, c, d]))
	_u.append_array(
		PackedVector2Array(
			[
				tex.position,
				Vector2(tex.end.x, tex.position.y),
				tex.end,
				Vector2(tex.position.x, tex.end.y)
			]
		)
	)
	for j in 4:
		_id.append(Vector2(tipo, dato))
	_i.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))


func _losa(
	x: float, x2: float, y: float, y2: float, z: float, z2: float, tipo: float, dato: float
) -> void:
	_cara(
		_v(x, y, z2),
		_v(x2, y2, z2),
		_v(x2, y2, z),
		_v(x, y, z),
		tipo,
		dato,
		Rect2(z * .27, 0, (z2 - z) * .27, .55)
	)


func _fachada(
	x: float, a: float, b: float, pie: float, alto: float, tipo: float, dato: float, tex: Rect2
) -> void:
	_cara(_v(x, alto, b), _v(x, alto, a), _v(x, pie, a), _v(x, pie, b), tipo, dato, tex)


func _montar(barrio: Node3D) -> MeshInstance3D:
	var listas := []
	listas.resize(Mesh.ARRAY_MAX)
	listas[Mesh.ARRAY_VERTEX] = _p
	listas[Mesh.ARRAY_TEX_UV] = _u
	listas[Mesh.ARRAY_TEX_UV2] = _id
	listas[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, listas)
	_p = PackedVector3Array()
	_u = PackedVector2Array()
	_id = PackedVector2Array()
	_i = PackedInt32Array()
	var obj := MeshInstance3D.new()
	obj.mesh = m
	obj.material_override = asfalto
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barrio.add_child(obj)
	return obj


func _poste(centro: Vector3) -> void:
	var niveles := [0., .21, .33, .84, .95, 4.18, 4.29, 4.37, 4.50, 4.82, 4.91, 4.98]
	var radios := [.23, .23, .127, .117, .071, .048, .18, .093, .19, .225, .115, .032]
	for f in range(niveles.size() - 1):
		for j in 8:
			var a := Vector3(cos(j * PI / 4), 0, sin(j * PI / 4))
			var b := Vector3(cos((j + 1) * PI / 4), 0, sin((j + 1) * PI / 4))
			var pie: Vector3 = centro + Vector3.UP * niveles[f]
			var alto: Vector3 = centro + Vector3.UP * niveles[f + 1]
			_cara(
				alto + a * radios[f + 1],
				alto + b * radios[f + 1],
				pie + b * radios[f],
				pie + a * radios[f],
				5. if f in [7, 8] else 4.
			)


func _barrio(idx: int) -> void:
	var barrio := Node3D.new()
	barrio.name = "Cuadra%02d" % idx
	add_child(barrio)
	bloques.append(barrio)
	var base := idx * Trazado.CUADRA
	for j in range(16):
		var s := base + j * 4.
		_losa(-6.64, 7.54, 0., 0., s, s + 4., 0., 0.)
		_losa(Trazado.MURO, Trazado.MURO, -.1, .96, s, s + 4., 1., 0.)
		_losa(-6.52, -6.52, .91, 1., s, s + 4., 1., .36)
		_losa(-7.18, -6.5, 1., 1., s, s + 4., 1., 1.)
		_losa(Trazado.BORDILLO, Trazado.BORDILLO, 0., .17, s, s + 4., 3., 1.)
		_losa(Trazado.BORDILLO, 12., .17, .17, s, s + 4., 3., 0.)
	for j in 2:
		var s := base + j * Trazado.FAROLA_PASO
		var pos := _v(Trazado.FAROLA_X, .17, s + Trazado.FAROLA_FASE)
		_poste(pos)
		var halo := _plano(barrio, pos + Vector3(0, 4.59, .24), Vector2(4.6, 4.6), niebla)
		halo.set_meta("s", s + Trazado.FAROLA_FASE)
		var alt := 14. + fmod(idx * 41. + j * 19., 14.)
		_fachada(20., s, s + 32., -.1, alt, 6., .6, Rect2(0, 0, 13, alt * .34))
		var agua := _plano(barrio, _v(-9.11, 3.27, s + 15.), Vector2(6.6, 5.3), ola)
		agua.rotation.y = .05
	_montar(barrio)
	var uv_x := [0., .217, .405, .597, .801, 1.]
	for j in 10:
		var casa_n := (j * 3 + idx * 4 + int(j / 3.)) % 5
		# La casa de la bandera solo aparece en dos portales del recorrido.
		if casa_n == 3 and not ((idx == 0 and j == 2) or (idx == 9 and j == 5)):
			casa_n = 2 if j % 2 == 0 else 4
		var a := base + j * 6.4
		var b := a + 6.4
		var h := 12.5 + fmod(idx * 3.3 + float(casa_n) * 2.34, 2.8)
		var x := 10.7 + fmod(j * .231 + idx, .59)
		var r := Rect2(uv_x[casa_n], 0, uv_x[casa_n + 1] - uv_x[casa_n], 1)
		var f := x - .365
		# Recesos, salientes de piedra y balcones en relieve.
		_fachada(x, a, b, .17, h, 2., 0., r)
		_cara(_v(x, h, a), _v(x + 1.1, h, a), _v(x + 1.1, .17, a), _v(x, .17, a), 3., .0)
		for piso in [.365, .675]:
			var altura: float = h * piso + .17
			_losa(f, x, altura, altura, a + .04, b - .04, 3., 0.)
			_fachada(f, a + .04, b - .04, altura, altura + .092, 3., 0., Rect2(0, 0, 1, .08))
		for col in range(3):
			var z := a + col * 6.4 / 3.
			var ancho := .385
			var hcol := .17 + h * .226
			var sep := .006 if col == 0 else .0
			_fachada(
				x - .26,
				z,
				z + ancho,
				.17,
				hcol,
				2.,
				0.,
				Rect2(r.end.x - (col / 3. + .061) * r.size.x - sep, .77, r.size.x * .061, .23)
			)
			_cara(
				_v(x - .26, hcol, z),
				_v(x + .1, hcol, z),
				_v(x + .1, .17, z),
				_v(x - .26, .17, z),
				3.,
				.13
			)
	_montar(barrio)


# Coches: el almendrón con volumen, ruedas y su zaga original; Ladas de escala real.


func _caja(st: SurfaceTool, centro: Vector3, medio: Vector3, estrecho := 1.0) -> void:
	# Caja con la cara superior algo más estrecha para insinuar el techo redondeado.
	var c := centro
	var a := medio
	var t := Vector3(a.x * estrecho, a.y, a.z)
	var v := [
		c + Vector3(-a.x, -a.y, -a.z),
		c + Vector3(a.x, -a.y, -a.z),
		c + Vector3(a.x, -a.y, a.z),
		c + Vector3(-a.x, -a.y, a.z),
		c + Vector3(-t.x, t.y, -t.z),
		c + Vector3(t.x, t.y, -t.z),
		c + Vector3(t.x, t.y, t.z),
		c + Vector3(-t.x, t.y, t.z)
	]
	var caras := [
		[4, 5, 6, 7], [3, 2, 1, 0], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [3, 0, 4, 7]
	]
	for q in caras:
		var n: Vector3 = (v[q[1]] - v[q[0]]).cross(v[q[2]] - v[q[0]]).normalized()
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.add_vertex(v[q[k]])


func _carroceria(
	color: Color, largo: float, ancho: float, alto: float, techo: Vector2
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var media_alt := 0.82 if alto > 1.5 else 0.78
	_caja(
		st,
		Vector3(0, (0.28 + media_alt) * 0.5, 0),
		Vector3(ancho * 0.5, (media_alt - 0.28) * 0.5, largo * 0.5),
		0.97
	)
	_caja(
		st,
		Vector3(0, (media_alt + alto) * 0.5, techo.x),
		Vector3(ancho * 0.42, (alto - media_alt) * 0.5, techo.y),
		0.86
	)
	var cuerpo := MeshInstance3D.new()
	cuerpo.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/carroceria.gdshader")
	mat.set_shader_parameter("color", color)
	cuerpo.material_override = mat
	return cuerpo


func _auto(modelo: String) -> Dictionary:
	var nodo := Node3D.new()
	nodo.name = modelo.capitalize()
	add_child(nodo)
	var chevy := modelo == "chevrolet"
	var largo := 4.97 if chevy else 4.1
	var ancho := 1.9 if chevy else 1.62
	var cuerpo := _carroceria(
		Color(0.30, 0.05, 0.05) if chevy else Color(0.55, 0.62, 0.66),
		largo,
		ancho,
		1.50 if chevy else 1.42,
		Vector2(0.25, 1.05) if chevy else Vector2(0.1, 0.95)
	)
	nodo.add_child(cuerpo)
	var rueda_mat := ShaderMaterial.new()
	rueda_mat.shader = preload("res://shaders/carroceria.gdshader")
	rueda_mat.set_shader_parameter("color", Color(0.03, 0.03, 0.035))
	for i in 4:
		var r := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.35 if chevy else 0.31
		cil.bottom_radius = cil.top_radius
		cil.height = 0.22
		cil.radial_segments = 14
		r.mesh = cil
		r.material_override = rueda_mat
		r.rotation.z = PI * 0.5
		r.position = Vector3(
			(ancho * 0.5 - 0.1) * (-1 if i % 2 == 0 else 1),
			cil.top_radius,
			(largo * 0.5 - 0.95) * (1 if i < 2 else -1)
		)
		nodo.add_child(r)
	var zaga: MeshInstance3D = null
	var zaga_mat := ShaderMaterial.new()
	if chevy:
		# La ilustración original se conserva como cara trasera del volumen.
		zaga_mat.shader = preload("res://shaders/carro.gdshader")
		zaga_mat.set_shader_parameter("auto_tex", preload("res://arte/auto.png"))
		zaga = _plano(nodo, Vector3(0, 0.775, largo * 0.5 + 0.02), Vector2(2.3, 1.55), zaga_mat)
	var pilotos := ShaderMaterial.new()
	pilotos.shader = niebla.shader
	pilotos.set_shader_parameter("tono", Vector3(1., .068, .025))
	for lado in [-1, 1]:
		_plano(
			nodo,
			Vector3(lado * (0.76 if chevy else 0.62), 0.70 if chevy else 0.72, largo * 0.5 + 0.12),
			Vector2(2.1, 2.1),
			pilotos
		)
	nodo.visible = false
	return {
		"nodo": nodo,
		"cuerpo": cuerpo,
		"zaga": zaga_mat,
		"pilotos": pilotos,
		"modelo": modelo,
		"largo": largo
	}


func _autos() -> void:
	autos.append(_auto("chevrolet"))
	for i in 3:
		autos.append(_auto("lada"))


func _frente(nodo: Node3D, mat: ShaderMaterial, region: Rect2, ancho: float, alto: float) -> void:
	mat.shader = preload("res://shaders/fachada.gdshader")
	mat.set_shader_parameter("tiendas", preload("res://arte/tiendas.png"))
	mat.set_shader_parameter(
		"region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y)
	)
	var plano := _plano(nodo, Vector3(0, alto * 0.5 + 0.17, 0), Vector2(ancho, alto), mat)
	plano.rotation.y = -PI * 0.5
	nodo.visible = false
	add_child(nodo)


func _fachadas() -> void:
	# Tres portales concretos de tiendas.png en lugar de repetir el cine.
	_frente(cine, cine_mat, Rect2(0.497, 0.0, 0.265, 1.0), 9.6, 11.5)
	_frente(esquina, esquina_mat, Rect2(0.0, 0.0, 0.268, 1.0), 9.2, 11.5)
	_frente(casa, casa_mat, Rect2(0.762, 0.0, 0.238, 1.0), 8.6, 11.5)
	casa_luz.shader = niebla.shader
	casa_luz.set_shader_parameter("tono", Vector3(1.0, 0.62, 0.25))
	_plano(casa, Vector3(0.6, 3.6, 0), Vector2(5.5, 5.5), casa_luz)
	esquina_luz.shader = niebla.shader
	esquina_luz.set_shader_parameter("tono", Vector3(1.0, 0.55, 0.2))
	_plano(esquina, Vector3(0.6, 3.9, 0), Vector2(5.5, 5.5), esquina_luz)


func _pieza(
	padre: Node3D, malla: Mesh, color: Color, pos: Vector3, giro := Vector3.ZERO
) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = malla
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/carroceria.gdshader")
	mat.set_shader_parameter("color", color)
	obj.material_override = mat
	obj.position = pos
	obj.rotation = giro
	padre.add_child(obj)
	return obj


func _caja_malla(t: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = t
	return b


func _utileria() -> void:
	# Isleta de obra: conos y una barrera con baliza.
	add_child(isleta)
	isleta.visible = false
	var cono := CylinderMesh.new()
	cono.top_radius = 0.02
	cono.bottom_radius = 0.17
	cono.height = 0.62
	cono.radial_segments = 10
	for i in 14:
		conos.append(_pieza(isleta, cono, Color(0.85, 0.32, 0.05), Vector3.ZERO))
	baliza.shader = niebla.shader
	baliza.set_shader_parameter("tono", Vector3(1.0, 0.55, 0.05))
	_plano(isleta, Vector3(0, 1.1, 0), Vector2(1.6, 1.6), baliza)
	# Parada de guagua en la acera de los portales.
	add_child(parada)
	var gris := Color(0.32, 0.34, 0.36)
	for dz in [-1.6, 1.6]:
		_pieza(parada, _caja_malla(Vector3(0.08, 2.3, 0.08)), gris, Vector3(0.0, 1.15 + 0.17, dz))
	_pieza(parada, _caja_malla(Vector3(1.5, 0.08, 3.8)), gris, Vector3(0.45, 2.35 + 0.17, 0))
	_pieza(
		parada, _caja_malla(Vector3(0.4, 0.06, 2.6)), Color(0.4, 0.3, 0.2), Vector3(0.6, 0.62, 0)
	)
	_pieza(
		parada,
		_caja_malla(Vector3(0.05, 0.5, 0.5)),
		Color(0.75, 0.72, 0.6),
		Vector3(-0.02, 2.0, 1.95)
	)
	# Bicicleta apoyada en una columna del portal.
	add_child(bici)
	var aro := TorusMesh.new()
	aro.inner_radius = 0.30
	aro.outer_radius = 0.34
	aro.rings = 18
	aro.ring_segments = 6
	for dz in [-0.52, 0.52]:
		_pieza(
			bici, aro, Color(0.08, 0.08, 0.09), Vector3(0, 0.34 + 0.17, dz), Vector3(0, 0, PI * 0.5)
		)
	_pieza(
		bici,
		_caja_malla(Vector3(0.04, 0.04, 1.0)),
		Color(0.45, 0.06, 0.05),
		Vector3(0, 0.72, 0),
		Vector3(0.25, 0, 0)
	)
	_pieza(
		bici,
		_caja_malla(Vector3(0.04, 0.55, 0.04)),
		Color(0.45, 0.06, 0.05),
		Vector3(0, 0.62, -0.18),
		Vector3(0.3, 0, 0)
	)
	_pieza(
		bici, _caja_malla(Vector3(0.5, 0.03, 0.03)), Color(0.6, 0.6, 0.6), Vector3(0, 0.98, 0.42)
	)
	bici.rotation.z = 0.12


func _colocar(nodo: Node3D, s: float, x: float, h := 0.0, rumbo := NAN) -> void:
	nodo.position = Trazado.mundo(s, x, h)
	nodo.rotation.y = -(Trazado.rumbo(s) if is_nan(rumbo) else rumbo)


## Representa el estado del viaje. p trae la pose interpolada y la cabeza.
func conducir(v, p: Dictionary, dt: float) -> void:
	var s: float = p.s
	var rumbo: float = p.rumbo
	var t: float = p.t
	var mira: Vector2 = p.vista
	var zoom: float = p.zoom
	var a = v.coche.a
	var fwd := Vector2(sin(rumbo), cos(rumbo))
	var der := Vector2(cos(rumbo), -sin(rumbo))
	# Cámara = coche × ojo del conductor × cabeza. La cabeza no mueve los faros.
	var ojo: Vector3 = a.ojo
	var base: Vector2 = Vector2(p.X, s) + der * ojo.x + fwd * ojo.z
	var cabeza: Vector2 = p.cabeza
	cam.position = Vector3(base.x, ojo.y + p.salto * 0.6 - cabeza.y * 0.004, -base.y)
	cam.rotation = Vector3(-0.030 + p.cabeceo - mira.y * 0.073, -rumbo - mira.x * 0.166, p.balanceo)
	cam.fov = rad_to_deg(2. * atan(tan(deg_to_rad(27.)) / zoom))
	# El cielo forma una cúpula distante: compensa giro, cabeceo y balanceo de la cámara.
	fondo.scale = Vector3.ONE / zoom
	fondo.rotation.z = -p.balanceo
	noche.set_shader_parameter("giro", mira.x * .166 + rumbo - .073)
	noche.set_shader_parameter("alza", mira.y * .073 - p.cabeceo)
	noche.set_shader_parameter("zoom", zoom)
	noche.set_shader_parameter("reloj", t)
	noche.set_shader_parameter("luna", v.luna)
	noche.set_shader_parameter("epoca", v.epoca)
	noche.set_shader_parameter("avance", s)
	for idx in bloques.size():
		bloques[idx].visible = idx * 64. + 66. > s and idx * 64. < s + 286.
	# Faros desde el morro del coche, con su orientación.
	var morro: Vector2 = Vector2(p.X, s) + fwd * (a.largo * 0.5)
	asfalto.set_shader_parameter("faro_pos", morro)
	asfalto.set_shader_parameter("faro_dir", fwd)
	asfalto.set_shader_parameter("km", s)
	asfalto.set_shader_parameter("epoca", v.epoca)
	asfalto.set_shader_parameter("faroles", v.corriente)
	asfalto.set_shader_parameter("apagon", v.apagon)
	asfalto.set_shader_parameter("altas", v.largas)
	asfalto.set_shader_parameter("reloj", t)
	niebla.set_shader_parameter("brillo", v.corriente)
	niebla.set_shader_parameter("apagon", v.apagon)
	ola.set_shader_parameter("reloj", t)
	_coches(v, p)
	_charcos(v, s)
	_lugares(v, t)
	# La ola grande rompe contra el muro y se ve desde el coche.
	golpe_ola.visible = v.ola.t > -2.5 and v.ola.t < 2.4 and absf(v.ola.s - s) < 120.0
	if golpe_ola.visible:
		golpe_ola.position = Trazado.mundo(v.ola.s, -8.4, 4.2)
		golpe_ola.rotation.y = -Trazado.rumbo(v.ola.s) + PI * 0.5 - 0.35
		ola_grande.set_shader_parameter("reloj", 0.0)
		ola_grande.set_shader_parameter("fase_fija", clampf((v.ola.t + 2.5) / 4.9, 0.0, 1.0))
		ola_grande.set_shader_parameter("fuerza", 0.6 + 0.6 * v.ola.fuerza)


func _coches(v, p: Dictionary) -> void:
	var lista := []
	if v.rojo.activo:
		lista.append([v.rojo, p.rojo_s, p.rojo_x, p.rojo_rumbo])
	for o in v.otros:
		if o.activo:
			lista.append([o, o.s, o.x, o.rumbo()])
	var libres := autos.slice(1)
	for auto in autos:
		auto.nodo.visible = false
	var rojo_pos := Vector2(-999, -999)
	var rojo_luz := 0.0
	for item in lista:
		var c = item[0]
		var auto: Dictionary
		if c.modelo == "chevrolet":
			auto = autos[0]
		elif libres.size() > 0:
			auto = libres.pop_front()
		else:
			continue
		var s: float = item[1]
		var x: float = item[2]
		if absf(s - p.s) > 300.0:
			continue
		auto.nodo.visible = true
		auto.nodo.position = Trazado.mundo(s, x, 0.0)
		auto.nodo.rotation.y = -item[3]
		var luz: float = c.luz_trasera()
		auto.pilotos.set_shader_parameter("brillo", 0.25 + luz * 1.1)
		if auto.zaga:
			auto.zaga.set_shader_parameter("visibilidad", 1.0)
			auto.zaga.set_shader_parameter("luz", v.largas)
			auto.zaga.set_shader_parameter("freno", luz)
		if c == v.rojo:
			rojo_pos = Vector2(Trazado.centro(s) + x, s)
			rojo_luz = luz
		for hijo in auto.nodo.get_children():
			if (
				hijo is MeshInstance3D
				and hijo.material_override is ShaderMaterial
				and hijo.material_override.shader.resource_path.ends_with("carroceria.gdshader")
			):
				_iluminar(hijo.material_override, v)
	asfalto.set_shader_parameter("carro", 1.0 if rojo_pos.y > -900.0 else 0.0)
	asfalto.set_shader_parameter("coche", rojo_pos)
	asfalto.set_shader_parameter("freno", rojo_luz)


func _iluminar(mat: ShaderMaterial, v) -> void:
	mat.set_shader_parameter("faroles", v.corriente)
	mat.set_shader_parameter("altas", v.largas)
	mat.set_shader_parameter("faro_pos", asfalto.get_shader_parameter("faro_pos"))
	mat.set_shader_parameter("faro_dir", asfalto.get_shader_parameter("faro_dir"))
	mat.set_shader_parameter("apagon", v.apagon)


func _charcos(v, s: float) -> void:
	# Baches y charcos cercanos, en el mismo sistema (s, x) de las colisiones.
	var zonas := []
	for b in v.baches:
		zonas.append(Vector4(b.s, b.x, b.rs, -b.rx))
	var cercanos: Array = v.charcos.duplicate()
	cercanos.sort_custom(func(a, b): return absf(a.s - s) < absf(b.s - s))
	for ch in cercanos:
		if zonas.size() >= MAX_CHARCOS:
			break
		zonas.append(Vector4(ch.s, ch.x, ch.rs, ch.rx))
	var lista := PackedVector4Array()
	for z in zonas:
		lista.append(z)
	while lista.size() < MAX_CHARCOS:
		lista.append(Vector4(-9999, 0, 1, 1))
	asfalto.set_shader_parameter("zonas", lista)


func _lugares(v, t: float) -> void:
	cine.visible = v.cine.s > 0.0 and absf(v.cine.s - v.coche.s) < 300.0
	if cine.visible:
		_colocar(cine, v.cine.s, 10.0)
		var parpadeo: float = (
			v.cine.parpadeo * (0.5 + 0.5 * signf(sin(t * 7.3) + sin(t * 2.1) * 0.8))
		)
		cine_mat.set_shader_parameter(
			"luz", clampf(v.cine.luz * (1.0 - v.cine.parpadeo * 0.5) + parpadeo * 0.6, 0.0, 1.0)
		)
		cine_mat.set_shader_parameter("epoca", v.epoca)
	_iluminar_fachada(cine_mat, v)
	var e: float = v.lugares.get("esquina", -1.0)
	esquina.visible = e > 0.0
	bici.visible = e > 0.0
	if esquina.visible:
		_colocar(esquina, e, 10.0)
		_colocar(bici, e + 4.0, 9.85)
		esquina_mat.set_shader_parameter("luz", v.esquina_luz)
		esquina_luz.set_shader_parameter("brillo", v.esquina_luz)
		_iluminar_fachada(esquina_mat, v)
	var k: float = v.lugares.get("casa", -1.0)
	casa.visible = k > 0.0
	if casa.visible:
		_colocar(casa, k, 10.0)
		casa_mat.set_shader_parameter("luz", v.casa_luz)
		casa_luz.set_shader_parameter("brillo", v.casa_luz * 1.4)
		_iluminar_fachada(casa_mat, v)
	# La parada de guagua es una referencia fija del recorrido.
	var sp := 176.0 if not v.corta else 120.0
	parada.visible = absf(sp - v.coche.s) < 260.0
	_colocar(parada, sp, 8.55)
	for hijo in parada.get_children():
		_iluminar(hijo.material_override, v)
	for hijo in bici.get_children():
		_iluminar(hijo.material_override, v)
	isleta.visible = v.isletas.size() > 0
	if isleta.visible:
		var i: Dictionary = v.isletas[0]
		_colocar(isleta, i.s - i.largo * 0.5 - 1.0, i.x)
		for n in conos.size():
			var sc: float = i.s - i.largo * 0.5 + n * i.largo / (conos.size() - 1)
			conos[n].position = Trazado.mundo(sc, i.x, 0.31) - isleta.position
			conos[n].position = conos[n].position.rotated(Vector3.UP, -isleta.rotation.y)
			_iluminar(conos[n].material_override, v)
		baliza.set_shader_parameter("brillo", float(fmod(t * 1.4, 1.0) < 0.5))


func _iluminar_fachada(mat: ShaderMaterial, v) -> void:
	mat.set_shader_parameter("faroles", v.corriente)
	mat.set_shader_parameter("altas", v.largas)
	mat.set_shader_parameter("faro_pos", asfalto.get_shader_parameter("faro_pos"))
	mat.set_shader_parameter("faro_dir", asfalto.get_shader_parameter("faro_dir"))
