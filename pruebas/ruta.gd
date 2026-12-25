extends SceneTree
# Pruebas deterministas de los 15 sucesos, éxito, errores y duración.
const Viaje=preload("res://scripts/viaje.gd")
var fallos:=0
var pruebas:=0
func comprobar(ok:bool,detalle:String) -> void:
    pruebas+=1
    if not ok:
        fallos+=1
        printerr("FALLO ",detalle)

func simular(rapida:bool,hz:float,acelera:bool) -> void:
    var ruta=Viaje.new()
    ruta.iniciar(rapida)
    var dt:=1./hz
    var registros:={}
    var vistos:=0
    while ruta.estado!=Viaje.Estado.FIN and ruta.reloj<790.0:
        ruta.avanzar(dt,acelera,false,0.)
        if ruta.activa:
            var k=ruta.vuelta*3+ruta.pista
            var visual=ruta.objetivo_visual()
            var indica=[visual.x>.5,visual.y>.5,visual.z<.5,visual.w<.5][ruta.tema()]
            if not registros.has(k):
                registros[k]=true
                vistos+=1
                comprobar(indica==ruta.anomalia(),"estado visual / %d"%k)
            if indica and ruta.ventana<.61:
                comprobar(ruta.destellar(),"destello registrado")
                comprobar(not ruta.destellar(),"evitar repetición")
        ruta.salidas.clear()
    comprobar(ruta.estado==Viaje.Estado.FIN and ruta.errores==0,"victoria")
    comprobar(vistos==15,"15 señales")
    comprobar(ruta.vuelta==4 and ruta.aciertos==3,"vuelta final")
    comprobar(absf(ruta.recorrido-ruta.longitud()*5.)<=6.,"longitud")
    if not acelera:
        comprobar(absf(ruta.reloj-(128. if rapida else 589.))<3.,"duración")
    print("Corta=",rapida,", Hz=",hz,", acelera=",acelera,", señales=",vistos,", tiempo=",ruta.crono())

func probar_error(vuelta:int,pista:int) -> void:
    var r=Viaje.new()
    r.iniciar(true)
    r.vuelta=vuelta
    r.reiniciar_tramo()
    r.pista=pista
    r.metros=(r.salida(pista)+.01)*r.longitud()
    r.avanzar(.016,false,false,0.)
    comprobar(r.activa,"radio activa")
    if not r.anomalia(): r.destellar()
    else:
        r.metros=(r.salida(pista)+r.intervalo()+.001)*r.longitud()
        r.avanzar(.016,false,false,0.)
    comprobar(r.estado==Viaje.Estado.ERROR and r.errores==1,"castiga error")
    for _i in 37: r.avanzar(.1,false,false,0.)
    comprobar(r.estado==Viaje.Estado.RUTA and r.vuelta==vuelta and r.metros<3. and r.pista==0 and r.aciertos==0,"persiste vuelta")

func _initialize():
    for corta in [true,false]:
        for hz in [12.,30.,60.,120.]:
            simular(corta,hz,false)
            simular(corta,hz,true)
    for v in 5:
        for p in 3: probar_error(v,p)
    var r=Viaje.new()
    r.iniciar(false)
    for i in 120: r.avanzar(.05,false,false,1.)
    comprobar(r.lado==2.,"límite a la derecha")
    for i in 120: r.avanzar(.05,false,true,-1.)
    comprobar(r.velocidad==0.,"freno")
    r.destellar()
    comprobar(r.estado==Viaje.Estado.RUTA and r.errores==0,"luces libres")
    print("Comprobaciones: ",pruebas,", fallos: ",fallos)
    quit(1 if fallos else 0)
