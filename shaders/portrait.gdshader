shader_type spatial;
render_mode unshaded;

uniform sampler2D paint : source_color, filter_linear, repeat_disable;
uniform float streetlamp;

void fragment() {
    // The base painting already has the warm light from the right window.
    // Let the highlights travel across the actual surfaces as the head turns.
    vec3 n = normalize(NORMAL);
    vec3 key = normalize(vec3(.78, .35, .56));
    float bounce = max(0., dot(n, key));
    vec3 c = texture(paint, UV).rgb * (.76 + .34 * bounce);
    c *= .74 + .26 * smoothstep(-.75, .05, n.y);
    float rim = pow(1. - max(0., n.z), 3.) * max(0., n.x);
    c += vec3(.09, .049, .025) * rim * (.55 + streetlamp);
    if (UV.y > .75 && UV.x < .25) {
        // A single catchlight on each curved cornea, independent of iris rotation.
        float glint = max(0., dot(n, normalize(vec3(.18, .102, 1.))));
        c *= (.68 + .14 * n.x) * (1. - .48 * smoothstep(.0, .26, n.y));
        c += vec3(.76, .68, .56) * pow(glint, 270.);
    }
    ALBEDO = c;
}
