extends SceneTree
## Separa arte/cabina.png en capas para que el volante gire sin arrastrar el
## tablero. No modifica el original. Genera en arte/capas/:
##   tablero.png  fondo fijo; el volante, las manos y la aguja pintada se
##                rellenan con la zona vecina (relleno piramidal) y el
##                parabrisas queda transparente.
##   aro.png      aro marfil visible entre las manos.
##   cubo.png     cubo cromado y radios horizontales.
##   mano_izq.png mano, reloj y antebrazo izquierdos.
##   mano_der.png mano y antebrazo derechos.
##   nino.png     el niño del retrovisor recortado, con borde suave.
##   nino_hueco.png zona que puede quedar al descubierto cuando el niño se mueve.
## Además ajusta la elipse del aro y la imprime para scripts/cabina.gd.
##
## Uso: godot --headless --path . --script res://herramientas/capas.gd

const W := 1672
const H := 941

# Siluetas en píxeles de la ilustración.
const MANO_IZQ := [
	0,
	786,
	75,
	778,
	82,
	756,
	100,
	708,
	145,
	706,
	150,
	686,
	165,
	656,
	175,
	626,
	190,
	613,
	220,
	588,
	260,
	566,
	300,
	557,
	330,
	556,
	360,
	566,
	390,
	581,
	405,
	591,
	418,
	612,
	432,
	640,
	447,
	662,
	444,
	686,
	420,
	699,
	380,
	714,
	325,
	742,
	280,
	764,
	258,
	782,
	253,
	802,
	226,
	802,
	222,
	846,
	210,
	901,
	200,
	941,
	0,
	941
]
const MANO_DER := [
	847,
	628,
	880,
	617,
	910,
	620,
	950,
	632,
	985,
	655,
	1015,
	673,
	1032,
	693,
	1039,
	726,
	1050,
	771,
	1062,
	811,
	1085,
	841,
	1125,
	873,
	1170,
	911,
	1205,
	941,
	945,
	941,
	935,
	901,
	925,
	871,
	905,
	846,
	875,
	823,
	840,
	794,
	815,
	766,
	804,
	741,
	807,
	713,
	819,
	701,
	840,
	693,
	849,
	671,
	845,
	646
]
const ARO := [
	368,
	604,
	450,
	577,
	500,
	567,
	600,
	564,
	700,
	579,
	785,
	609,
	842,
	639,
	878,
	680,
	864,
	733,
	826,
	712,
	776,
	674,
	700,
	639,
	600,
	626,
	500,
	634,
	450,
	644,
	373,
	676
]
const CUBO := [
	228,
	852,
	470,
	846,
	512,
	836,
	560,
	831,
	620,
	829,
	690,
	833,
	742,
	841,
	978,
	851,
	978,
	941,
	228,
	941
]
const AGUJA := [546, 706, 554, 706, 598, 815, 587, 815]
# Zonas opacas de la cabina (marco, tablero y el hueco bajo la mano izquierda).
const MARCO := [
	0,
	0,
	1672,
	0,
	1672,
	68,
	1392,
	55,
	1177,
	49,
	948,
	44,
	774,
	44,
	565,
	53,
	414,
	62,
	320,
	73,
	272,
	89,
	236,
	114,
	209,
	148,
	184,
	201,
	166,
	250,
	153,
	296,
	129,
	390,
	111,
	494,
	99,
	576,
	92,
	628,
	91,
	660,
	95,
	673,
	106,
	681,
	129,
	678,
	159,
	671,
	265,
	652,
	274,
	941,
	0,
	941
]
const TABLERO := [
	390,
	941,
	394,
	606,
	430,
	591,
	545,
	574,
	658,
	563,
	759,
	556,
	948,
	551,
	1145,
	548,
	1335,
	554,
	1474,
	565,
	1598,
	582,
	1672,
	593,
	1672,
	941
]
const HUECO := [262, 653, 396, 605, 392, 941, 272, 941]
# Silueta del niño en el retrovisor (pelo, cara, cuello y hombros).
const NINO := [
	1010,
	262,
	1013,
	252,
	1020,
	236,
	1045,
	221,
	1060,
	216,
	1062,
	203,
	1058,
	190,
	1053,
	178,
	1050,
	166,
	1040,
	156,
	1033,
	140,
	1031,
	124,
	1037,
	108,
	1050,
	98,
	1070,
	91,
	1092,
	87,
	1113,
	86,
	1135,
	88,
	1157,
	91,
	1177,
	98,
	1193,
	108,
	1203,
	122,
	1204,
	138,
	1197,
	152,
	1192,
	160,
	1194,
	172,
	1186,
	183,
	1176,
	190,
	1172,
	200,
	1170,
	213,
	1180,
	217,
	1200,
	221,
	1222,
	229,
	1236,
	240,
	1243,
	252,
	1246,
	262
]
## Recorte de las capas del niño dentro de la ilustración.
const NINO_ORIGEN := Vector2i(1000, 80)
const NINO_TAM := Vector2i(252, 186)

var img: Image


func _initialize() -> void:
	img = Image.load_from_file("res://arte/cabina.png")
	img.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://arte/capas"))
	var izq := _poligono(MANO_IZQ)
	var der := _poligono(MANO_DER)
	var aro := _poligono(ARO)
	var cubo := _poligono(CUBO)
	var aguja := _poligono(AGUJA)
	# Solo el rojo de la aguja; el dorado de los rótulos se conserva.
	for i in aguja.size():
		if aguja[i]:
			var c := img.get_pixel(i % W, i / W)
			if not (c.r > c.g * 2.0 and c.r > 0.25):
				aguja[i] = 0
	aguja = _dilatar(aguja, 1)
	# El aro es marfil: claro y cálido. Se descartan el tablero y el cristal del fondo.
	for i in aro.size():
		if aro[i]:
			var c := img.get_pixel(i % W, i / W)
			if not (c.get_luminance() > 0.24 and c.r >= c.b * 0.98):
				aro[i] = 0
	aro = _cerrar(aro, 2)
	# Donde la mano toca el aro, el marfil se queda en el aro.
	for i in izq.size():
		if izq[i] and aro[i]:
			izq[i] = 0
	for i in der.size():
		if der[i] and aro[i]:
			der[i] = 0
	for i in cubo.size():
		if cubo[i] and (izq[i] or der[i]):
			cubo[i] = 0
	# Las manos no se llevan el tablero turquesa que asoma entre los dedos.
	for i in der.size():
		if der[i] or (izq[i] and i % W > 300 and i / W < 700):
			var c := img.get_pixel(i % W, i / W)
			if c.b > c.r * 1.04 and c.g > c.r:
				der[i] = 0
				izq[i] = 0
	# Junto al aro y al tablero solo se mueve la piel; el resto se queda en el fondo.
	for i in izq.size():
		var x := i % W
		var y := i / W
		var cerca_izq := x > 330 and y < 720
		var cerca_der := y < 760 or x < 830
		if (izq[i] and cerca_izq) or (der[i] and cerca_der):
			var c := img.get_pixel(x, y)
			var piel := c.r > c.b * 1.12 and c.r >= c.g * 0.98
			if not piel:
				izq[i] = 0
				der[i] = 0
	izq = _erosionar(_dilatar(izq, 2), 2)
	der = _erosionar(_dilatar(der, 2), 2)
	_guardar_capa(izq, "mano_izq", 1.2)
	_guardar_capa(der, "mano_der", 1.2)
	_guardar_capa(aro, "aro", 1.0)
	_guardar_capa(cubo, "cubo", 1.0)
	# Fondo fijo: rellena todo lo que se mueve y vuelve transparente el parabrisas.
	var hueco := PackedByteArray()
	hueco.resize(W * H)
	for i in hueco.size():
		hueco[i] = 1 if (izq[i] or der[i] or aro[i] or cubo[i]) else 0
	hueco = _dilatar(hueco, 7)
	# La aguja se rellena con un margen mínimo para no borrar el rótulo «30».
	for i in hueco.size():
		if aguja[i]:
			hueco[i] = 1
	var opaco := _poligono(MARCO)
	var tablero := _poligono(TABLERO)
	var bajo := _poligono(HUECO)
	# El relleno solo toma color de la cabina, nunca del cristal pintado.
	var desconocido := hueco.duplicate()
	for i in desconocido.size():
		if not (opaco[i] or tablero[i] or bajo[i]):
			desconocido[i] = 1
	var fondo := _pelar(hueco, desconocido)
	for i in opaco.size():
		var o := opaco[i] or tablero[i] or bajo[i]
		var c := fondo.get_pixel(i % W, i / W)
		c.a = 1.0 if o else 0.0
		fondo.set_pixel(i % W, i / W, c)
	# Devuelve los trazos dorados del «30» que cruzaba la aguja pintada.
	for y in range(712, 742):
		for x in range(543, 574):
			var o := img.get_pixel(x, y)
			if o.r > 0.3 and o.r < o.g * 1.75 and o.g > o.b * 1.3:
				var f := fondo.get_pixel(x, y)
				var k := clampf((o.get_luminance() - 0.18) * 4.0, 0.0, 1.0)
				fondo.set_pixel(x, y, f.lerp(o, k))
	fondo.save_png("res://arte/capas/tablero.png")
	_ajustar_elipse(aro)
	_nino()
	print("Capas guardadas en arte/capas/")
	quit()


func _poligono(lista: Array) -> PackedByteArray:
	var pts := PackedVector2Array()
	var minimo := Vector2(INF, INF)
	var maximo := Vector2(-INF, -INF)
	for j in range(0, lista.size(), 2):
		var p := Vector2(lista[j], lista[j + 1])
		pts.append(p)
		minimo = minimo.min(p)
		maximo = maximo.max(p)
	var m := PackedByteArray()
	m.resize(W * H)
	for y in range(maxi(0, int(minimo.y)), mini(H, int(maximo.y) + 1)):
		for x in range(maxi(0, int(minimo.x)), mini(W, int(maximo.x) + 1)):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				m[y * W + x] = 1
	return m


func _dilatar(m: PackedByteArray, r: int) -> PackedByteArray:
	var salida := m.duplicate()
	for y in H:
		for x in W:
			if m[y * W + x]:
				continue
			var cerca := false
			for dy in range(-r, r + 1):
				var yy := y + dy
				if yy < 0 or yy >= H:
					continue
				for dx in range(-r, r + 1):
					var xx := x + dx
					if xx >= 0 and xx < W and m[yy * W + xx]:
						cerca = true
						break
				if cerca:
					break
			if cerca:
				salida[y * W + x] = 1
	return salida


func _erosionar(m: PackedByteArray, r: int) -> PackedByteArray:
	var inv := PackedByteArray()
	inv.resize(m.size())
	for i in m.size():
		inv[i] = 0 if m[i] else 1
	inv = _dilatar(inv, r)
	for i in m.size():
		inv[i] = 0 if inv[i] else 1
	return inv


func _cerrar(m: PackedByteArray, r: int) -> PackedByteArray:
	return _erosionar(_dilatar(m, r), r)


## Capa RGBA con borde suavizado: el alfa es un promedio de la máscara.
## El niño y su hueco, recortados a su rectángulo.
func _nino() -> void:
	var m := _poligono(NINO)
	var alfa := _suavizar(m, 2)
	var hueco := _suavizar(_dilatar(m, 6), 3)
	var capa := Image.create(NINO_TAM.x, NINO_TAM.y, false, Image.FORMAT_RGBA8)
	var zona := Image.create(NINO_TAM.x, NINO_TAM.y, false, Image.FORMAT_L8)
	for y in NINO_TAM.y:
		for x in NINO_TAM.x:
			var i := (y + NINO_ORIGEN.y) * W + x + NINO_ORIGEN.x
			var c := img.get_pixel(x + NINO_ORIGEN.x, y + NINO_ORIGEN.y)
			c.a = alfa[i]
			capa.set_pixel(x, y, c)
			zona.set_pixel(x, y, Color(hueco[i], hueco[i], hueco[i]))
	capa.save_png("res://arte/capas/nino.png")
	zona.save_png("res://arte/capas/nino_hueco.png")


## Máscara binaria a valores 0-1 con un desenfoque de caja separable.
func _suavizar(m: PackedByteArray, r: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(W * H)
	var salida := PackedFloat32Array()
	salida.resize(W * H)
	for y in H:
		for x in W:
			var s := 0.0
			for dx in range(-r, r + 1):
				s += m[y * W + clampi(x + dx, 0, W - 1)]
			tmp[y * W + x] = s / (2 * r + 1)
	for y in H:
		for x in W:
			var s := 0.0
			for dy in range(-r, r + 1):
				s += tmp[clampi(y + dy, 0, H - 1) * W + x]
			salida[y * W + x] = s / (2 * r + 1)
	return salida


func _guardar_capa(m: PackedByteArray, nombre: String, radio: float) -> void:
	var r := int(ceil(radio))
	var capa := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var suma := PackedFloat32Array()
	suma.resize(W * H)
	# Desenfoque separable de la máscara.
	var tmp := PackedFloat32Array()
	tmp.resize(W * H)
	for y in H:
		for x in W:
			var s := 0.0
			for dx in range(-r, r + 1):
				var xx := clampi(x + dx, 0, W - 1)
				s += m[y * W + xx]
			tmp[y * W + x] = s / (2 * r + 1)
	for y in H:
		for x in W:
			var s := 0.0
			for dy in range(-r, r + 1):
				var yy := clampi(y + dy, 0, H - 1)
				s += tmp[yy * W + x]
			suma[y * W + x] = s / (2 * r + 1)
	for y in H:
		for x in W:
			var a := suma[y * W + x]
			if a <= 0.001:
				continue
			var c := img.get_pixel(x, y)
			c.a = clampf(a * 1.15, 0.0, 1.0) if m[y * W + x] else a * 0.85
			capa.set_pixel(x, y, c)
	capa.save_png("res://arte/capas/" + nombre + ".png")


## Relleno por capas de cebolla: cada anillo del hueco toma el promedio de sus
## vecinos ya conocidos, así el color avanza desde el borde sin mezclar zonas
## lejanas. El cristal del parabrisas no aporta color. Lo que no se alcance
## (huecos rodeados de cristal) queda con el relleno piramidal.
func _pelar(hueco: PackedByteArray, desconocido: PackedByteArray) -> Image:
	var base := _rellenar(desconocido)
	var col := PackedColorArray()
	col.resize(W * H)
	# 0 = conocido, 1 = hueco por rellenar, 2 = cristal (ni se usa ni se rellena).
	var estado := PackedByteArray()
	estado.resize(W * H)
	for i in W * H:
		col[i] = img.get_pixel(i % W, i / W)
		if hueco[i]:
			estado[i] = 1
		elif desconocido[i]:
			estado[i] = 2
	var vecinos := [
		Vector3i(-1, 0, 10),
		Vector3i(1, 0, 10),
		Vector3i(0, -1, 10),
		Vector3i(0, 1, 10),
		Vector3i(-1, -1, 7),
		Vector3i(1, -1, 7),
		Vector3i(-1, 1, 7),
		Vector3i(1, 1, 7)
	]
	var frente := PackedInt32Array()
	for i in W * H:
		if estado[i] == 1 and _toca(estado, i, 0):
			frente.append(i)
	var azar := RandomNumberGenerator.new()
	azar.seed = 37
	while frente.size() > 0:
		var nuevos := PackedColorArray()
		nuevos.resize(frente.size())
		for k in frente.size():
			var i := frente[k]
			var x := i % W
			var y := i / W
			var suma := Color(0, 0, 0, 0)
			var peso := 0.0
			for d in vecinos:
				var xx: int = x + d.x
				var yy: int = y + d.y
				if xx < 0 or yy < 0 or xx >= W or yy >= H:
					continue
				var j := yy * W + xx
				if estado[j] == 0:
					var c := col[j]
					suma += Color(c.r, c.g, c.b, 0.0) * float(d.z)
					peso += d.z
			var g := azar.randf_range(-0.008, 0.008)
			nuevos[k] = Color(suma.r / peso + g, suma.g / peso + g, suma.b / peso + g, 1.0)
		for k in frente.size():
			col[frente[k]] = nuevos[k]
			estado[frente[k]] = 0
		var siguiente := PackedInt32Array()
		var visto := {}
		for i in frente:
			var x := i % W
			var y := i / W
			for d in vecinos:
				var xx: int = x + d.x
				var yy: int = y + d.y
				if xx < 0 or yy < 0 or xx >= W or yy >= H:
					continue
				var j := yy * W + xx
				if estado[j] == 1 and not visto.has(j):
					visto[j] = true
					siguiente.append(j)
		frente = siguiente
	for i in W * H:
		if estado[i] == 1:
			col[i] = base.get_pixel(i % W, i / W)
	# Suaviza las vetas del relleno solo dentro del hueco.
	for pasada in 3:
		var previo := col.duplicate()
		for i in W * H:
			if not hueco[i]:
				continue
			var x := i % W
			var y := i / W
			var suma := Color(0, 0, 0, 0)
			var n := 0.0
			for dy in range(-4, 5, 2):
				for dx in range(-4, 5, 2):
					var xx := x + dx
					var yy := y + dy
					if (
						xx < 0
						or yy < 0
						or xx >= W
						or yy >= H
						or desconocido[yy * W + xx] and not hueco[yy * W + xx]
					):
						continue
					suma += previo[yy * W + xx]
					n += 1.0
			if n > 0.0:
				col[i] = suma / n
	var azar2 := RandomNumberGenerator.new()
	azar2.seed = 58
	var salida := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for i in W * H:
		var c := col[i]
		if hueco[i]:
			var g := azar2.randf_range(-0.012, 0.012)
			c = Color(c.r + g, c.g + g, c.b + g, 1.0)
		salida.set_pixel(i % W, i / W, c)
	return salida


func _toca(estado: PackedByteArray, i: int, valor: int) -> bool:
	var x := i % W
	var y := i / W
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var xx := x + dx
			var yy := y + dy
			if xx >= 0 and yy >= 0 and xx < W and yy < H and estado[yy * W + xx] == valor:
				return true
	return false


## Relleno piramidal: baja de resolución promediando lo conocido y sube
## rellenando los huecos con el nivel más grueso.
func _rellenar(hueco: PackedByteArray) -> Image:
	var niveles := []
	var w := W
	var h := H
	var col := PackedColorArray()
	col.resize(W * H)
	var peso := PackedFloat32Array()
	peso.resize(W * H)
	for i in W * H:
		var c := img.get_pixel(i % W, i / W)
		var k := 0.0 if hueco[i] else 1.0
		col[i] = Color(c.r * k, c.g * k, c.b * k, 1.0)
		peso[i] = k
	niveles.append([w, h, col, peso])
	while w > 1 or h > 1:
		var nw := maxi(1, (w + 1) / 2)
		var nh := maxi(1, (h + 1) / 2)
		var nc := PackedColorArray()
		nc.resize(nw * nh)
		var np := PackedFloat32Array()
		np.resize(nw * nh)
		for y in nh:
			for x in nw:
				var sc := Color(0, 0, 0, 0)
				var sp := 0.0
				for dy in 2:
					for dx in 2:
						var xx := mini(x * 2 + dx, w - 1)
						var yy := mini(y * 2 + dy, h - 1)
						var c: Color = col[yy * w + xx]
						var p: float = peso[yy * w + xx]
						sc += Color(c.r, c.g, c.b, 0.0)
						sp += p
				np[y * nw + x] = sp
				nc[y * nw + x] = Color(sc.r, sc.g, sc.b, 1.0)
		w = nw
		h = nh
		col = nc
		peso = np
		niveles.append([w, h, col, peso])
	# Normaliza el nivel más alto y baja rellenando.
	var arriba: Array = niveles[niveles.size() - 1]
	var normal := PackedColorArray()
	normal.resize(arriba[0] * arriba[1])
	for i in normal.size():
		var p: float = arriba[3][i]
		var c: Color = arriba[2][i]
		normal[i] = Color(c.r / maxf(p, 1e-5), c.g / maxf(p, 1e-5), c.b / maxf(p, 1e-5), 1.0)
	for n in range(niveles.size() - 2, -1, -1):
		var nivel: Array = niveles[n]
		var nw: int = nivel[0]
		var nh: int = nivel[1]
		var gw: int = niveles[n + 1][0]
		var gh: int = niveles[n + 1][1]
		var siguiente := PackedColorArray()
		siguiente.resize(nw * nh)
		for y in nh:
			for x in nw:
				var i := y * nw + x
				var p: float = nivel[3][i]
				var c: Color = nivel[2][i]
				# Muestra bilineal del nivel grueso.
				var gx := clampf((x + 0.5) / 2.0 - 0.5, 0.0, gw - 1.0)
				var gy := clampf((y + 0.5) / 2.0 - 0.5, 0.0, gh - 1.0)
				var x0 := int(gx)
				var y0 := int(gy)
				var x1 := mini(x0 + 1, gw - 1)
				var y1 := mini(y0 + 1, gh - 1)
				var fx := gx - x0
				var fy := gy - y0
				var g: Color = normal[y0 * gw + x0].lerp(normal[y0 * gw + x1], fx).lerp(
					normal[y1 * gw + x0].lerp(normal[y1 * gw + x1], fx), fy
				)
				var media := Color(
					c.r / maxf(p, 1e-5), c.g / maxf(p, 1e-5), c.b / maxf(p, 1e-5), 1.0
				)
				# Fracción conocida de la celda: cada celda del nivel n reúne 4^n píxeles.
				var k := clampf(p / pow(4.0, n), 0.0, 1.0)
				siguiente[i] = media.lerp(g, 1.0 - k) if p > 0.0 else g
		normal = siguiente
	var salida := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for i in W * H:
		salida.set_pixel(i % W, i / W, normal[i])
	return salida


## Elipse del aro con centro en el cubo: A·dx² + B·dx·dy + C·dy² = 1.
func _ajustar_elipse(aro: PackedByteArray) -> void:
	var puntos := []
	for x in range(395, 846, 6):
		var ys := []
		for y in range(540, 760):
			if aro[y * W + x]:
				ys.append(y)
		if ys.size() > 8:
			puntos.append(Vector2(x, (ys[0] + ys[ys.size() - 1]) * 0.5))
	var mejor := INF
	var resultado := []
	for cx in [616]:
		for cy in [950]:
			# Mínimos cuadrados 3×3.
			var m := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
			var b := [0.0, 0.0, 0.0]
			for p in puntos:
				var dx: float = p.x - cx
				var dy: float = p.y - cy
				var f := [dx * dx, dx * dy, dy * dy]
				for i in 3:
					b[i] += f[i]
					for j in 3:
						m[i][j] += f[i] * f[j]
			var sol := _resolver(m, b)
			if (
				sol.is_empty()
				or sol[0] <= 0.0
				or sol[2] <= 0.0
				or sol[0] * sol[2] - sol[1] * sol[1] * 0.25 <= 0.0
			):
				continue
			var error := 0.0
			for p in puntos:
				var dx: float = p.x - cx
				var dy: float = p.y - cy
				var q: float = sol[0] * dx * dx + sol[1] * dx * dy + sol[2] * dy * dy
				error += pow(sqrt(q) - 1.0, 2)
			if error < mejor:
				mejor = error
				resultado = [cx, cy, sol[0], sol[1], sol[2]]
	print("Puntos del aro: ", puntos.size())
	if resultado.is_empty():
		print("ELIPSE sin ajuste")
		return
	print(
		"ELIPSE centro=(",
		resultado[0],
		", ",
		resultado[1],
		") A=",
		resultado[2],
		" B=",
		resultado[3],
		" C=",
		resultado[4],
		" error=",
		mejor
	)


func _resolver(m: Array, b: Array) -> Array:
	var a := []
	for i in 3:
		a.append([m[i][0], m[i][1], m[i][2], b[i]])
	for c in 3:
		var piv := c
		for r in range(c + 1, 3):
			if absf(a[r][c]) > absf(a[piv][c]):
				piv = r
		if absf(a[piv][c]) < 1e-30:
			return []
		var tmp = a[c]
		a[c] = a[piv]
		a[piv] = tmp
		for r in 3:
			if r == c:
				continue
			var f: float = a[r][c] / a[c][c]
			for k in range(c, 4):
				a[r][k] -= f * a[c][k]
	return [a[0][3] / a[0][0], a[1][3] / a[1][1], a[2][3] / a[2][2]]
