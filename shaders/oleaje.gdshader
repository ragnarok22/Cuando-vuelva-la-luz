shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled,blend_add;
uniform sampler2D espuma : filter_linear_mipmap,repeat_disable;
uniform float reloj;
// La ola del suceso fija su fase desde la simulación.
uniform float fase_fija = -1.;
uniform float fuerza = 1.;
void fragment(){
    float fase = fase_fija >= 0. ? fase_fija : fract(reloj*.235+MODEL_MATRIX[3].z*.128);
    float altura=pow(sin(fase*3.141593),1.24);
    vec2 p = UV;
    p.y=1.-(1.-p.y)/(.10+.94*altura);
    p.x+=sin(p.y*17.+fase*4.)*.014;
    vec2 uv=mix(vec2(.092,.268),vec2(.303,.515),p);
    vec3 col=texture(espuma,uv).rgb;
    float m = smoothstep(.0,.13,p.x)*(1.-smoothstep(.80,1.,p.x))*smoothstep(.0,.24,p.y)*(1.-smoothstep(.89,1.,p.y));
    float espuma_viva=max(.0,col.b-.194)*2.3;
    ALBEDO=vec3(.72,.81,.98)*espuma_viva*fuerza;
    ALPHA=m*altura*(1.-smoothstep(31.,78.,length(VERTEX)));
}
