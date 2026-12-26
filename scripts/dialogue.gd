extends RefCounted
## Each key is the filename of a dry, non-looping Ogg recording in voice/<role>/.
const DRIVER := {
	"destination": "¿Por dónde te llevo, chama?",
	"watch": "Tenía un reloj como ese. Hasta la misma correa.",
	"intersection_missed": "¿Papá? ¿Por dónde se fue?",
	"cinema": "En esa esquina había un solar. ¿De dónde salió el cine?",
	"blackout": "Dicen que cuando se va la luz uno ve a los que se fueron.",
	"mijo": "Hace veinticinco años que nadie me decía «mijo».",
}

const CHILD := {
	"way": "Tú sabes el camino… tú también vivías ahí.",
	"pothole_hit": "¡Ay! Ese bache lleva ahí desde que yo era chiquito.",
	"pothole_avoided": "Lo viste a tiempo. Papá también lo esquivaba.",
	"braking_failed": "¡Cuidado! Casi nos lo llevamos.",
	"braking_success": "Ese carro frena así en la misma curva. Siempre.",
	"cinema_clue": "Por ahí, por donde estaba el cine.",
	"cinema_success": "Aquí me compraba papá el cartucho de maní.",
	"cinema_missed": "Ya no está. Como si nunca hubiera estado.",
	"repeat": "Oye, ¿no acabamos de pasar por aquí?",
	"rule": "Si un día no me ves atrás, para el carro y espérame.",
	"car": "Mi papá manejaba uno igualito al tuyo.",
	"follow_close": "No te le pegues tanto, que frena sin avisar.",
	"follow_far": "¡Que no se te pierda!",
	"follow_lost": "Se fue. Siempre se va.",
	"intersection_success": "Dobló por donde siempre. Ya sabe que lo vimos.",
	"plate": "Mira la matrícula. Ese carro lleva años en el fondo del mar.",
	"facade_success": "Mira el cartel. Está igualito.",
	"ice_cream": "Papá me compraba un helado de mantecado al salir.",
	"sunday": "Hoy es domingo. Y esa película se estrenó en el 58.",
	"stopped_car_clue": "Hay un carro parado con las luces puestas.",
	"marquee_missed": "Papá siempre paraba aquí. Siempre.",
	"wave_clue": "Las olas están brincando el muro.",
	"power": "Cuando vuelva la corriente, no mires pa’ atrás.",
	"older": "Yo me acuerdo de ti. Tú eres yo de grande.",
	"mirror_return": "Aquí estoy. No me dejes.",
	"honks": "Papá nunca llegaba callado. Avisaba dos veces, pa’ que mamá abriera.",
	"corner_clue": "La esquina de Cuqui. Papá nunca pasaba sin saludarla.",
	"corner_success": "Se encendió la luz. Todavía se acuerda de nosotros.",
	"detour_red_car": "Síguelo. Él sabe por dónde.",
	"detour_arcade": "Por aquí me traía papá cuando había cola.",
	"home_clue": "Ahí. La casa de la puerta verde.",
	"three": "Esta noche sí vamos a llegar los tres.",
	"window": "El carro no cayó al mar solo. Papá me sacó por la ventanilla.",
	"home_hint": "¿Cómo avisaba papá cuando llegaba?",
	"home_locked": "No. Todavía no es aquí.",
	"home_missed": "Te pasaste de la casa.",
	"saw": "Algo había. Yo lo vi.",
	"curve": "Otra vez la misma curva.",
	"nothing": "Ahí no había nada, chama.",
	"lights": "¿A quién le hacías luces?",
	"silence": "Papá no contestó.",
	"mirror_alone": "Te fuiste sin mí.",
	"behind": "Me quedé atrás. Como aquella vez.",
	"here": "Aquí estoy.",
}

## [fraction of lap, line] in the quiet stretches of the full journey.
const LAP_LINES := [
	[[0.6, "repeat"]],
	[[0.34, "watch"], [0.65, "plate"]],
	[[0.33, "cinema"]],
	[[0.33, "blackout"], [0.48, "power"], [0.85, "older"]],
	[[0.12, "mijo"], [0.4, "window"], [0.68, "three"]],
]

const RETRY_LINES := {
	"missed": ["repeat", "saw", "curve"],
	"false_alarm": ["nothing", "lights", "silence"],
	"alone": ["mirror_alone", "behind"],
}
