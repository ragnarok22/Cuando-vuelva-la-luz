shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Chapa y piezas sencillas con la misma luz falsa que la calle:
// luna fría, farolas ámbar por cuadra y el haz de los faros del Chevrolet.
uniform vec4 color : source_color = vec4(.3,.05,.05,1.);
uniform float faroles = 1.;
uniform vec2 apagon = vec2(1e9, 1e9);
uniform float altas = 0.;
uniform vec2 faro_pos;
uniform vec2 faro_dir = vec2(0., 1.);
varying vec3 punto;
varying vec3 normal_mundo;
void vertex(){
    punto = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.)).xyz);
}
void fragment(){
    float z = -punto.z;
    float dz = mod(z-30.+16.,32.)-16.;
    float lamp = faroles*(1.-step(apagon.x, z-dz)*step(z-dz, apagon.y));
    vec3 n = normal_mundo;
    float luna = .16 + .14*max(n.y, 0.);
    float farola = lamp*1.6/(1.+dz*dz*.035)*(.35+.65*max(n.y,0.)+.3*max(n.x,0.));
    vec2 p = vec2(punto.x, z) - faro_pos;
    float a = dot(p, faro_dir);
    float l = dot(p, vec2(faro_dir.y, -faro_dir.x));
    float haz = smoothstep(.5, 3., a)*(1.-smoothstep(16.+altas*20., 38.+altas*30., a))*(1.-smoothstep(1.2+a*.2, 2.4+a*.42, abs(l)));
    float cara = max(dot(n, -vec3(faro_dir.x, 0., -faro_dir.y)), 0.);
    vec3 c = color.rgb*(vec3(.55,.62,.8)*luna + vec3(1.,.62,.32)*farola + vec3(1.,.95,.85)*haz*cara*(1.2+altas*1.6));
    // Brillo de chapa mojada en las caras altas.
    c += vec3(.05,.055,.06)*pow(max(n.y,0.),6.)*(.4+farola);
    float d = length(VERTEX);
    c = mix(c, vec3(.078,.102,.14), min(1., smoothstep(17.,245.,d)*.91));
    ALBEDO = c;
}
