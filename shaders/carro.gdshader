shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D auto_tex : filter_linear_mipmap,repeat_disable;
uniform float visibilidad = 1.;
uniform float luz;
// Luces de freno: encienden los pilotos pintados de la zaga original.
uniform float freno;
void fragment(){
    vec3 a=texture(auto_tex,UV).rgb;
    float verde=a.g-max(a.r,a.b);
    float mascara=1.-smoothstep(.012,.23,verde);
    a.g=min(a.g,max(a.r,a.b));
    float pilotos=1.-smoothstep(.038,.084,length((vec2(abs(UV.x-.5),UV.y)-vec2(.34,.55))*vec2(1.55,1.)));
    ALBEDO=a*(.70+.36*luz)+vec3(1.,.11,.03)*pilotos*(.35+freno*1.4);
    ALPHA = visibilidad*mascara;
}
