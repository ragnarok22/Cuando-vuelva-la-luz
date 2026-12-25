shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
uniform sampler2D sky : filter_linear,repeat_disable;
uniform float clock;
uniform float moon;
uniform float era;
uniform float turn;
uniform float pitch_offset;
uniform float zoom;
uniform float progress_s;
void fragment(){
    vec2 pos = (UV-.5)/zoom+.5;
    vec2 uv = vec2(.554+(pos.x-.50)*1.22+turn*.54, .776+(pos.y-.469)*1.66+pitch_offset*1.02);
    uv.x=abs(uv.x); uv.y=abs(uv.y); float h=uv.y-.775;
    vec2 wave=vec2(sin(uv.y*91.+clock*2.3+uv.x*63.),sin(uv.x*79.-clock*2.6+uv.y*171.));
    if(h>0.){
        uv+= (wave*vec2(.003,.0031)+vec2(.011*sin(h*136.-clock),.002*sin(h*329.-progress_s*.46)))*smoothstep(.0,.09,h);
    }
    vec3 night=texture(sky,uv).rgb;
    float halo=length((uv-vec2(.221,.275))*vec2(2.4,1.));
    vec3 crimson=night*vec3(2.36,.34,.23)+vec3(.34,.032,.012)*exp(-halo*8.);
    night=mix(night,crimson,moon*(.26+.74*(1.-smoothstep(.0,.45,halo))));
    night+=moon*vec3(.25,.025,.006)*smoothstep(.774,.80,uv.y)*exp(-abs(uv.x-.225)*16.);
    float headlight=length((uv-vec2(.438,.688))*vec2(2.4,1.));
    night+=vec3(.68,.54,.37)*exp(-headlight*68.)*pow(.5+.5*sin(clock*1.79),6.);
    night+=vec3(.019,.024,.027);
    ALBEDO=night*vec3(1.05,1.,.976)+era*vec3(.048,.025,.003);
}
