shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Light the bodywork and trim like the road: cool moonlight, amber streetlights
// with a circuit per block and the Chevrolet's headlight beams.
uniform vec4 color : source_color = vec4(.3,.05,.05,1.);
uniform float streetlights = 1.;
uniform vec2 blackout = vec2(1e9, 1e9);
uniform float high_beam_intensity = 0.;
uniform vec2 headlight_position;
uniform vec2 headlight_direction = vec2(0., 1.);
varying vec3 point;
varying vec3 world_normal;
void vertex(){
    point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.)).xyz);
}
void fragment(){
    float z = -point.z;
    float dz = mod(z-30.+16.,32.)-16.;
    float lamp = streetlights*(1.-step(blackout.x, z-dz)*step(z-dz, blackout.y));
    vec3 n = world_normal;
    float moon = .16 + .14*max(n.y, 0.);
    float streetlamp = lamp*1.6/(1.+dz*dz*.035)*(.35+.65*max(n.y,0.)+.3*max(n.x,0.));
    vec2 p = vec2(point.x, z) - headlight_position;
    float a = dot(p, headlight_direction);
    float l = dot(p, vec2(headlight_direction.y, -headlight_direction.x));
    float beam = smoothstep(.5, 3., a)*(1.-smoothstep(16.+high_beam_intensity*20., 38.+high_beam_intensity*30., a))*(1.-smoothstep(1.2+a*.2, 2.4+a*.42, abs(l)));
    float face = max(dot(n, -vec3(headlight_direction.x, 0., -headlight_direction.y)), 0.);
    vec3 c = color.rgb*(vec3(.55,.62,.8)*moon + vec3(1.,.62,.32)*streetlamp + vec3(1.,.95,.85)*beam*face*(1.2+high_beam_intensity*1.6));
    // Wet highlights on the upper surfaces.
    c += vec3(.05,.055,.06)*pow(max(n.y,0.),6.)*(.4+streetlamp);
    float d = length(VERTEX);
    c = mix(c, vec3(.078,.102,.14), min(1., smoothstep(17.,245.,d)*.91));
    ALBEDO = c;
}
