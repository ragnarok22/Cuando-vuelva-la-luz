// Coordinates in child.png before projecting the mesh into the mirror.
uniform sampler2D child_texture: filter_linear,repeat_disable;
uniform vec2 gaze;
uniform float turn;
uniform float eyelid;
uniform float brows;
uniform float fear;
uniform float mouth;
uniform float rounding;

vec3 eye(vec2 p, vec2 center, float side) {
    vec2 q = p - center;
    float x = q.x / 13.5;
    // Keep both eye corners fixed. Fear raises the inner brow more than
    // the outer brow, and squinting lowers it slightly.
    float weight = 1. - smoothstep(.52, 1., length((q + vec2(0., 16.)) / vec2(23., 11.)));
    float lift = brows * (2.6 - side * x * 1.3) - eyelid * .65;
    vec2 source_uv = p + vec2(side * fear, lift) * weight;
    float y = q.y + q.x * (.10 + .055 * side) - 1.65 * x * x;
    float arc = max(0., 1. - x * x);
    float zone = 1. - smoothstep(.78, 1.08, abs(x));
    float iris = zone * (1. - smoothstep(2.8, 5.9, abs(y)));
    // As the head reaches its target, the eyes compensate for part of the turn.
    source_uv -= vec2((gaze.x - turn * .3) * 4.1, gaze.y * 2.75) * iris;
    source_uv.y += (brows * .8 - gaze.y * .74) * arc * (1. - smoothstep(0., 5., abs(y + 5.5)));
    vec3 c = texture(child_texture, source_uv / child_size).rgb;
    // The upper eyelid follows the iris when the child looks down at the dashboard.
    float closure = mix(.35 * max(0., gaze.y), 1., eyelid);
    if (closure <= 0. || zone <= 0. || abs(y) > 10.) return c;

    // The lids meet below the pupil. Sample skin from the folds around this
    // eye to preserve the lighting on each side of the face.
    closure += side * .14 * closure * (1. - closure);
    float top = mix(-5.9, 3.3, closure) * arc;
    float bottom_edge = mix(5.5, 3.3, closure) * arc;
    float lid = 1. - smoothstep(top - .65, top + .65, y);
    float lower_mask = smoothstep(bottom_edge - .65, bottom_edge + .65, y);
    float mask_value = zone * smoothstep(0., .24, closure) * (1. - smoothstep(6., 9.5, abs(y)));
    vec2 edge = vec2(p.x, p.y - y);
    vec3 skin = texture(child_texture, (edge - vec2(0., 8.7)) / child_size).rgb;
    vec3 cheek = texture(child_texture, (edge + vec2(0., 8.)) / child_size).rgb;
    vec3 upper_lid = mix(skin, cheek, .38) * (.84 + .26 * arc);
    upper_lid *= 1. - .24 * exp(-abs(y - top + 4.8));
    c = mix(c, mix(upper_lid, cheek, lower_mask), mask_value * min(1., lid + lower_mask));
    float lash = 1. - smoothstep(.08, 1.95 + side * x * .38, abs(y - top));
    return c * (1. - .78 * lash * mask_value);
}

vec3 lips(vec2 p) {
    // The lips meet along a sloping curve in the artwork.
    float x = p.x - 128.3;
    float y = p.y - (125.6 - .135 * x + .005 * x * x);
    float u = x / (17. - 4.5 * rounding);
    float shape = max(0., 1. - u * u);
    float opening = (mouth * 6.4 + fear * 1.1) * shape;
    float upper_mask = -.2 * opening;
    float lower_mask = .8 * opening;
    // Jaw movement carries the chin and fades out before reaching the shirt.
    float chin_offset = mouth * 3.3 * (1. - smoothstep(11., 37., abs(x)));
    float lower_offset = mix(lower_mask, chin_offset, smoothstep(3., 15., y));
    float vertical = mix(upper_mask, lower_offset, smoothstep(-.65, .65, y - opening * .3));
    vec2 source_uv = p;
    source_uv.y -= vertical * smoothstep(-11., -4., y) * (1. - smoothstep(23., 36., y));
    source_uv.x += x * rounding * .2 * (1. - smoothstep(.58, 1., length(vec2(x / 28., y / 14.))));
    vec3 c = texture(child_texture, source_uv / child_size).rgb;
    float gap = smoothstep(-.6, .6, min(y - upper_mask, lower_mask - y)) * smoothstep(0., 1., opening);
    vec3 interior = vec3(.062, .017, .016);
    float teeth = (1. - smoothstep(.2, 1.65, y - upper_mask)) * smoothstep(1.8, 4., opening);
    interior += vec3(.31, .22, .17) * teeth * (1. - .6 * rounding);
    interior += vec3(.16, .038, .027) * smoothstep(1., 4., y);
    return mix(c, interior * (.78 + .32 * u), gap);
}

vec3 face_shader(vec3 color, vec2 p) {
    if (p.y > 46. && p.y < 94. && abs(p.x - 122.) < 50.) {
        bool left_side = p.x < 122.;
        color = eye(p, left_side ? vec2(97., 81.) : vec2(147.6, 74.), left_side ? -1. : 1.);
    }
    if (p.y > 111. && p.y < 170. && abs(p.x - 128.) < 38.) {
        color = lips(p);
    }
    // Light comes from the arcades, so the cheek turning away gets darker.
    vec2 d = (p - vec2(124., 87.)) / vec2(64., 74.);
    return color * (1. + turn * (.16 - d.x * .2) * (1. - smoothstep(.6, 1., length(d))));
}
