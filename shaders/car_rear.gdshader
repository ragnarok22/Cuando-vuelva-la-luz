shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D car_texture : filter_linear_mipmap,repeat_disable;
uniform float visibility = 1.;
uniform float light_level;
// Illuminate the painted tail lights on the original rear texture when braking.
uniform float brake_pressure;
void fragment(){
    vec3 a=texture(car_texture,UV).rgb;
    float green=a.g-max(a.r,a.b);
    float mask_value=1.-smoothstep(.012,.23,green);
    a.g=min(a.g,max(a.r,a.b));
    float tail_lights=1.-smoothstep(.038,.084,length((vec2(abs(UV.x-.5),UV.y)-vec2(.34,.55))*vec2(1.55,1.)));
    ALBEDO=a*(.70+.36*light_level)+vec3(1.,.11,.03)*tail_lights*(.35+brake_pressure*1.4);
    ALPHA = visibility*mask_value;
}
