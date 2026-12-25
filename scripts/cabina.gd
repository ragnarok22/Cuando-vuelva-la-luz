extends CanvasLayer
## Cabina en capas: tablero fijo, aro y cubo que giran sobre su eje, manos que
## siguen el aro desde el codo, retrovisor y escobillas. Las capas salen de
## herramientas/capas.gd a partir de arte/cabina.png, que no se modifica.

const ARTE := preload("res://arte/cabina.png")
const TAMANO := Vector2(1672, 941)
## Elipse del aro en la ilustración: A·dx² + B·dx·dy + C·dy² = 1 alrededor del cubo.
const CENTRO_VOLANTE := Vector2(616, 950)
const ELIPSE := Vector3(5.92060167e-6, -2.03534229e-6, 7.79656793e-6)
## Giro visible máximo del volante: lo que permiten los brazos sin soltar el aro.
const GIRO_VISIBLE := deg_to_rad(26.0)
## Brazos: la mano sigue al aro y el antebrazo queda fijo donde sale del cuadro.
## [rectángulo de la capa, salida del brazo, centro de la mano]
const BRAZO_IZQ := [Rect2(0, 540, 460, 401), Vector2(40, 930), Vector2(300, 610)]
const BRAZO_DER := [Rect2(790, 600, 430, 341), Vector2(1120, 941), Vector2(930, 670)]
const CELDA := 18.0
## El niño del retrovisor: recorte (herramientas/capas.gd), cuello y cara.
const NINO_ORIGEN := Vector2(1000, 80)
const NINO_TAM := Vector2(252, 186)
const CUELLO := Vector2(1124, 228)
const CARA := Vector2(1125, 170)
const BASE_NINO := 262.0
## Velocímetro: eje de la aguja y ángulo (grados desde la vertical, horario)
## de cada rótulo pintado. La esfera salta del 30 al 50.
const EJE_AGUJA := Vector2(627.5, 918.0)
const VELOCIMETRO := [
	[0.0, -48.6],
	[10.0, -39.1],
	[20.0, -28.8],
	[30.0, -19.6],
	[50.0, -11.6],
	[60.0, -3.0],
	[70.0, 5.2],
	[80.0, 13.5],
	[90.0, 21.3],
	[100.0, 29.7],
	[110.0, 38.1],
	[120.0, 47.4]
]
const PIVOTE_IZQ := Vector2(570, 578)
const PIVOTE_DER := Vector2(1636, 590)
const BARRIDO := 0.94

var cabina := ShaderMaterial.new()
var piezas := ShaderMaterial.new()
var cristal := ShaderMaterial.new()
var lienzo := Node2D.new()
var volante := Node2D.new()
var aro: Polygon2D
var cubo: Polygon2D
var mano_izq: Polygon2D
var mano_der: Polygon2D
var _brazos := []
var nino_mat := ShaderMaterial.new()
var nino: Polygon2D
var _nino_base := PackedVector2Array()
var _nino_pesos := PackedVector3Array()
var espejo := Node2D.new()
var escobilla_izq: Polygon2D
var escobilla_der: Polygon2D
var giro := 0.0
var _e := Transform2D.IDENTITY
var _e_inv := Transform2D.IDENTITY
var _limpia := -99.0
var _limpia_previa := -99.0
var _ultimo_limpiador := 99.0
var _salpica := Vector2(-99.0, 0.0)
var _salpicadura := 0.0
var _reloj := 0.0


func pieza(
	padre: Node2D,
	pts: Array,
	origen := Vector2.ZERO,
	textura: Texture2D = ARTE,
	material_capa: Material = null
) -> Polygon2D:
	var obj := Polygon2D.new()
	var puntos := PackedVector2Array()
	var uv := PackedVector2Array()
	for j in range(0, pts.size(), 2):
		var pt := Vector2(pts[j], pts[j + 1])
		puntos.append(pt - origen)
		uv.append(pt)
	obj.polygon = puntos
	obj.uv = uv
	obj.position = origen
	obj.material = material_capa if material_capa else cabina
	obj.texture = textura
	obj.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	obj.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	obj.antialiased = true
	padre.add_child(obj)
	return obj


func _capa(
	padre: Node2D, nombre: String, origen: Vector2, margen := Rect2(0, 0, 1672, 941)
) -> Polygon2D:
	# Rectángulo de la capa; fuera de la imagen se repite el borde (brazos que salen del cuadro).
	var r := margen
	return pieza(
		padre,
		[
			r.position.x,
			r.position.y,
			r.end.x,
			r.position.y,
			r.end.x,
			r.end.y,
			r.position.x,
			r.end.y
		],
		origen,
		load("res://arte/capas/" + nombre + ".png"),
		piezas
	)


func _ready() -> void:
	layer = 1
	cabina.shader = preload("res://shaders/cabina.gdshader")
	cabina.set_shader_parameter("vacio", preload("res://arte/vacio.png"))
	cabina.set_shader_parameter("original", ARTE)
	cabina.set_shader_parameter("capa", 0)
	cabina.set_shader_parameter("eje", EJE_AGUJA)
	piezas.shader = cabina.shader
	piezas.set_shader_parameter("capa", 1)
	cristal.shader = preload("res://shaders/cristal.gdshader")
	cristal.set_shader_parameter("pivote_izq", PIVOTE_IZQ)
	cristal.set_shader_parameter("pivote_der", PIVOTE_DER)
	cristal.set_shader_parameter("duracion", BARRIDO)
	var agua := ColorRect.new()
	agua.size = Vector2(1600, 900)
	agua.material = cristal
	agua.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(agua)
	add_child(lienzo)
	# Tablero fijo con el parabrisas transparente al mundo 3D.
	pieza(
		lienzo,
		[0, 0, 1672, 0, 1672, 941, 0, 941],
		Vector2.ZERO,
		load("res://arte/capas/tablero.png")
	)
	escobilla_izq = pieza(
		lienzo,
		[
			544,
			577,
			552,
			563,
			566,
			553,
			579,
			553,
			590,
			560,
			603,
			568,
			664,
			550,
			705,
			540,
			751,
			533,
			790,
			526,
			872,
			518,
			951,
			511,
			955,
			514,
			948,
			522,
			809,
			548,
			681,
			574,
			634,
			589,
			585,
			583
		],
		PIVOTE_IZQ
	)
	escobilla_der = pieza(
		lienzo,
		[
			1647,
			590,
			1641,
			578,
			1610,
			569,
			1547,
			554,
			1491,
			542,
			1388,
			529,
			1325,
			521,
			1323,
			531,
			1440,
			553,
			1533,
			573,
			1613,
			590,
			1647,
			600
		],
		PIVOTE_DER
	)
	lienzo.add_child(espejo)
	var marco_espejo := pieza(
		espejo,
		[
			1082,
			27,
			1096,
			82,
			970,
			86,
			922,
			91,
			895,
			97,
			875,
			111,
			862,
			131,
			853,
			160,
			849,
			188,
			850,
			211,
			856,
			232,
			869,
			247,
			888,
			255,
			922,
			260,
			1041,
			264,
			1191,
			265,
			1272,
			262,
			1312,
			259,
			1331,
			253,
			1348,
			241,
			1357,
			225,
			1362,
			201,
			1360,
			167,
			1350,
			132,
			1339,
			114,
			1325,
			102,
			1306,
			95,
			1254,
			88,
			1138,
			82,
			1151,
			30
		]
	)
	marco_espejo.name = "Espejo"
	_crear_nino()
	lienzo.add_child(volante)
	cubo = _capa(volante, "cubo", Vector2.ZERO)
	aro = _capa(volante, "aro", Vector2.ZERO)
	mano_izq = _brazo("mano_izq", BRAZO_IZQ)
	mano_der = _brazo("mano_der", BRAZO_DER)
	# E lleva el círculo unidad a la elipse del aro: E = Q^(-1/2).
	var q_a := ELIPSE.x
	var q_b := ELIPSE.y * 0.5
	var q_c := ELIPSE.z
	var traza := q_a + q_c
	var dif := sqrt(pow((q_a - q_c) * 0.5, 2) + q_b * q_b)
	var l1 := traza * 0.5 + dif
	var l2 := traza * 0.5 - dif
	var v1 := Vector2(q_b, l1 - q_a).normalized() if absf(q_b) > 1e-12 else Vector2(1, 0)
	var v2 := Vector2(-v1.y, v1.x)
	var rot := Transform2D(v1, v2, Vector2.ZERO)
	var esc := Transform2D(Vector2(1.0 / sqrt(l1), 0), Vector2(0, 1.0 / sqrt(l2)), Vector2.ZERO)
	_e = rot * esc * rot.affine_inverse()
	_e_inv = _e.affine_inverse()


## Giro del volante en el plano del aro, visto en perspectiva.
func transformacion_volante(angulo: float) -> Transform2D:
	var r := Transform2D(angulo, Vector2.ZERO)
	var m := _e * r * _e_inv
	return Transform2D(0.0, CENTRO_VOLANTE) * m * Transform2D(0.0, -CENTRO_VOLANTE)


## Relieve en píxeles respecto al plano de las orejas. La línea media de la
## cara en la ilustración está un poco ladeada, con el mentón a la derecha.
func _relieve(p: Vector2) -> float:
	var d := p - CARA
	d.x -= d.y * 0.13
	var craneo := 50.0 * maxf(0.0, 1.0 - (d / Vector2(68, 119)).length_squared())
	var nariz := 14.0 * exp(-((d - Vector2(0, 12)) / Vector2(13, 20)).length_squared())
	return craneo + nariz


## Malla del niño. Por vértice: peso de cabeza, peso de cuerpo y profundidad.
func _crear_nino() -> void:
	nino_mat.shader = cabina.shader
	nino_mat.set_shader_parameter("capa", 2)
	var textura: Texture2D = load("res://arte/capas/nino.png")
	cabina.set_shader_parameter("nino_hueco", load("res://arte/capas/nino_hueco.png"))
	var celda := 6.0
	var columnas := int(ceil(NINO_TAM.x / celda))
	var filas := int(ceil(NINO_TAM.y / celda))
	var uv := PackedVector2Array()
	for j in filas + 1:
		for i in columnas + 1:
			var p := NINO_ORIGEN + Vector2(minf(i * celda, NINO_TAM.x), minf(j * celda, NINO_TAM.y))
			_nino_base.append(p)
			uv.append(p - NINO_ORIGEN)
			# El mentón gira con la cara; el cuello de la camisa sigue al torso.
			var barbilla := 226.0 - 31.0 * smoothstep(8.0, 65.0, absf(p.x - 1129.0))
			var cabeza := 1.0 - smoothstep(barbilla, barbilla + 29.0, p.y)
			# El cuerpo queda sujeto abajo, donde lo tapa el marco del espejo.
			var cuerpo := 1.0 - smoothstep(233.0, BASE_NINO + 4.0, p.y)
			_nino_pesos.append(Vector3(cabeza, cuerpo, _relieve(p)))
	var caras := []
	for j in filas:
		for i in columnas:
			var a := j * (columnas + 1) + i
			caras.append(PackedInt32Array([a, a + 1, a + columnas + 2, a + columnas + 1]))
	nino = Polygon2D.new()
	nino.name = "Nino"
	nino.polygon = _nino_base
	nino.uv = uv
	nino.polygons = caras
	nino.texture = textura
	nino.material = nino_mat
	nino.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	espejo.add_child(nino)


## Postura del niño: el cuerpo respira y se mece; la cabeza gira sobre el cuello.
func _postura_nino(p: Dictionary, suave: float) -> void:
	var cuerpo: Vector2 = p.nino_cuerpo * suave
	var cabeza: Vector2 = p.nino_cabeza * suave
	var inclina: float = p.nino_inclina * suave
	var cerca: float = p.nino_cerca * suave
	var respira: float = p.nino_respira * suave
	var giro: float = p.nino_giro * suave
	var asiente: float = p.nino_asiente * suave
	var orientacion := Basis(Vector3.UP, giro * 0.34) * Basis(Vector3.RIGHT, -asiente * 0.19)
	var rot := Transform2D(inclina, Vector2.ZERO)
	var nuca := CUELLO + cuerpo + cabeza - Vector2(0, respira * 1.35)
	var puntos := PackedVector2Array()
	puntos.resize(_nino_base.size())
	for i in _nino_base.size():
		var b := _nino_base[i]
		var w := _nino_pesos[i]
		# El pecho se ensancha y sube antes de que la cabeza termine de girar.
		var pecho := Vector2((b.x - CUELLO.x) * 0.012, -2.65) * respira
		var en_cuerpo := b + (cuerpo + pecho) * w.y
		# Proyección ortográfica: la nariz recorre más arco que las orejas.
		var local := b - CARA
		var r := orientacion * Vector3(local.x, local.y, w.z)
		var cara := CARA + Vector2(r.x, r.y)
		var en_cabeza := nuca + rot * (cara - CUELLO) * (1.0 + cerca)
		puntos[i] = en_cuerpo.lerp(en_cabeza, w.x)
	nino.polygon = puntos
	nino_mat.set_shader_parameter("giro", giro)
	nino_mat.set_shader_parameter("mirada", p.nino_mirada)
	nino_mat.set_shader_parameter("parpado", p.nino_parpado)
	nino_mat.set_shader_parameter("cejas", p.nino_cejas)
	nino_mat.set_shader_parameter("miedo", p.nino_miedo)
	nino_mat.set_shader_parameter("boca", p.nino_boca)
	nino_mat.set_shader_parameter("redondea", p.nino_redondea)


## Malla deformable del brazo: peso 0 donde sale del cuadro, 1 en la mano.
func _brazo(nombre: String, datos: Array) -> Polygon2D:
	var r: Rect2 = datos[0]
	var salida: Vector2 = datos[1]
	var mano: Vector2 = datos[2]
	var eje := mano - salida
	var columnas := int(ceil(r.size.x / CELDA))
	var filas := int(ceil(r.size.y / CELDA))
	var base := PackedVector2Array()
	var pesos := PackedFloat32Array()
	for j in filas + 1:
		for i in columnas + 1:
			var p := r.position + Vector2(minf(i * CELDA, r.size.x), minf(j * CELDA, r.size.y))
			base.append(p)
			var u := (p - salida).dot(eje) / eje.length_squared()
			pesos.append(smoothstep(0.3, 0.85, u))
	var caras := []
	for j in filas:
		for i in columnas:
			var a := j * (columnas + 1) + i
			caras.append(PackedInt32Array([a, a + 1, a + columnas + 2, a + columnas + 1]))
	var obj := Polygon2D.new()
	obj.polygon = base
	obj.uv = base
	obj.polygons = caras
	obj.texture = load("res://arte/capas/" + nombre + ".png")
	obj.material = piezas
	obj.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lienzo.add_child(obj)
	_brazos.append([obj, base, pesos])
	return obj


## La mano gira con el aro (no lo suelta) y el antebrazo se dobla hasta el borde.
func _doblar(brazo: Array, tv: Transform2D) -> void:
	var base: PackedVector2Array = brazo[1]
	var pesos: PackedFloat32Array = brazo[2]
	var puntos := PackedVector2Array()
	puntos.resize(base.size())
	for i in base.size():
		puntos[i] = base[i].lerp(tv * base[i], pesos[i])
	brazo[0].polygon = puntos


static func angulo_aguja(kmh: float) -> float:
	var v := clampf(kmh, 0.0, 120.0)
	for i in range(VELOCIMETRO.size() - 1):
		var a: Array = VELOCIMETRO[i]
		var b: Array = VELOCIMETRO[i + 1]
		if v <= b[0]:
			return deg_to_rad(lerpf(a[1], b[1], (v - a[0]) / (b[0] - a[0])))
	return deg_to_rad(VELOCIMETRO[VELOCIMETRO.size() - 1][1])


func mostrar(v, p: Dictionary, enfocar: float, temblor: float, suave: float) -> void:
	var t: float = p.t
	_reloj = t
	var s: float = p.s
	var mirada: Vector2 = p.vista
	var escala := 1.012 + enfocar * 0.45
	var centro := Vector2(836, 470.5).lerp(Vector2(1092, 326), enfocar)
	var pos := Vector2(800, 450) - centro * escala - mirada * Vector2(28, 14)
	# La cabeza se retrasa al acelerar y frenar; el salto llega con el bache.
	var cabeza: Vector2 = p.cabeza
	var sacudida := Vector2(cabeza.x * 3.0, -cabeza.y * 2.2 + p.salto * 260.0) * suave
	sacudida += (
		Vector2(0, sin(t * 31.0) * 0.18)
		* float(v.estado == 1)
		* minf(1.0, v.coche.rpm / 2000.0)
		* suave
	)
	pos += sacudida.clamp(Vector2(-14, -10), Vector2(14, 10))
	pos.y = minf(pos.y, -2.0)
	lienzo.position = pos
	lienzo.scale = Vector2.ONE * escala
	# El volante gira sobre su eje y se queda girado mientras se mantiene la dirección.
	giro = clampf(float(p.volante), -1.0, 1.0) * GIRO_VISIBLE
	var tv := transformacion_volante(giro)
	volante.transform = tv
	for brazo in _brazos:
		_doblar(brazo, tv)
	espejo.position = (
		Vector2(sin(t * 47.0), cos(t * 39.0) * 0.6) * temblor * 2.2
		+ Vector2(0, p.salto * 90.0) * suave
	)
	espejo.rotation = sin(t * 43.0) * temblor * 0.006
	# Escobillas a partir del reloj de la simulación.
	var limpiador: float = v.limpiador
	if limpiador < _ultimo_limpiador:
		_limpia_previa = _limpia
		_limpia = t - limpiador
	_ultimo_limpiador = limpiador
	var angulo := sin(PI * clampf((t - _limpia) / BARRIDO, 0.0, 1.0))
	escobilla_izq.rotation = -1.72 * angulo
	escobilla_der.rotation = 1.73 * angulo
	if v.salpicadura > _salpicadura + 0.05:
		_salpica = Vector2(t, v.salpicadura)
	_salpicadura = v.salpicadura
	# Luces de las farolas que pasan, también en el retrovisor.
	var farola: float = v.corriente
	var paso: float = farola * exp(-pow((fposmod(s + 18., 32.) - 16.) / 5.65, 2.))
	if s + 18.0 > v.apagon.x and s - 14.0 < v.apagon.y:
		paso = 0.0
	for mat in [cabina, piezas]:
		mat.set_shader_parameter("paso", paso)
		mat.set_shader_parameter("faroles", farola)
		mat.set_shader_parameter("flash", smoothstep(0.0, 0.55, v.largas))
		mat.set_shader_parameter("tiempo", t)
	cabina.set_shader_parameter("presencia", v.chico)
	_postura_nino(p, 0.6 + 0.4 * suave)
	for clave in ["paso", "faroles", "flash", "tiempo"]:
		nino_mat.set_shader_parameter(clave, cabina.get_shader_parameter(clave))
	nino_mat.set_shader_parameter("presencia", v.chico)
	nino_mat.set_shader_parameter("espejo", enfocar)
	cabina.set_shader_parameter("aguja", angulo_aguja(v.coche.kmh()))
	cabina.set_shader_parameter("espejo", enfocar)
	cabina.set_shader_parameter("avance", s)
	cabina.set_shader_parameter("apagon", v.apagon)
	cabina.set_shader_parameter("alarma", float(v.ayuda_t > 0.0) * 0.3)
	cristal.set_shader_parameter("brillos", paso + smoothstep(0.0, 0.55, v.largas))
	cristal.set_shader_parameter("tiempo", t)
	cristal.set_shader_parameter("posicion", lienzo.position)
	cristal.set_shader_parameter("escala", escala)
	cristal.set_shader_parameter("limpia", _limpia)
	cristal.set_shader_parameter("limpia_previa", _limpia_previa)
	cristal.set_shader_parameter("lluvia", v.lluvia * (0.85 + 0.3 * minf(1.0, v.coche.v / 14.0)))
	cristal.set_shader_parameter("salpica", _salpica)
