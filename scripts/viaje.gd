extends RefCounted

# Máquina de estados independiente de los gráficos y el reloj de pared.
# Por vuelta se reciben tres mensajes. Los tres deben interpretarse bien.
enum Estado {PORTADA, RUTA, ERROR, CRUCE, FIN}
enum Tema {LUNA, CARRO, FAROL, ESPEJO}
const TITULOS := ["La misma curva", "El último botero", "Matiné del domingo", "El apagón", "De vuelta a casa"]
const RADIO := [
    "¿Me copias, mijo? Si ves algo raro, dame un cambio de luces.",
    "Fíjate bien, mi vida. Ese carro de alante es el mío.",
    "¿Te acuerdas de la matiné? ¡No nos perdíamos un domingo tú y yo!",
    "Tranquilo, mijo. Se fue la luz. Mira por el espejo.",
    "Ya estamos llegando a casa. Esta vez… no me sueltes la mano.",
    "Llegamos, mi niño. Ya puedes apagar el carro."
]
const NINO := [
    ["¿Por dónde te llevo, chama?", "Tú sabes el camino… tú también vivías ahí.", "Oye, ¿no acabamos de pasar por aquí?"],
    ["Mi papá manejaba uno igualito al tuyo.", "Tenía un reloj como ese. Hasta la misma correa.", "Mira la matrícula. Ese carro lleva años en el fondo del mar."],
    ["En esa esquina había un solar. ¿De dónde salió el cine?", "Papá me compraba un helado de mantecado al salir.", "Hoy es domingo. Y esa película se estrenó en el 58."],
    ["Dicen que cuando se va la luz uno ve a los que se fueron.", "Cuando vuelva la corriente, no mires para atrás.", "Yo me acuerdo de ti. Tú eres yo cuando sea grande."],
    ["Hace veinticinco años que nadie me decía «mijo».", "El carro no cayó al mar solo. Papá me sacó por la ventanilla.", "Esta noche sí vamos a llegar los tres."]
]
const ORDEN := [[0,0,0],[1,1,1],[2,2,2],[3,3,3],[0,3,1]]
const PRUEBAS := [[true,false,true],[false,true,true],[true,true,false],[false,true,false],[true,false,true]]
const REGLAS := ["la luna está roja", "ves el almendrón rojo", "los faroles están apagados", "el asiento de atrás está vacío"]
const RAZON := [
    ["La luna seguía blanca.", "La luna se puso roja."],
    ["La calle estaba vacía.", "El almendrón rojo estaba delante."],
    ["Los faroles seguían encendidos.", "Se apagaron los faroles."],
    ["El niño seguía en el espejo.", "El asiento estaba vacío."]
]
const RITMO := 7.75
const MAXIMA := 12.5
var estado := Estado.PORTADA
var corta := false
var vuelta := 0
var metros := 0.
var velocidad := 0.
var reloj := 0.
var recorrido := 0.
var pista := 0
var activa := false
var tiempo_estado := 0.
var errores := 0
var motivo := ""
var aciertos := 0
var marcas := [false,false,false]
var leidas := [false,false,false]
var ultima := -1
var ventana := 0.
var ultimo_aviso := ""
var ttl := 0.
var emisor := ""
var narracion := ""
var duracion_texto := 0.
var lado := 0.
var bloqueo := 0.
var salidas: Array[String] = []

func longitud() -> float:
    return 186. if corta else 900.

func fraccion() -> float:
    return metros/longitud()

func salida(i:int) -> float:
    if corta: return [.216,.487,.760][i]
    return [.122,.432,.756][i]

func intervalo() -> float:
    return .184 if corta else .136

func tema() -> int:
    return ORDEN[vuelta][mini(pista,2)]

func anomalia() -> bool:
    return PRUEBAS[vuelta][mini(pista,2)]

func iniciar(breve:bool) -> void:
    corta=breve
    vueltas_a_cero()
    reiniciar_tramo()
    salidas.append("motor")

func vueltas_a_cero() -> void:
    reloj=0.
    recorrido=0.
    vuelta=0
    errores=0
    salidas.clear()

func reiniciar_tramo() -> void:
    metros=0.
    lado=0.
    velocidad=0. if vuelta==0 and errores==0 else RITMO
    estado=Estado.RUTA
    tiempo_estado=0.
    pista=0
    ultima=-1
    activa=false
    ttl=0.
    bloqueo=0.
    marcas.fill(false)
    leidas.fill(false)
    aciertos=0
    linea("RADIO   /   630 AM",RADIO[vuelta],4.7 if corta else 6.6)
    salidas.append("radio")
    salidas.append("voz"+str(vuelta))

func linea(quien:String, texto:String, duracion:float) -> void:
    emisor=quien
    narracion=texto
    duracion_texto=duracion

func avanzar(dt:float, acelerar:bool, frenar:bool, direccion:float) -> void:
    tiempo_estado+=dt
    ttl=maxf(0.,ttl-dt)
    duracion_texto=maxf(0.,duracion_texto-dt)
    bloqueo=maxf(0.,bloqueo-dt)
    if estado==Estado.PORTADA or estado==Estado.FIN: return
    reloj+=dt
    if estado==Estado.ERROR or estado==Estado.CRUCE:
        var error := estado==Estado.ERROR
        if tiempo_estado>=(3.5 if error else 1.48):
            if not error: vuelta+=1
            reiniciar_tramo()
        return
    var objetivo := MAXIMA if acelerar else RITMO
    if frenar: objetivo=0.
    if vuelta==0 and errores==0 and tiempo_estado<1.05: objetivo=0.
    velocidad=move_toward(velocidad,objetivo,dt*(7.9 if frenar else 4.3))
    lado=clampf(lado+direccion*dt*2.0*minf(1.,velocidad/4.),-2.0,2.0)
    var ds := velocidad*dt
    metros+=ds
    recorrido+=ds
    var f := fraccion()
    if not corta:
        for i in 3:
            if f>=[.291,.598,.924][i] and not leidas[i]:
                leidas[i]=true
                linea(["BOTERO","NIÑO","NIÑO"][i] if vuelta==0 else ("BOTERO" if vuelta==4 and i==0 else "NIÑO"), NINO[vuelta][i],5.75)
                if i==2: salidas.append("golpe")
    if pista<3 and f>=salida(pista):
        if not activa:
            activa=true
            duracion_texto=0.
            ttl=0.
            salidas.append("radio")
        ventana=clampf(1.-(f-salida(pista))/intervalo(),0.,1.)
        if ventana<=0.: resolver(false)
    if metros>=longitud() and estado==Estado.RUTA:
        metros=longitud()
        tiempo_estado=0.
        velocidad=0.
        if vuelta==4:
            estado=Estado.FIN
            salidas.append("final")
            salidas.append("voz5")
            linea("PAPÁ   /   630 AM",RADIO[5],6.5)
        else:
            estado=Estado.CRUCE
            salidas.append("golpe")

func destellar() -> bool:
    if estado!=Estado.RUTA or bloqueo>0.: return false
    bloqueo=.48
    salidas.append("luces")
    if activa: resolver(true)
    elif ttl<=0.:
        ultimo_aviso="Espera la señal de la radio."
        ttl=1.45
    return true

func resolver(encendio:bool) -> void:
    var correcto := encendio==anomalia()
    activa=false
    ultima=pista
    marcas[pista]=correcto
    if correcto:
        salidas.append("acierto")
        aciertos+=1
        ultimo_aviso="Señal recibida" if encendio else "Bien. Seguimos."
        ttl=1.9 if corta else 2.7
        pista+=1
    else:
        estado=Estado.ERROR
        motivo=RAZON[tema()][int(anomalia())]+(" Había que dar luces." if anomalia() else " Había que esperar.")
        errores+=1
        velocidad=0.
        salidas.append("error")
        tiempo_estado=0.

# Los efectos duran toda la señal; el jugador puede frenar para observar.
# Entre señales vuelve el estado normal de cada época.
func objetivo_visual() -> Vector4:
    var luna:=0.
    var carro:=float(vuelta==0 or vuelta==2)
    var corriente:=float(vuelta!=3)
    var chico:=float(vuelta!=3 and estado!=Estado.FIN)
    if activa or estado==Estado.ERROR:
        var valor:=float(anomalia())
        match tema():
            Tema.LUNA: luna=valor
            Tema.CARRO: carro=valor
            Tema.FAROL: corriente=1.-valor
            Tema.ESPEJO: chico=1.-valor
    return Vector4(luna,carro,corriente,chico)

func crono() -> String:
    return "%02d:%02d" % [int(reloj/60.),int(fmod(reloj,60.))]
