shader_type canvas_item;
render_mode unshaded;
// Agua del parabrisas. La humedad crece con el tiempo desde la última pasada
// de cada escobilla sobre ese punto; las salpicaduras se suman hasta que una
// escobilla las barre. Todo se calcula en coordenadas de la ilustración.
uniform sampler2D fondo : hint_screen_texture, filter_linear,repeat_disable;
uniform float tiempo;
uniform float brillos;
uniform float lluvia;
uniform vec2 posicion;
uniform float escala;
uniform float limpia = -99.;
uniform float limpia_previa = -99.;
uniform float duracion = .94;
uniform vec2 pivote_izq = vec2(570., 578.);
uniform vec2 pivote_der = vec2(1636., 590.);
// (instante, cantidad) de la última salpicadura.
uniform vec2 salpica = vec2(-99., 0.);
float hash21(vec2 p){
    vec3 p3 = fract(vec3(p.xyx) * .1031);
    p3 += dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
vec3 gota(vec2 pix, float tam, float shift, float cae, float peso) {
    vec2 grid=pix / tam;
    grid.x+=shift;
    float col=floor(grid.x);
    grid.y-= tiempo*cae*(.4+hash21(vec2(col,shift)));
    vec2 id=floor(grid);
    vec2 p=fract(grid)-.5;
    float h=hash21(id);
    float b=hash21(id+123.);
    float a=hash21(id+57.);
    p-=vec2(b-.5,a-.5)*.79;
    p.x+=sin((tiempo*.43+h*17.)+p.y*11.)*.009;
    p.y*=(.91-.31*cae);
    float radio=.018+.067*h*h;
    float d=length(p)/radio;
    // Cada gota aparece cuando la humedad del punto supera su umbral.
    float mask=(1.-smoothstep(.56,1.08,d))*step(h*.9+.05, peso)*smoothstep(.10,.57,b);
    float reflejo=exp(-length(p/radio-vec2(.0,.38))*3.8)*1.48;
    return vec3((p/radio)*mask,reflejo*mask);
}
// Último instante en que una escobilla pasó por p (o -99 si nunca).
float pasada(vec2 p, vec2 pivote, float reposo, float giro, float radio_min, float radio_max){
    vec2 d = p - pivote;
    float r = length(d);
    if(r < radio_min || r > radio_max) return -99.;
    float a = atan(d.y, d.x);
    float f = giro > 0. ? (a - reposo) : (reposo - a);
    f = mod(f + 6.2831853, 6.2831853) / abs(giro);
    if(f > 1.) return -99.;
    float u = asin(clamp(f, 0., 1.)) / 3.1415927;
    float ida = limpia + duracion*u;
    float vuelta = limpia + duracion*(1.-u);
    if(tiempo >= vuelta) return vuelta;
    if(tiempo >= ida) return ida;
    return limpia_previa + duracion*(1.-u);
}
void fragment(){
    vec2 p=(SCREEN_UV*vec2(1600.,900.)-posicion)/escala;
    float t_izq = pasada(p, pivote_izq, -0.164, -1.72, 30., 398.);
    float t_der = pasada(p, pivote_der, 3.344, 1.73, 30., 336.);
    float ultima = max(t_izq, t_der);
    float seco = tiempo - ultima;
    float borde = 1.-smoothstep(78.,216.,p.x)+1.-smoothstep(30.,157.,p.y)+smoothstep(531.,628.,p.y);
    float humedad = clamp(seco*.11*lluvia/.55, 0., 1.)*.92 + min(1.,borde)*.1;
    // La salpicadura cubre sobre todo el lado del mar y se queda hasta que se limpia.
    float cubre = 0.;
    if(salpica.x > ultima){
        float lado = 1.-smoothstep(500., 1350., p.x + sin(p.y*.02)*60.);
        cubre = salpica.y*(.45+.55*lado)*(1.-smoothstep(4., 30., tiempo-salpica.x)*.25);
    }
    vec3 gotas=gota(p,41.,17.,.031,humedad)+gota(p,22.,5.,0.,humedad*.79)+gota(p,15.,9.,.0,humedad*min(1.,borde+.17));
    // Película de agua: deforma y lava la imagen, sin tapar del todo la calle.
    vec2 ola = vec2(sin(p.y*.045+tiempo*1.3+sin(p.x*.02)), cos(p.x*.037-tiempo*.9))*cubre;
    vec2 uv=SCREEN_UV+gotas.xy*vec2(.007,.011)+ola*vec2(.006,.009);
    vec3 luz=texture(fondo,uv).rgb;
    vec3 velo = (texture(fondo,uv+vec2(.012,.004)).rgb+texture(fondo,uv-vec2(.010,.006)).rgb+texture(fondo,uv+vec2(-.003,.015)).rgb)/3.;
    luz = mix(luz, velo*1.05+vec3(.03,.04,.05), clamp(cubre*.85, 0., .78));
    float destello=gotas.b*(.44+brillos*.85+min(1.,borde)*.59);
    luz+=vec3(.73,.84,.96)*destello;
    float halo = (1.-smoothstep(.08,.415,length((SCREEN_UV-vec2(.21,.20))*vec2(1.,.69))));
    luz+=vec3(.053,.074,.095)*halo*borde*.34;
    luz=luz*(1.-.043*min(1.,borde));
    COLOR=vec4(luz,1.);
}
