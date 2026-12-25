shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
uniform sampler2D cielo : filter_linear,repeat_disable;
uniform float reloj;
uniform float luna;
uniform float epoca;
uniform float giro;
uniform float alza;
uniform float zoom;
uniform float avance;
void fragment(){
    vec2 pos = (UV-.5)/zoom+.5;
    vec2 uv = vec2(.554+(pos.x-.50)*1.22+giro*.54, .776+(pos.y-.469)*1.66+alza*1.02);
    uv.x=abs(uv.x); uv.y=abs(uv.y); float h=uv.y-.775;
    vec2 ola=vec2(sin(uv.y*91.+reloj*2.3+uv.x*63.),sin(uv.x*79.-reloj*2.6+uv.y*171.));
    if(h>0.){
        uv+= (ola*vec2(.003,.0031)+vec2(.011*sin(h*136.-reloj),.002*sin(h*329.-avance*.46)))*smoothstep(.0,.09,h);
    }
    vec3 noche=texture(cielo,uv).rgb;
    float halo=length((uv-vec2(.221,.275))*vec2(2.4,1.));
    vec3 carmesi=noche*vec3(2.36,.34,.23)+vec3(.34,.032,.012)*exp(-halo*8.);
    noche=mix(noche,carmesi,luna*(.26+.74*(1.-smoothstep(.0,.45,halo))));
    noche+=luna*vec3(.25,.025,.006)*smoothstep(.774,.80,uv.y)*exp(-abs(uv.x-.225)*16.);
    float faro=length((uv-vec2(.438,.688))*vec2(2.4,1.));
    noche+=vec3(.68,.54,.37)*exp(-faro*68.)*pow(.5+.5*sin(reloj*1.79),6.);
    noche+=vec3(.019,.024,.027);
    ALBEDO=noche*vec3(1.05,1.,.976)+epoca*vec3(.048,.025,.003);
}
