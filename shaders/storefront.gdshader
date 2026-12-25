shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// One storefront from storefronts.png: cinema, ice cream shop or green door.
// light_level controls the sign and lamps at the entrance.
uniform sampler2D storefronts : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 region = vec4(0., 0., 1., 1.);
uniform float light_level = 0.;
uniform float era = 0.;
uniform float streetlights = 1.;
uniform float high_beam_intensity = 0.;
uniform vec2 headlight_position;
uniform vec2 headlight_direction = vec2(0., 1.);
varying vec3 point;
void vertex(){
    point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment(){
    vec2 uv = region.xy + UV*region.zw;
    vec3 t = texture(storefronts, uv).rgb;
    float emission_strength = smoothstep(.45,.95,t.r)*smoothstep(.06,.38,t.r-t.b);
    vec2 p = vec2(point.x, -point.z) - headlight_position;
    float a = dot(p, headlight_direction);
    float beam = smoothstep(2., 8., a)*(1.-smoothstep(20.+high_beam_intensity*20., 45.+high_beam_intensity*30., a))*(1.-smoothstep(1.2, 4.+high_beam_intensity*3., point.y))*(.5+high_beam_intensity*1.5);
    vec3 tint_color = mix(vec3(.30,.36,.45), vec3(.50,.48,.46), era);
    vec3 base = t*(tint_color*(.35+.5*streetlights) + beam*.6);
    base *= 1.-.55*emission_strength*(1.-light_level);
    vec3 c = base + t*emission_strength*light_level*1.9 + vec3(1.,.55,.2)*emission_strength*light_level*.25;
    float d = length(VERTEX);
    c = mix(c, vec3(.078,.102,.14), min(1., smoothstep(17.,245.,d)*.91));
    ALBEDO = c;
}
