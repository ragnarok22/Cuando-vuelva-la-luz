shader_type canvas_item;
render_mode unshaded;
uniform sampler2D fondo : hint_screen_texture, filter_linear,repeat_disable;
uniform float tiempo;
uniform float brillos;
uniform float giro;
uniform float barrido;
uniform float lluvia;
uniform vec2 posicion;
uniform float escala;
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
    float mask=(1.-smoothstep(.56,1.08,d))*smoothstep(.10,.57,b);
    mask*=smoothstep(.0,.25,sin(h*132.+tiempo*.47)+.33)*peso;
    float reflejo=exp(-length(p/radio-vec2(.0,.38))*3.8)*1.48;
    return vec3((p/radio)*mask,reflejo*mask);
}
void fragment(){
    vec2 p=(SCREEN_UV*vec2(1600.,900.)-posicion)/escala;
    vec3 origen=texture(fondo,SCREEN_UV).rgb;
    vec2 a=p-vec2(582.,590.);
    float zona=step(length(a),408.)*step(0.,a.x+135.);
    float borde = 1.-smoothstep(78.,216.,p.x)+1.-smoothstep(30.,157.,p.y)+smoothstep(531.,628.,p.y);
    float cantidad=lluvia*(1.-zona*barrido*.95);
    vec3 gotas=gota(p,41.,17.,.031,cantidad)+gota(p,22.,5.,0.,cantidad*.79)+gota(p,15.,9.,.0,cantidad*min(1.,borde+.17));
    vec2 uv=SCREEN_UV+gotas.xy*vec2(.007,.011);
    vec3 luz=texture(fondo,uv).rgb;
    float destello=gotas.b*(.44+brillos*.85+min(1.,borde)*.59);
    luz+=vec3(.73,.84,.96)*destello;
    float halo = (1.-smoothstep(.08,.415,length((SCREEN_UV-vec2(.21,.20))*vec2(1.,.69))));
    luz+=vec3(.053,.074,.095)*halo*borde*.34;
    luz=luz*(1.-.043*min(1.,borde));
    COLOR=vec4(luz,1.);
}
