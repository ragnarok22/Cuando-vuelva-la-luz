shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled, blend_add;
uniform float brillo=1.;
uniform vec3 tono=vec3(1.,.46,.12);
// Tramo sin corriente (s inicial, s final). Las farolas dentro se apagan.
uniform vec2 apagon = vec2(1e9, 1e9);
void fragment(){
    vec2 p=UV*2.-1.;
    float d=length(p);
    float halo=exp(-d*5.4)*.69+exp(-d*15.)*.75+exp(-d*40.)*1.28;
    halo+=.124*exp(-abs(p.y)*93.)*exp(-abs(p.x)*4.);
    float s = -MODEL_MATRIX[3].z;
    float corte = step(apagon.x, s)*step(s, apagon.y + 40.);
    ALBEDO=tono*halo;
    ALPHA=brillo*(1.-corte)*(1.-smoothstep(.73,.995,d))*(1.-smoothstep(120.,244.,length(VERTEX)));
}
