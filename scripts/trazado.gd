extends RefCounted
## Trazado único del Malecón. Malla, carriles, tráfico, faros, reflejos y
## colisiones leen de aquí. El shader recibe los mismos coeficientes.
##
## Coordenadas: s es el avance (−z del mundo) y x el desplazamiento horizontal
## respecto al eje. El eje vale centro(s), así que un punto del mundo es
## (centro(s) + x, h, −s). Un rumbo φ apunta hacia (sin φ, −cos φ) en XZ, es decir,
## (sin φ, cos φ) en (X, s). φ positivo gira hacia los portales.

const AMPLITUD := Vector3(5.4, 2.0, 2.6)
const FRECUENCIA := Vector3(0.013, 0.024, 0.035)
const FASE := Vector3(0.0, 0.0, 3.6)

## Cara interior del muro del mar y bordillo de los portales, tomados de la malla.
const MURO := -6.55
const BORDILLO := 7.45
## Líneas pintadas por habana.gdshader: bordes continuos y discontinuas.
const LINEA_MURO := -4.86
const LINEA_PORTAL := 6.79
const DIVISORIAS := [-3.32, 0.32, 3.96]
## Centros de carril: junto al mar, central y junto a los portales.
const CARRIL_MAR := -1.5
const CARRIL_CENTRO := 2.14
const CARRIL_PORTAL := 5.37
const CARRILES := [CARRIL_MAR, CARRIL_CENTRO, CARRIL_PORTAL]
## Farolas: una cada 32 m, en la acera de los portales.
const FAROLA_X := 7.76
const FAROLA_PASO := 32.0
const FAROLA_FASE := 30.0
const CUADRA := 64.0


static func centro(s: float) -> float:
	return (
		AMPLITUD.x * sin(FRECUENCIA.x * s + FASE.x)
		+ AMPLITUD.y * sin(FRECUENCIA.y * s + FASE.y)
		+ AMPLITUD.z * sin(FRECUENCIA.z * s + FASE.z)
	)


## dX/ds del eje.
static func pendiente(s: float) -> float:
	return (
		AMPLITUD.x * FRECUENCIA.x * cos(FRECUENCIA.x * s + FASE.x)
		+ AMPLITUD.y * FRECUENCIA.y * cos(FRECUENCIA.y * s + FASE.y)
		+ AMPLITUD.z * FRECUENCIA.z * cos(FRECUENCIA.z * s + FASE.z)
	)


static func segunda(s: float) -> float:
	return -(
		AMPLITUD.x * FRECUENCIA.x * FRECUENCIA.x * sin(FRECUENCIA.x * s + FASE.x)
		+ AMPLITUD.y * FRECUENCIA.y * FRECUENCIA.y * sin(FRECUENCIA.y * s + FASE.y)
		+ AMPLITUD.z * FRECUENCIA.z * FRECUENCIA.z * sin(FRECUENCIA.z * s + FASE.z)
	)


## Rumbo de la tangente en s.
static func rumbo(s: float) -> float:
	return atan(pendiente(s))


## Curvatura con signo: positiva cuando la calle gira hacia los portales.
static func curvatura(s: float) -> float:
	var p := pendiente(s)
	return segunda(s) / pow(1.0 + p * p, 1.5)


static func mundo(s: float, x: float, h := 0.0) -> Vector3:
	return Vector3(centro(s) + x, h, -s)


## Coordenadas de carretera (s, x) de un punto plano (X, s).
static func local(p: Vector2) -> Vector2:
	return Vector2(p.y, p.x - centro(p.y))


static func carril_mas_cercano(x: float) -> int:
	var mejor := 0
	for i in CARRILES.size():
		if absf(x - CARRILES[i]) < absf(x - CARRILES[mejor]):
			mejor = i
	return mejor


## Uniformes para los shaders: misma fórmula, sin copiar números.
static func uniformes(material: ShaderMaterial) -> void:
	material.set_shader_parameter("curva_amp", AMPLITUD)
	material.set_shader_parameter("curva_frec", FRECUENCIA)
	material.set_shader_parameter("curva_fase", FASE)
