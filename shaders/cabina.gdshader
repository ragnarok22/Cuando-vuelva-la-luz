shader_type canvas_item;
render_mode unshaded;
// capa 0: tablero fijo y retrovisor (aguja, espejo). capa 1: aro, cubo y manos.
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
float linea(vec2 p,vec2 a,vec2 b){
    vec2 ba=b-a;
    return length(p-a-ba*clamp(dot(p-a,ba)/dot(ba,ba),0.,1.));
}
void fragment(){
    vec2 p=UV*vec2(1672.,941.);
    vec4 base=texture(TEXTURE,UV);
    vec3 color=base.rgb;
    if(capa==0 && p.x>843. && p.y<274. && p.x<1366.){
        float recorte = smoothstep(79.,97.,p.y)*(1.-smoothstep(252.,259.,p.y));
        vec3 sin_nino = texture(vacio,UV).rgb;
        vec3 reflejo=mix(sin_nino,color,presencia);
        // Farolas que quedan atrás: se alejan hacia el fondo del espejo y encogen.
        float nino = smoothstep(.04,.16,length(color-sin_nino))*presencia;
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
