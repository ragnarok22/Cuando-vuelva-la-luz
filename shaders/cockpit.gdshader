shader_type canvas_item;
render_mode unshaded;
// Layer 0: dashboard, needle and mirror. Layer 1: rim, hub and hands.
// Layer 2: child in the mirror with animated eyes, eyelids and mouth.
uniform int layer_index = 0;
uniform float lamp_glow;
uniform float streetlights;
uniform float flash;
uniform float alarm;
uniform float elapsed;
uniform float mirror;
uniform float presence;
uniform float progress_s;
uniform vec2 blackout = vec2(1e9, 1e9);
// Needle angle in radians clockwise from vertical and pivot in artwork pixels.
uniform float needle;
uniform vec2 axis = vec2(627.5, 918.);
uniform sampler2D empty_seat: filter_linear,repeat_disable;
uniform sampler2D original: filter_linear,repeat_disable;
// Child crop in the artwork and the area revealed when the child moves.
uniform sampler2D child_mask: filter_linear,repeat_disable;
uniform vec2 child_origin = vec2(1000., 80.);
uniform vec2 child_size = vec2(252., 186.);
#include "res://shaders/face.gdshaderinc"
varying vec2 destination;
void vertex(){
    destination = VERTEX;
}
float line_distance(vec2 p,vec2 a,vec2 b){
    vec2 ba=b-a;
    return length(p-a-ba*clamp(dot(p-a,ba)/dot(ba,ba),0.,1.));
}
void fragment(){
    vec2 p=UV*vec2(1672.,941.);
    vec4 base=texture(TEXTURE,UV);
    vec3 color=base.rgb;
    if(layer_index==2){
        // UV is local to the child crop; destination is fixed in the mirror artwork.
        p = UV * child_size + child_origin;
        color = face_shader(color, p - child_origin);
        color += vec3(.11,.043,.014)*max(.0,lamp_glow-.33);
        color *= 1.+.135*mirror;
        // Clip to the fixed mirror glass as the child moves.
        float glass = smoothstep(95.5, 98., destination.y) * (1. - smoothstep(253.5, 256.5, destination.y));
        base.a *= glass * presence;
    }
    if(layer_index==0 && p.x>843. && p.y<274. && p.x<1366.){
        float crop_mask = smoothstep(79.,97.,p.y)*(1.-smoothstep(252.,259.,p.y));
        vec3 without_child = texture(empty_seat,UV).rgb;
        // Show the empty seat behind the child to fill gaps as he moves.
        vec2 qn = (p - child_origin) / child_size;
        float gap = texture(child_mask, qn).r * step(0., qn.x) * step(qn.x, 1.) * step(0., qn.y) * step(qn.y, 1.);
        vec3 reflection=mix(without_child,color,presence * (1. - gap));
        // Streetlights recede and shrink in the mirror.
        float child = gap * presence;
        vec3 lights = vec3(0.);
        for(int k=0;k<4;k++){
            float lamp = floor((progress_s-30.)/32.)*32.+30.-32.*float(k);
            float d = progress_s - lamp;
            float lit = streetlights*(1.-step(blackout.x, lamp)*step(lamp, blackout.y));
            float proximity = 7./(d+7.);
            vec2 location_px = vec2(1112.+210.*proximity, 150.-46.*proximity);
            float r = 3.+16.*proximity;
            lights += vec3(1.,.62,.3)*exp(-length(p-location_px)/r*2.2)*lit*(.35+.9*proximity);
        }
        reflection += lights*(1.-child)*crop_mask;
        color=mix(color,reflection,crop_mask);
        color+=vec3(.11,.043,.014)*max(.0,lamp_glow-.33)*crop_mask;
        color*=1.+.135*mirror;
    }
    if(layer_index==0 && p.x>447. && p.x<800. && p.y>686. && p.y<831.){
        // The needle follows the painted markings and starts under the chrome bezel.
        vec2 dir=vec2(sin(needle),-cos(needle));
        float d=line_distance(p,axis+dir*112.,axis+dir*214.);
        float thickness = mix(1.1, 2.2, clamp(dot(p-axis,dir)/214., 0., 1.)*0.+.5);
        color=mix(color,vec3(.97,.40,.085),1.-smoothstep(thickness*.55,thickness*1.5,d));
        color+=vec3(.25,.08,.02)*exp(-d*.45)*.25;
    }
    float diffuse= .61 + streetlights*.25 + lamp_glow*.36 + flash*.28;
    vec3 interior = color*vec3(diffuse,diffuse*.95+.046,diffuse*.89+.12);
    float radio = exp(-length((p-vec2(1280.,797.))/vec2(146.,57.))*1.8);
    float panel = exp(-length((p-vec2(636.,783.))/vec2(205.,78.))*1.8);
    interior+= (radio+panel)*vec3(.15,.073,.022)*(.65+alarm*(1.+sin(elapsed*13.)));
    interior+=vec3(.14,.072,.032)*smoothstep(.32,.85,color.r)*lamp_glow;
    interior+=vec3(.14,.117,.084)*flash*(1.-smoothstep(551.,800.,p.y));
    COLOR=vec4(interior,base.a);
}
