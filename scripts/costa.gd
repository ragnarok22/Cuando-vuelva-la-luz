extends Node3D
# Un tramo continuo de carretera con portales, aceras, postes y muro.
# Las coordenadas longitudinales crecen hacia -Z. Se comparten los materiales
# de todos los bloques para variar la intensidad de un circuito de una vez.
var cam := Camera3D.new()
var asfalto := ShaderMaterial.new()
var noche := ShaderMaterial.new()
var niebla := ShaderMaterial.new()
var pilotos := ShaderMaterial.new()
var ola := ShaderMaterial.new()
var auto_mat := ShaderMaterial.new()
var auto_nodo := Node3D.new()
var bloques: Array[Node3D] = []
var comercios: Array[MeshInstance3D] = []
var _p := PackedVector3Array()
var _u := PackedVector2Array()
var _id := PackedVector2Array()
var _i := PackedInt32Array()

func _ready() -> void:
    asfalto.shader = preload("res://shaders/habana.gdshader")
    asfalto.set_shader_parameter("piedra",preload("res://arte/suelo.png"))
    asfalto.set_shader_parameter("portales",preload("res://arte/portales.png"))
    asfalto.set_shader_parameter("tiendas",preload("res://arte/tiendas.png"))
    noche.shader = preload("res://shaders/cielo.gdshader")
    noche.set_shader_parameter("cielo",preload("res://arte/costa.png"))
    niebla.shader = preload("res://shaders/luz.gdshader")
    pilotos.shader = niebla.shader
    pilotos.set_shader_parameter("tono",Vector3(1.,.068,.025))
    ola.shader = preload("res://shaders/oleaje.gdshader")
    ola.set_shader_parameter("espuma",preload("res://arte/cabina.png"))
    auto_mat.shader = preload("res://shaders/carro.gdshader")
    auto_mat.set_shader_parameter("auto_tex",preload("res://arte/auto.png"))
    cam.near = .14
    cam.far = 550.
    cam.name = "Conductor"
    add_child(cam)
    cam.current = true
    cam.fov = 54.
    _plano(cam, Vector3(0,0,-398),Vector2(721.1,405.62),noche)
    add_child(auto_nodo)
    auto_nodo.name = "Chevrolet"
    _plano(auto_nodo,Vector3(0,.775,0),Vector2(2.73,1.55),auto_mat)
    for lado in [-1,1]:
        _plano(auto_nodo,Vector3(lado*.918,.705,.15),Vector2(2.35,2.35),pilotos)
    for idx in range(19):
        _barrio(idx)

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

func _curva(z: float) -> float:
    return 5.4*sin(z*.013)+2.0*sin(z*.024)

func _v(x: float,h: float,z: float) -> Vector3:
    return Vector3(_curva(z)+x,h,-z)

func _cara(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tipo: float, dato: float=0.,tex:=Rect2(0,0,1,1)) -> void:
    var n := _p.size()
    _p.append_array(PackedVector3Array([a,b,c,d]))
    _u.append_array(PackedVector2Array([tex.position,Vector2(tex.end.x,tex.position.y),tex.end,Vector2(tex.position.x,tex.end.y)]))
    for j in 4: _id.append(Vector2(tipo,dato))
    _i.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))

func _losa(x: float, x2: float, y: float, y2: float, z: float, z2: float, tipo: float, dato: float) -> void:
    _cara(_v(x,y,z2),_v(x2,y2,z2),_v(x2,y2,z),_v(x,y,z),tipo,dato,Rect2(z*.27,0,(z2-z)*.27,.55))

func _fachada(x: float,a: float,b: float,pie: float,alto: float,tipo: float,dato: float,tex: Rect2) -> void:
    _cara(_v(x,alto,b),_v(x,alto,a),_v(x,pie,a),_v(x,pie,b),tipo,dato,tex)

func _montar(barrio: Node3D) -> MeshInstance3D:
    var listas := []
    listas.resize(Mesh.ARRAY_MAX)
    listas[Mesh.ARRAY_VERTEX] = _p
    listas[Mesh.ARRAY_TEX_UV] = _u
    listas[Mesh.ARRAY_TEX_UV2] = _id
    listas[Mesh.ARRAY_INDEX] = _i
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,listas)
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
    var niveles := [0.,.21,.33,.84,.95,4.18,4.29,4.37,4.50,4.82,4.91,4.98]
    var radios := [.23,.23,.127,.117,.071,.048,.18,.093,.19,.225,.115,.032]
    for f in range(niveles.size()-1):
        for j in 8:
            var a := Vector3(cos(j*PI/4),0,sin(j*PI/4))
            var b := Vector3(cos((j+1)*PI/4),0,sin((j+1)*PI/4))
            var pie:Vector3 = centro+Vector3.UP*niveles[f]
            var alto:Vector3 = centro+Vector3.UP*niveles[f+1]
            _cara(alto+a*radios[f+1],alto+b*radios[f+1],pie+b*radios[f],pie+a*radios[f],5. if f in [7,8] else 4.)

func _barrio(idx: int) -> void:
    var barrio := Node3D.new()
    barrio.name = "Cuadra%02d"%idx
    add_child(barrio)
    bloques.append(barrio)
    var base := idx*64.
    for j in range(16):
        var s := base + j*4.
        _losa(-6.64,7.54,0.,0.,s,s+4.,0.,0.)
        _losa(-6.55,-6.55,-.1,.96,s,s+4.,1.,0.)
        _losa(-6.52,-6.52,.91,1.,s,s+4.,1.,.36)
        _losa(-7.18,-6.5,1.,1.,s,s+4.,1.,1.)
        _losa(7.45,7.45,0.,.17,s,s+4.,3.,1.)
        _losa(7.45,12.,.17,.17,s,s+4.,3.,0.)
    for j in 2:
        var s := base+j*32.
        var pos := _v(7.76,.17,s+30.)
        _poste(pos)
        _plano(barrio,pos+Vector3(0,4.59,.24),Vector2(4.6,4.6),niebla)
        var alt := 14.+fmod(idx*41.+j*19.,14.)
        _fachada(20.,s,s+32.,-.1,alt,6.,.6,Rect2(0,0,13,alt*.34))
        var agua := _plano(barrio,_v(-9.11,3.27,s+15.),Vector2(6.6,5.3),ola)
        agua.rotation.y = .05
    _montar(barrio)
    var uv_x := [0.,.217,.405,.597,.801,1.]
    for j in 10:
        var casa := (j*3+idx*4+int(j/3.))%5
        if casa==3 and ((j+idx)%4!=1 or idx==0): casa=2
        if idx==0 and j==2: casa=3
        var a := base+j*6.4
        var b := a+6.4
        var h := 12.5+fmod(idx*3.3+float(casa)*2.34,2.8)
        var x := 10.7+fmod(j*.231+idx,.59)
        var r := Rect2(uv_x[casa],0,uv_x[casa+1]-uv_x[casa],1)
        var f := x-.365
        # Recesos, salientes de piedra y balcones en relieve.
        _fachada(x,a,b,.17,h,2.,0.,r)
        _cara(_v(x,h,a),_v(x+1.1,h,a),_v(x+1.1,.17,a),_v(x,.17,a),3.,.0)
        for piso in [.365,.675]:
            var altura:float = h*piso+.17
            _losa(f,x,altura,altura,a+.04,b-.04,3.,0.)
            _fachada(f,a+.04,b-.04,altura,altura+.092,3.,0.,Rect2(0,0,1,.08))
        for col in range(3):
            var z := a+col*6.4/3.
            var ancho := .385
            var hcol := .17+h*.226
            var sep := .006 if col==0 else .0
            _fachada(x-.26,z,z+ancho,.17,hcol,2.,0.,Rect2(r.end.x-(col/3.+.061)*r.size.x-sep,.77,r.size.x*.061,.23))
            _cara(_v(x-.26,hcol,z),_v(x+.1,hcol,z),_v(x+.1,.17,z),_v(x-.26,.17,z),3.,.13)
    _montar(barrio)
    for j in 2:
        var a := base+j*32.+1.2
        if j==0 and idx%2==1: continue
        if j==1 and idx%2==0: continue
        var b := a+24.
        _fachada(9.97,a,b,.17,9.8,2.,1.,Rect2(0,0,1,1))
        _cara(_v(9.97,9.8,a),_v(11.4,9.8,a),_v(11.4,.17,a),_v(9.97,.17,a),3.,.02)
        _losa(9.96,11.19,9.8,9.8,a,b,3.,.14)
    comercios.append(_montar(barrio))

func conducir(s: float, t: float, lado: float, mira:Vector2, zoom:float, v:float, energia:float, viejo:float, luna:float, auto:float, flash:float) -> void:
    var ang := atan(5.4*.013*cos(s*.013)+2.*.024*cos(s*.024))
    var balanceo := sin(t*2.2)*.004+sin(t*16.)*.0018
    cam.position = _v(lado,1.69+balanceo+v*.011*sin(s*1.8),s)
    cam.rotation = Vector3(-.030-mira.y*.073+balanceo*.14,-ang-mira.x*.166,v*.0023*sin(s*.41))
    cam.fov = rad_to_deg(2.*atan(tan(deg_to_rad(27.))/zoom))
    # El cielo forma una cúpula distante y recorre un ángulo menor que el primer plano.
    var fondo := cam.get_child(0) as MeshInstance3D
    fondo.scale = Vector3.ONE/zoom
    noche.set_shader_parameter("giro",mira.x*.166+ang-.073)
    noche.set_shader_parameter("alza",mira.y*.073)
    noche.set_shader_parameter("zoom",zoom)
    noche.set_shader_parameter("reloj",t)
    noche.set_shader_parameter("luna",luna)
    noche.set_shader_parameter("epoca",viejo)
    noche.set_shader_parameter("avance",s)
    for idx in bloques.size():
        bloques[idx].visible = idx*64.+66.>s and idx*64.<s+286.
        comercios[idx].visible = viejo>.48 or idx%5==3 and viejo<.1 and energia>.6
    var sep := 34.+sin(s*.043+.62)*7.
    var atras := s+sep
    var cx := 4.11+sin(t*.39)*.27
    auto_nodo.position = _v(cx,.008+sin(t*7.)*.01,atras)
    auto_nodo.rotation.y = -ang
    auto_nodo.visible = auto>.01
    auto_mat.set_shader_parameter("visibilidad",auto)
    auto_mat.set_shader_parameter("luz",flash)
    pilotos.set_shader_parameter("brillo",auto)
    niebla.set_shader_parameter("brillo",energia)
    ola.set_shader_parameter("reloj",t)
    asfalto.set_shader_parameter("km",s)
    asfalto.set_shader_parameter("epoca",viejo)
    asfalto.set_shader_parameter("faroles",energia)
    asfalto.set_shader_parameter("altas",flash)
    asfalto.set_shader_parameter("carro",auto)
    asfalto.set_shader_parameter("coche",Vector2(auto_nodo.position.x,atras))
    asfalto.set_shader_parameter("reloj",t)
