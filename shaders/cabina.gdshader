shader_type canvas_item;
render_mode unshaded;
// capa 0: tablero fijo y retrovisor (aguja, espejo). capa 1: aro, cubo y manos.
// capa 2: el niño del retrovisor (ojos, párpados y boca animados).
uniform int capa = 0;
uniform float paso;
uniform float faroles;
uniform float flash;
uniform float alarma;
uniform float tiempo;
uniform float espejo;
uniform float presencia;
uniform float avance;
uniform vec2 apagon = vec2(1e9, 1e9);
// Aguja: ángulo desde la vertical (radianes, horario) y eje en la ilustración.
uniform float aguja;
uniform vec2 eje = vec2(627.5, 918.);
uniform sampler2D vacio: filter_linear,repeat_disable;
uniform sampler2D original: filter_linear,repeat_disable;
// El niño: recorte en la ilustración y hueco que deja al moverse.
uniform sampler2D nino_hueco: filter_linear,repeat_disable;
uniform sampler2D nino_tex: filter_linear,repeat_disable;
uniform vec2 nino_origen = vec2(1000., 80.);
uniform vec2 nino_tam = vec2(252., 186.);
uniform vec2 ojo_izq = vec2(1097.5, 160.8);
uniform vec2 ojo_der = vec2(1148.5, 153.5);
uniform vec2 labios = vec2(1130., 205.);
uniform vec2 mirada;
uniform float parpado;
uniform float boca;
varying vec2 destino;
void vertex(){
    destino = VERTEX;
}
float linea(vec2 p,vec2 a,vec2 b){
    vec2 ba=b-a;
    return length(p-a-ba*clamp(dot(p-a,ba)/dot(ba,ba),0.,1.));
}
// Ojo con la mirada desplazada y el párpado que baja desde arriba.
vec3 ojo(vec3 color, vec2 p, vec2 centro, vec2 radio){
    vec2 q = (p - centro) / radio;
    float dentro = 1. - smoothstep(.75, 1.05, length(q));
    // El iris se desliza dentro del ojo.
    vec2 fuente = p - mirada * vec2(2.3, 1.1) * dentro;
    vec3 c = mix(color, texture(nino_tex, (fuente - nino_origen) / nino_tam).rgb, dentro);
    if(parpado < .02) return c;
    // Párpado con forma de almendra: su borde baja curvado hacia abajo.
    vec2 qz = (p - centro) / (radio * vec2(1.12, 1.35));
    float zona = 1. - smoothstep(.82, 1.04, length(qz));
    float arriba = centro.y - radio.y * 1.35;
    float borde = arriba + parpado * radio.y * 2.45 + radio.y * .45 * (1. - q.x * q.x) * parpado;
    float cubre = (1. - smoothstep(borde - .8, borde + .8, p.y)) * zona;
    // Piel del párpado: promedio de la que hay sobre el ojo, sin vetas.
    vec3 piel = vec3(0.);
    for(int k = 0; k < 5; k++){
        vec2 f = vec2(p.x + (float(k) - 2.) * 1.4, centro.y - radio.y * (1.55 + .22 * float(k)));
        piel += texture(nino_tex, (f - nino_origen) / nino_tam).rgb;
    }
    piel /= 5.;
    float bulto = .8 + .18 * (1. - clamp(length(q * vec2(1., 1.5)), 0., 1.));
    c = mix(c, piel * bulto, cubre);
    float pestana = (1. - smoothstep(0., 1.7, abs(p.y - borde))) * zona * smoothstep(.15, .6, parpado);
    c *= 1. - .62 * pestana;
    return c;
}
void fragment(){
    vec2 p=UV*vec2(1672.,941.);
    vec4 base=texture(TEXTURE,UV);
    vec3 color=base.rgb;
    if(capa==2){
        // UV es del recorte del niño; destino, del espejo (fijo) en la ilustración.
        p = UV * nino_tam + nino_origen;
        color = ojo(color, p, ojo_izq, vec2(11.5, 5.5));
        color = ojo(color, p, ojo_der, vec2(11.5, 5.5));
        // Boca: los labios se separan y asoma la oscuridad.
        vec2 qb = (p - labios) / vec2(17., 6.);
        float ancho = max(0., 1. - qb.x * qb.x);
        float abre = boca * 2.0 * ancho * step(abs(qb.x), 1.);
        if(abre > .05 && abs(qb.y) < 1.){
            float d = p.y - labios.y;
            if(abs(d) < abre){
                color = mix(color, vec3(.09, .035, .025), smoothstep(abre, abre * .4, abs(d)));
            } else {
                vec2 fuente = p - vec2(0., sign(d) * abre);
                color = texture(nino_tex, (fuente - nino_origen) / nino_tam).rgb;
            }
        }
        color += vec3(.11,.043,.014)*max(.0,paso-.33);
        color *= 1.+.135*espejo;
        // Solo dentro del cristal del espejo, que no se mueve con el niño.
        float cristal = smoothstep(95.5, 98., destino.y) * (1. - smoothstep(253.5, 256.5, destino.y));
        base.a *= cristal * presencia;
    }
    if(capa==0 && p.x>843. && p.y<274. && p.x<1366.){
        float recorte = smoothstep(79.,97.,p.y)*(1.-smoothstep(252.,259.,p.y));
        vec3 sin_nino = texture(vacio,UV).rgb;
        // Alrededor del niño se ve el asiento vacío: así su movimiento no deja huecos.
        vec2 qn = (p - nino_origen) / nino_tam;
        float hueco = texture(nino_hueco, qn).r * step(0., qn.x) * step(qn.x, 1.) * step(0., qn.y) * step(qn.y, 1.);
        vec3 reflejo=mix(sin_nino,color,presencia * (1. - hueco));
        // Farolas que quedan atrás: se alejan hacia el fondo del espejo y encogen.
        float nino = hueco * presencia;
        vec3 luces = vec3(0.);
        for(int k=0;k<4;k++){
            float lamp = floor((avance-30.)/32.)*32.+30.-32.*float(k);
            float d = avance - lamp;
            float viva = faroles*(1.-step(apagon.x, lamp)*step(lamp, apagon.y));
            float cerca = 7./(d+7.);
            vec2 sitio = vec2(1112.+210.*cerca, 150.-46.*cerca);
            float r = 3.+16.*cerca;
            luces += vec3(1.,.62,.3)*exp(-length(p-sitio)/r*2.2)*viva*(.35+.9*cerca);
        }
        reflejo += luces*(1.-nino)*recorte;
        color=mix(color,reflejo,recorte);
        color+=vec3(.11,.043,.014)*max(.0,paso-.33)*recorte;
        color*=1.+.135*espejo;
    }
    if(capa==0 && p.x>447. && p.x<800. && p.y>686. && p.y<831.){
        // Aguja calibrada con los rótulos; nace bajo el bisel cromado.
        vec2 dir=vec2(sin(aguja),-cos(aguja));
        float d=linea(p,eje+dir*112.,eje+dir*214.);
        float grosor = mix(1.1, 2.2, clamp(dot(p-eje,dir)/214., 0., 1.)*0.+.5);
        color=mix(color,vec3(.97,.40,.085),1.-smoothstep(grosor*.55,grosor*1.5,d));
        color+=vec3(.25,.08,.02)*exp(-d*.45)*.25;
    }
    float dif= .61 + faroles*.25 + paso*.36 + flash*.28;
    vec3 interior = color*vec3(dif,dif*.95+.046,dif*.89+.12);
    float radio = exp(-length((p-vec2(1280.,797.))/vec2(146.,57.))*1.8);
    float panel = exp(-length((p-vec2(636.,783.))/vec2(205.,78.))*1.8);
    interior+= (radio+panel)*vec3(.15,.073,.022)*(.65+alarma*(1.+sin(tiempo*13.)));
    interior+=vec3(.14,.072,.032)*smoothstep(.32,.85,color.r)*paso;
    interior+=vec3(.14,.117,.084)*flash*(1.-smoothstep(551.,800.,p.y));
    COLOR=vec4(interior,base.a);
}
