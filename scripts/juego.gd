extends Node
const Viaje := preload("res://scripts/viaje.gd")
const Costa := preload("res://scripts/costa.gd")
const Cabina := preload("res://scripts/cabina.gd")
const Tablero := preload("res://scripts/tablero.gd")
const Sonido := preload("res://scripts/sonido.gd")
var juego := Viaje.new()
var calle := Costa.new()
var cabina := Cabina.new()
var ui := Tablero.new()
var sonido := Sonido.new()
var pausa := false
var oculto := false
var mudo := false
var vista := Vector2.ZERO
var raton := Vector2.ZERO
var enfocar := 0.
var flash := 0.
var barrido := 3.
var ciclo := 0.
var t := 0.
var ambiente := Vector4(0.,1.,1.,1.)
var cerrando:=false
var locutor:=AudioStreamPlayer.new()
const TOMAS:=["uno","dos","tres","cuatro","cinco","fin"]
var espera:=-1.
var emision:=-1

func _ready() -> void:
    get_tree().auto_accept_quit=false
    add_child(locutor)
    add_child(calle)
    add_child(cabina)
    add_child(sonido)
    var capa := CanvasLayer.new()
    capa.layer=5
    add_child(capa)
    ui.viaje=juego
    capa.add_child(ui)
    get_window().focus_exited.connect(_sin_foco)
    _escena(0.)

func _sin_foco() -> void:
    if juego.estado==Viaje.Estado.RUTA: _pausar(true)

func _pausar(valor:bool) -> void:
    pausa=valor
    sonido.interrumpir(valor)
    locutor.stream_paused=valor
    ui.pausa=pausa
    raton=Vector2.ZERO
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if pausa else Input.MOUSE_MODE_HIDDEN

func iniciar(corta:bool) -> void:
    sonido.volver()
    locutor.stop()
    espera=-1.
    juego.iniciar(corta)
    _pausar(false)
    oculto=false
    t=0.
    barrido=3.
    ciclo=0.
    vista=Vector2.ZERO
    ambiente=juego.objetivo_visual()
    enfocar=0.
    flash=0.

func portada() -> void:
    sonido.volver()
    locutor.stop()
    espera=-1.
    juego=Viaje.new()
    ui.viaje=juego
    pausa=false
    ui.pausa=false
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    ambiente=juego.objetivo_visual()
    enfocar=0.
    flash=0.
    vista=Vector2.ZERO
    raton=Vector2.ZERO
    t=0.

func _audio() -> void:
    mudo=not mudo
    sonido.silenciar(mudo)
    locutor.volume_db=-80. if mudo else -1.2
    ui.mudo=mudo

func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        ui.puntero=event.position
        if not pausa and juego.estado==Viaje.Estado.RUTA:
            raton=(event.position/Vector2(800,450)-Vector2.ONE).clamp(Vector2(-1,-1),Vector2(1,1))
        return
    var tecla := 0
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
        if ui.SONIDO.has_point(event.position) and (juego.estado!=Viaje.Estado.RUTA or pausa):
            _audio()
            return
        if juego.estado==Viaje.Estado.RUTA and not pausa:
            tecla=KEY_SPACE
        elif ui.CARRETERA.has_point(event.position):
            tecla=KEY_ENTER
        elif ui.CORTO.has_point(event.position):
            tecla=KEY_T if juego.estado==Viaje.Estado.PORTADA else KEY_Q
    elif event is InputEventKey and event.pressed and not event.echo:
        tecla=event.keycode
        if tecla==KEY_KP_ENTER: tecla=KEY_ENTER
    if not tecla: return
    if tecla==KEY_M:
        _audio()
        return
    if tecla in [KEY_F,KEY_F11]:
        var vent:=get_window()
        vent.mode=Window.MODE_WINDOWED if vent.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
        return
    if pausa:
        if tecla in [KEY_ESCAPE, KEY_ENTER]: _pausar(false)
        if tecla==KEY_Q: portada()
        return
    match juego.estado:
        Viaje.Estado.PORTADA:
            if tecla in [KEY_ENTER,KEY_SPACE]: iniciar(false)
            if tecla==KEY_T: iniciar(true)
            if tecla==KEY_ESCAPE: _salir()
        Viaje.Estado.RUTA:
            match tecla:
                KEY_ESCAPE,KEY_P: _pausar(true)
                KEY_V: oculto=not oculto
                KEY_SPACE:
                    if juego.destellar(): flash=1.
                KEY_H: sonido.efecto("bocina")
                KEY_L:
                    if barrido>1.: _barrer()
        Viaje.Estado.ERROR:
            if tecla==KEY_ENTER: juego.reiniciar_tramo()
            if tecla==KEY_ESCAPE: portada()
        Viaje.Estado.FIN:
            if tecla==KEY_ENTER: iniciar(juego.corta)
            if tecla in [KEY_ESCAPE,KEY_Q]: portada()

func _barrer() -> void:
    barrido=0.
    ciclo=0.
    sonido.efecto("limpia")

func _process(delta:float) -> void:
    if cerrando: return
    var dt := minf(.12,delta)
    var ruta := juego.estado==Viaje.Estado.RUTA
    if not pausa:
        t+=dt
        ciclo+=dt
        barrido+=dt
        flash=move_toward(flash,0.,dt*2.52)
        var acel := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
        var freno := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
        var volante := float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
        juego.avanzar(dt,acel,freno,volante)
        if ruta and ciclo>10.9+sin(t*.41)*1.6: _barrer()
        var mirando := ruta and (Input.is_key_pressed(KEY_R) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
        enfocar=lerpf(enfocar,float(mirando),1.-exp(-dt*10.))
        raton=raton.move_toward(Vector2.ZERO,dt*.62)
        vista=vista.lerp(raton if ruta else Vector2.ZERO,1.-exp(-dt*6.))
        if juego.estado==Viaje.Estado.FIN: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        for nombre in juego.salidas:
            if nombre.begins_with("voz"):
                emision=int(nombre.right(1))
                espera=.34 if emision!=5 else .65
            else: sonido.efecto(nombre)
        if espera>=0.:
            espera-=dt
            if espera<0.: _habla(emision)
        juego.salidas.clear()
        _escena(dt)
    sonido.actualizar(juego.velocidad/Viaje.MAXIMA,1.-ambiente.z,ruta and not pausa,dt,locutor.playing)
    ui.oculto=oculto
    ui.queue_redraw()

func _escena(dt:float) -> void:
    var m := juego.metros
    var vel := juego.velocidad/Viaje.MAXIMA
    var opt := juego.objetivo_visual()
    var noche := 0.
    if juego.estado==Viaje.Estado.CRUCE: noche=.91
    if juego.estado==Viaje.Estado.ERROR: noche=.2
    if juego.estado==Viaje.Estado.RUTA: noche=clampf(1.-juego.tiempo_estado*2.4,0.,1.)
    var epoca:=float(juego.vuelta==2)
    ambiente=ambiente.lerp(opt,1.-exp(-dt*12.))
    var luces:=ambiente.z
    var lluvia:=clampf(1.-(barrido-.55)*.5,0.,1.)*clampf(barrido*3.,0.,1.)
    var angulo:=sin(PI*clampf(barrido/.94,0.,1.))
    var intensidad := smoothstep(.0,.55,flash)
    var zoom := 1.+enfocar*.24
    calle.conducir(m,t,juego.lado,vista,zoom,vel,luces,epoca,ambiente.x,ambiente.y,intensidad)
    cabina.mostrar(t,m,vel,vista,juego.lado,enfocar,luces,intensidad,ambiente.w,juego.activa,angulo,lluvia)
    ui.pulso=t
    ui.noche=noche

func _habla(indice:int) -> void:
    var nombre:String = "res://voz/"+TOMAS[indice]+".ogg"
    if ResourceLoader.exists(nombre):
        locutor.stream=load(nombre)
        locutor.volume_db=-80. if mudo else -1.2
        if sonido.con_salida: locutor.play()

func _notification(what:int) -> void:
    if what==NOTIFICATION_WM_CLOSE_REQUEST: _salir()

func _salir() -> void:
    if cerrando: return
    cerrando=true
    locutor.stop()
    sonido.detener()
    # Dos ciclos del mezclador para retirar los streams Ogg antes de cerrar el dispositivo.
    await get_tree().create_timer(.12).timeout
    get_tree().quit()
