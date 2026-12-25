shader_type canvas_item;
render_mode unshaded;
// Windshield water accumulates with time since a blade last crossed
// each point. Splashes build up until a wiper clears them.
// All calculations use coordinates in the original artwork.
uniform sampler2D background : hint_screen_texture, filter_linear,repeat_disable;
uniform float elapsed;
uniform float highlights;
uniform float rain;
uniform vec2 layer_position;
uniform float scale_factor;
uniform float wipe_time = -99.;
uniform float previous_wipe = -99.;
uniform float duration = .94;
uniform vec2 left_pivot = vec2(570., 578.);
uniform vec2 right_pivot = vec2(1636., 590.);
// Time and strength of the most recent splash.
uniform vec2 splash_event = vec2(-99., 0.);
float hash21(vec2 p){
    vec3 p3 = fract(vec3(p.xyx) * .1031);
    p3 += dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
vec3 drop(vec2 pix, float font_size, float shift, float falling, float weight) {
    vec2 grid=pix / font_size;
    grid.x+=shift;
    float col=floor(grid.x);
    grid.y-= elapsed*falling*(.4+hash21(vec2(col,shift)));
    vec2 id=floor(grid);
    vec2 p=fract(grid)-.5;
    float h=hash21(id);
    float b=hash21(id+123.);
    float a=hash21(id+57.);
    p-=vec2(b-.5,a-.5)*.79;
    p.x+=sin((elapsed*.43+h*17.)+p.y*11.)*.009;
    p.y*=(.91-.31*falling);
    float radio=.018+.067*h*h;
    float d=length(p)/radio;
    // Each drop appears when local moisture passes its threshold.
    float mask=(1.-smoothstep(.56,1.08,d))*step(h*.9+.05, weight)*smoothstep(.10,.57,b);
    float reflection=exp(-length(p/radio-vec2(.0,.38))*3.8)*1.48;
    return vec3((p/radio)*mask,reflection*mask);
}
// Last time a wiper crossed p, or -99 if it never did.
float missed(vec2 p, vec2 pivot, float resting, float turn, float min_radius, float max_radius){
    vec2 d = p - pivot;
    float r = length(d);
    if(r < min_radius || r > max_radius) return -99.;
    float a = atan(d.y, d.x);
    float f = turn > 0. ? (a - resting) : (resting - a);
    f = mod(f + 6.2831853, 6.2831853) / abs(turn);
    if(f > 1.) return -99.;
    float u = asin(clamp(f, 0., 1.)) / 3.1415927;
    float outward = wipe_time + duration*u;
    float return_pass = wipe_time + duration*(1.-u);
    if(elapsed >= return_pass) return return_pass;
    if(elapsed >= outward) return outward;
    return previous_wipe + duration*(1.-u);
}
void fragment(){
    vec2 p=(SCREEN_UV*vec2(1600.,900.)-layer_position)/scale_factor;
    float left_time = missed(p, left_pivot, -0.164, -1.72, 30., 398.);
    float right_time = missed(p, right_pivot, 3.344, 1.73, 30., 336.);
    float last_pass = max(left_time, right_time);
    float dry = elapsed - last_pass;
    float edge = 1.-smoothstep(78.,216.,p.x)+1.-smoothstep(30.,157.,p.y)+smoothstep(531.,628.,p.y);
    float moisture = clamp(dry*.11*rain/.55, 0., 1.)*.92 + min(1.,edge)*.1;
    // Splashes mostly cover the seaward side and persist until wiped away.
    float coverage = 0.;
    if(splash_event.x > last_pass){
        float side = 1.-smoothstep(500., 1350., p.x + sin(p.y*.02)*60.);
        coverage = splash_event.y*(.45+.55*side)*(1.-smoothstep(4., 30., elapsed-splash_event.x)*.25);
    }
    vec3 droplets=drop(p,41.,17.,.031,moisture)+drop(p,22.,5.,0.,moisture*.79)+drop(p,15.,9.,.0,moisture*min(1.,edge+.17));
    // The water film distorts and softens the street while keeping it visible.
    vec2 wave = vec2(sin(p.y*.045+elapsed*1.3+sin(p.x*.02)), cos(p.x*.037-elapsed*.9))*coverage;
    vec2 uv=SCREEN_UV+droplets.xy*vec2(.007,.011)+wave*vec2(.006,.009);
    vec3 light_level=texture(background,uv).rgb;
    vec3 veil = (texture(background,uv+vec2(.012,.004)).rgb+texture(background,uv-vec2(.010,.006)).rgb+texture(background,uv+vec2(-.003,.015)).rgb)/3.;
    light_level = mix(light_level, veil*1.05+vec3(.03,.04,.05), clamp(coverage*.85, 0., .78));
    float glint=droplets.b*(.44+highlights*.85+min(1.,edge)*.59);
    light_level+=vec3(.73,.84,.96)*glint;
    float halo = (1.-smoothstep(.08,.415,length((SCREEN_UV-vec2(.21,.20))*vec2(1.,.69))));
    light_level+=vec3(.053,.074,.095)*halo*edge*.34;
    light_level=light_level*(1.-.043*min(1.,edge));
    COLOR=vec4(light_level,1.);
}
