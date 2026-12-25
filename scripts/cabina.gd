extends CanvasLayer

const ARTE := preload("res://arte/cabina.png")
var cabina := ShaderMaterial.new()
var cristal := ShaderMaterial.new()
var lienzo := Node2D.new()
var volante := Node2D.new()
var espejo := Node2D.new()
var escobilla_izq: Polygon2D
var escobilla_der: Polygon2D

func pieza(padre: Node2D, pts: Array, origen:=Vector2.ZERO) -> Polygon2D:
    var obj := Polygon2D.new()
    var puntos := PackedVector2Array()
    var uv := PackedVector2Array()
    for j in range(0,pts.size(),2):
        var pt:= Vector2(pts[j],pts[j+1])
        puntos.append(pt-origen)
        uv.append(pt)
    obj.polygon=puntos
    obj.uv=uv
    obj.position=origen
    obj.material=cabina
    obj.texture=ARTE
    obj.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
    obj.antialiased=true
    padre.add_child(obj)
    return obj

func _ready() -> void:
    layer=1
    cabina.shader=preload("res://shaders/cabina.gdshader")
    cabina.set_shader_parameter("vacio",preload("res://arte/vacio.png"))
    cristal.shader=preload("res://shaders/cristal.gdshader")
    var agua:= ColorRect.new()
    agua.size=Vector2(1600,900)
    agua.material=cristal
    agua.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(agua)
    add_child(lienzo)
    # Parabrisas real abierto al mundo 3D. Piezas en coordenadas de la ilustración.
    pieza(lienzo,[0,0,1672,0,1672,68,1392,55,1177,49,948,44,774,44,565,53,414,62,320,73,272,89,236,114,209,148,184,201,166,250,153,296,129,390,111,494,99,576,92,628,91,660,95,673,106,681,129,678,159,671,265,652,274,941,0,941])
    pieza(lienzo,[390,941,394,606,430,591,545,574,658,563,759,556,948,551,1145,548,1335,554,1474,565,1598,582,1672,593,1672,941])
    escobilla_izq=pieza(lienzo,[544,577,552,563,566,553,579,553,590,560,603,568,664,550,705,540,751,533,790,526,872,518,951,511,955,514,948,522,809,548,681,574,634,589,585,583],Vector2(570,578))
    escobilla_der=pieza(lienzo,[1647,590,1641,578,1610,569,1547,554,1491,542,1388,529,1325,521,1323,531,1440,553,1533,573,1613,590,1647,600],Vector2(1636,590))
    lienzo.add_child(volante)
    pieza(volante,[0,794,47,757,101,714,147,682,169,636,191,619,205,603,239,595,253,575,291,569,310,563,323,557,338,556,349,558,371,564,387,568,398,577,403,595,471,585,541,578,609,577,678,581,751,594,809,614,854,635,880,619,907,615,929,621,950,629,980,628,1004,636,1026,655,1035,678,1040,708,1050,772,1063,800,1112,868,1194,941,0,941])
    lienzo.add_child(espejo)
    pieza(espejo,[1082,27,1096,82,970,86,922,91,895,97,875,111,862,131,853,160,849,188,850,211,856,232,869,247,888,255,922,260,1041,264,1191,265,1272,262,1312,259,1331,253,1348,241,1357,225,1362,201,1360,167,1350,132,1339,114,1325,102,1306,95,1254,88,1138,82,1151,30])

func mostrar(t:float, s:float, v:float, mirada:Vector2, inclinar:float, enfocar:float, luz:float, destello:float, chico:float, senal:bool, barrido:float, limpia:float) -> void:
    var escala := 1.001+enfocar*.45
    var centro := Vector2(836,470.5).lerp(Vector2(1092,326),enfocar)
    var pos := Vector2(800,450)-centro*escala-mirada*Vector2(31,16)
    pos.y=minf(pos.y,-2.)
    var vibrar := Vector2(sin(t*1.6)*.68,sin(t*21.)*.24+sin(s*1.87)*v*1.6)
    lienzo.position=pos+vibrar
    lienzo.scale=Vector2.ONE*escala
    volante.position=Vector2(inclinar*2.,sin(t*2.2)*.85+v*.6)
    espejo.position=Vector2(sin(s*.8)*v*.63,sin(t*11.7)*.27)
    escobilla_izq.rotation=-1.72*barrido
    escobilla_der.rotation=1.73*barrido
    var paso := luz*exp(-pow((fposmod(s+18.,32.)-16.)/5.65,2.))
    cabina.set_shader_parameter("presencia",chico)
    cabina.set_shader_parameter("paso",paso)
    cabina.set_shader_parameter("faroles",luz)
    cabina.set_shader_parameter("flash",destello)
    cabina.set_shader_parameter("kmh",v*45.)
    cabina.set_shader_parameter("tiempo",t)
    cabina.set_shader_parameter("alarma",float(senal))
    cabina.set_shader_parameter("espejo",enfocar)
    cristal.set_shader_parameter("brillos",paso+destello)
    cristal.set_shader_parameter("tiempo",t)
    cristal.set_shader_parameter("posicion",lienzo.position)
    cristal.set_shader_parameter("escala",escala)
    cristal.set_shader_parameter("barrido",limpia)
    cristal.set_shader_parameter("lluvia",clampf(.68+sin(t*.47)*.14+.16*v,0.,1.))
