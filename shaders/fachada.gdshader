shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Un portal concreto de tiendas.png: cine, heladería o la casa de la puerta verde.
// luz enciende el letrero y los faroles del portal.
uniform sampler2D tiendas : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 region = vec4(0., 0., 1., 1.);
uniform float luz = 0.;
uniform float epoca = 0.;
uniform float faroles = 1.;
uniform float altas = 0.;
uniform vec2 faro_pos;
uniform vec2 faro_dir = vec2(0., 1.);
varying vec3 punto;
void vertex(){
    punto = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment(){
    vec2 uv = region.xy + UV*region.zw;
    vec3 t = texture(tiendas, uv).rgb;
    float emite = smoothstep(.45,.95,t.r)*smoothstep(.06,.38,t.r-t.b);
    vec2 p = vec2(punto.x, -punto.z) - faro_pos;
    float a = dot(p, faro_dir);
    float haz = smoothstep(2., 8., a)*(1.-smoothstep(20.+altas*20., 45.+altas*30., a))*(1.-smoothstep(1.2, 4.+altas*3., punto.y))*(.5+altas*1.5);
    vec3 tinte = mix(vec3(.30,.36,.45), vec3(.50,.48,.46), epoca);
    vec3 base = t*(tinte*(.35+.5*faroles) + haz*.6);
    base *= 1.-.55*emite*(1.-luz);
    vec3 c = base + t*emite*luz*1.9 + vec3(1.,.55,.2)*emite*luz*.25;
    float d = length(VERTEX);
    c = mix(c, vec3(.078,.102,.14), min(1., smoothstep(17.,245.,d)*.91));
    ALBEDO = c;
}
