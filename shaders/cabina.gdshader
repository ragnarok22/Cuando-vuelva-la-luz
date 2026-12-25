shader_type canvas_item;
render_mode unshaded;
uniform float paso;
uniform float faroles;
uniform float flash;
uniform float alarma;
uniform float kmh;
uniform float tiempo;
uniform float espejo;
uniform float presencia;
uniform sampler2D vacio: filter_linear,repeat_disable;
float linea(vec2 p,vec2 a,vec2 b){
    vec2 ba=b-a;
    return length(p-a-ba*clamp(dot(p-a,ba)/dot(ba,ba),0.,1.));
}
void fragment(){
    vec2 p=UV*vec2(1672.,941.);
    vec3 color=texture(TEXTURE,UV).rgb;
    if(p.x>843. && p.y<274. && p.x<1366.){
        float recorte = smoothstep(79.,97.,p.y)*(1.-smoothstep(252.,259.,p.y));
        vec3 reflejo=mix(texture(vacio,UV).rgb,color,presencia);
        color=mix(color,reflejo,recorte);
        color+=vec3(.11,.043,.014)*max(.0,paso-.33)*recorte;
        color*=1.+.135*espejo;
    }
    if(p.x>447. && p.x<782. && p.y>686. && p.y<831.){
        vec2 centro=vec2(613.,865.);
        float d=linea(p,vec2(564.,739.),vec2(594.,814.));
        if(d<6.5 && p.y>738. && p.y<814.)color=mix(texture(TEXTURE,UV-vec2(.0085,-.0015)).rgb,color,smoothstep(4.45,6.5,d));
        float ang=radians(-50.+kmh*.96);
        vec2 dir=vec2(sin(ang),-cos(ang));
        float aguja=linea(p,centro+dir*57.,centro+dir*137.);
        color=mix(color,vec3(.97,.40,.085),1.-smoothstep(.76,1.77,aguja));
    }
    float dif= .61 + faroles*.25 + paso*.36 + flash*.28;
    vec3 interior = color*vec3(dif,dif*.95+.046,dif*.89+.12);
    float radio = exp(-length((p-vec2(1280.,797.))/vec2(146.,57.))*1.8);
    float panel = exp(-length((p-vec2(636.,783.))/vec2(205.,78.))*1.8);
    interior+= (radio+panel)*vec3(.15,.073,.022)*(.65+alarma*(1.+sin(tiempo*13.)));
    interior+=vec3(.14,.072,.032)*smoothstep(.32,.85,color.r)*paso;
    interior+=vec3(.14,.117,.084)*flash*(1.-smoothstep(551.,800.,p.y));
    COLOR=vec4(interior,1.);
}
