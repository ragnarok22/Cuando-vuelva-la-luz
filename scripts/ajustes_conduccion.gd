extends Resource
## Parámetros ajustables del Chevrolet. Unidades SI: metros, segundos, radianes.
## El valor por defecto vive en datos/conduccion.tres.

@export_group("Carrocería")
@export var batalla := 2.92
@export var largo := 4.97
@export var ancho := 1.88
@export var via := 1.50
## Ojo del conductor respecto al centro del coche: izquierda, altura, avance.
@export var ojo := Vector3(-0.36, 1.69, 0.15)

@export_group("Motor")
## Aceleración disponible en cada marcha con el acelerador a fondo (m/s²).
@export var empuje := PackedFloat32Array([2.5, 1.8, 1.3])
## Velocidad a la que se sube de marcha (m/s).
@export var cambio_arriba := PackedFloat32Array([6.4, 11.6])
@export var tiempo_cambio := 0.32
## Relación total por marcha para estimar revoluciones (rpm por m/s).
@export var relacion := PackedFloat32Array([286.0, 165.0, 98.0])
@export var ralenti := 720.0
@export var velocidad_maxima := 19.6
@export var subida_pedal := 1.6
@export var bajada_pedal := 3.5

@export_group("Resistencias")
@export var rodadura := 0.16
@export var aire := 0.0011
@export var retencion := 0.42
@export var arrastre_agua := 0.9

@export_group("Freno")
@export var freno_maximo := 6.1
@export var subida_freno := 9.0
@export var bajada_freno := 6.0

@export_group("Dirección")
@export var giro_maximo := 0.52
## Por encima de esta velocidad la sensibilidad cae con el cuadrado.
@export var giro_referencia := 6.5
@export var giro_subida := 1.9
@export var giro_retorno := 2.6
## Holgura de la columna y retardo de las ruedas.
@export var holgura := 0.004
@export var retardo_ruedas := 0.07

@export_group("Agarre")
## Fracción de g disponible sobre asfalto mojado.
@export var agarre_mojado := 0.74
## Fracción del agarre que queda en un charco.
@export var agarre_charco := 0.52
## Rapidez con que la trayectoria vuelve a seguir al chasis (1/s).
@export var recuperacion := 9.0
@export var tiron_agua := 0.0065

@export_group("Choques")
## Velocidad normal (m/s) a partir de la cual un golpe deja de ser roce.
@export var roce_maximo := 2.2
## Velocidad normal (m/s) a partir de la cual hay que recuperar el coche.
@export var choque_grave := 5.2
