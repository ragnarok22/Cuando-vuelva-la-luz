extends SceneTree
var escena
var puntos := 0
var fallos := 0
func tecla(codigo):
    var ev := InputEventKey.new()
    ev.keycode=codigo
    ev.pressed=true
    escena._input(ev)

func verificar(ok:bool,texto:String):
    puntos+=1
    if not ok:
        printerr("FALLO ",texto)
        fallos+=1

func _initialize(): verificar_juego.call_deferred()

func verificar_juego():
    escena=load("res://malecon.tscn").instantiate()
    root.add_child(escena)
    current_scene=escena
    escena.set_process(false)
    var r=escena.juego
    verificar(r.estado==0,"portada")
    verificar(escena.TOMAS.size()==r.RADIO.size(),"una grabación por subtítulo")
    for toma in escena.TOMAS:
        var voz=load("res://voz/"+toma+".ogg")
        verificar(voz is AudioStreamOggVorbis and not voz.loop and voz.get_length()>0. and voz.get_length()<5.,"voz "+toma)
    tecla(KEY_T)
    verificar(r.corta and r.estado==1,"modo corto")
    tecla(KEY_M)
    verificar(escena.mudo and escena.ui.mudo,"sonido desactivado")
    tecla(KEY_M)
    tecla(KEY_L)
    verificar(escena.barrido==0.,"limpiaparabrisas")
    tecla(KEY_V)
    verificar(escena.oculto,"sin HUD")
    tecla(KEY_ESCAPE)
    escena._process(.1)
    verificar(escena.pausa and r.reloj==0.,"congelar cuando se pausa")
    tecla(KEY_ENTER)
    for i in 130: escena._process(.1)
    verificar(r.estado==2 and r.errores==1,"no dar luces en la primera señal")
    tecla(KEY_ENTER)
    verificar(r.estado==1 and r.pista==0,"repetición manual")
    var ids:={}
    for i in 1900:
        escena._process(.1)
        if r.activa and r.ventana<.58:
            ids[3*r.vuelta+r.pista]=true
            if r.anomalia(): tecla(KEY_SPACE)
        if r.estado==4: break
    verificar(ids.size()==15 and r.estado==4 and r.errores==1,"partida jugable con teclas")
    for i in 8: escena._process(.1)
    verificar(escena.locutor.stream != null and escena.locutor.stream.resource_path=="res://voz/fin.ogg" and r.narracion==r.RADIO[5],"voz y subtítulo al llegar a casa")
    tecla(KEY_ENTER)
    verificar(r.estado==1 and r.vuelta==0 and r.errores==0,"reinicio")
    tecla(KEY_ESCAPE)
    tecla(KEY_Q)
    verificar(escena.juego.estado==0,"volver al menú")
    tecla(KEY_ENTER)
    verificar(not escena.juego.corta and escena.juego.longitud()==900.,"modo largo")
    escena._sin_foco()
    verificar(escena.pausa,"pausa automática")
    print("Integración: ",puntos," comprobaciones, ",fallos," fallos")
    quit(1 if fallos else 0)
