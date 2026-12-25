shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled,blend_add;
uniform sampler2D foam : filter_linear_mipmap,repeat_disable;
uniform float clock;
// The simulation controls the phase of the story wave.
uniform float fixed_phase = -1.;
uniform float strength = 1.;
void fragment(){
    float phase = fixed_phase >= 0. ? fixed_phase : fract(clock*.235+MODEL_MATRIX[3].z*.128);
    float elevation_y=pow(sin(phase*3.141593),1.24);
    vec2 p = UV;
    p.y=1.-(1.-p.y)/(.10+.94*elevation_y);
    p.x+=sin(p.y*17.+phase*4.)*.014;
    vec2 uv=mix(vec2(.092,.268),vec2(.303,.515),p);
    vec3 col=texture(foam,uv).rgb;
    float m = smoothstep(.0,.13,p.x)*(1.-smoothstep(.80,1.,p.x))*smoothstep(.0,.24,p.y)*(1.-smoothstep(.89,1.,p.y));
    float live_foam=max(.0,col.b-.194)*2.3;
    ALBEDO=vec3(.72,.81,.98)*live_foam*strength;
    ALPHA=m*elevation_y*(1.-smoothstep(31.,78.,length(VERTEX)));
}
