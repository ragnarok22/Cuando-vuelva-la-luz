shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arcades : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D storefronts : repeat_disable, filter_linear_mipmap_anisotropic;
// Same centerline as scripts/road.gd.
uniform vec3 curve_amplitude;
uniform vec3 curve_frequency;
uniform vec3 curve_phase;
uniform float streetlights = 1.;
uniform vec2 blackout = vec2(1e9, 1e9);
uniform float high_beam_intensity = 0.;
uniform float era = 0.;
uniform float car_visible = 0.;
uniform float brake_pressure = 0.;
uniform vec2 car;
// Headlights follow the front of the car (world_x, s) and its heading.
uniform vec2 headlight_position;
uniform vec2 headlight_direction = vec2(0., 1.);
// Potholes (rx < 0) and puddles: (s, x, radius along s, radius along x).
uniform vec4 zones[16];
uniform float clock;
uniform float km;
varying vec3 point;
varying vec2 tag;
float sq(float a){return a*a;}
float curve(float z){return dot(curve_amplitude, sin(curve_frequency*z + curve_phase));}
float lamp_power(float s){return streetlights*(1.-step(blackout.x, s)*step(s, blackout.y));}
// Both headlight beams at a point on the road (world_x, s).
float beam(vec2 p, float height){
    vec2 d = p - headlight_position;
    vec2 right_axis = vec2(headlight_direction.y, -headlight_direction.x);
    float a = dot(d, headlight_direction);
    float l = dot(d, right_axis);
    float reach = (1.-smoothstep(13.+high_beam_intensity*18., 34.+high_beam_intensity*34., a))*smoothstep(.3, 4., a);
    float width = .45 + a*(.17 + high_beam_intensity*.05);
    float cones = 1.-smoothstep(width, width*1.9+.6, abs(l-.72)) + 1.-smoothstep(width, width*1.9+.6, abs(l+.72));
    float elevation_y = 1.-smoothstep(.2+a*(.035+high_beam_intensity*.05), 1.+a*(.07+high_beam_intensity*.1), height);
    // Shadow of the red Chevrolet in the beam.
    vec2 dc = car - headlight_position;
    float ca = dot(dc, headlight_direction);
    float shadow = 0.;
    if(car_visible > .5 && ca > 1. && a > ca + 2.4){
        float projection = l*ca/a;
        shadow = (1.-smoothstep(.75, 1.15, abs(projection - dot(dc, right_axis))))*.85;
    }
    return min(cones, 1.25)*reach*elevation_y*(1.-shadow)*(.58+high_beam_intensity*2.7);
}
void vertex(){
    point = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    tag = UV2;
}
void fragment(){
    float z = -point.z;
    float x = point.x-curve(z);
    float h = point.y;
    float d = length(VERTEX);
    vec3 mist = vec3(.078,.102,.14);
    float type = tag.x;
    float run_seed = tag.y;
    float dz = mod(z-30.+16.,32.)-16.;
    float streetlamp = lamp_power(z - dz);
    float pot = max(.0,1.-abs(dz)/16.)*streetlamp;
    float spotlight = streetlamp/(1.+sq(dz*.23)+sq((x-7.76)*.26)+sq((h-3.5)*.25));
    vec3 gold = vec3(1.,.57,.25);
    vec3 light_level = gold*(1.0+.21*era);
    float headlight = beam(vec2(point.x, z), h);
    vec3 c = vec3(.08);
    if(type<0.5){
        vec2 coord = vec2(x,z)*.189;
        vec3 mat = texture(stone,coord).rgb;
        float groove = texture(stone, vec2(x*.35,z*.99)).r;
        float noise_value = mat.r;
        float grain = (noise_value-.28)*.65+(groove-.32)*.95 + .097*sin(z*19.+x*4.+sin(x*65.));
        float wet = smoothstep(.13,.56,texture(stone,coord*.23).r);
        // Potholes and puddles in road coordinates.
        float water = 0.;
        float gap = 0.;
        float edge = 0.;
        for(int i=0;i<16;i++){
            vec4 zn = zones[i];
            float q = sq((z-zn.x)/zn.z) + sq((x-zn.y)/abs(zn.w));
            if(zn.w < 0.){
                gap = max(gap, 1.-smoothstep(.55, 1.0, q));
                edge = max(edge, smoothstep(.6, .95, q)*(1.-smoothstep(1.0, 1.35, q)));
            }else{
                water = max(water, 1.-smoothstep(.55, 1.05, q + grain*.18));
            }
        }
        wet = max(wet, water);
        float markings = min(abs(x+4.86),abs(x-6.79));
        float stripes = abs(mod(x+1.50,3.64)-1.82);
        float solid_line = 1.-smoothstep(.048,.067+min(d*.0006,.20),markings);
        float dashed_line = (1.-smoothstep(.045,.07+min(d*.0006,.2),stripes))*step(5.1,mod(z+3.,9.));
        float say = max(solid_line,dashed_line)*smoothstep(.14,.43,noise_value)*.41*(1.-water*.7);
        vec3 albedo = (vec3(.049,.065,.087)+vec3(.60,.63,.68)*say) * (0.48+noise_value*1.5);
        albedo *= 1.-water*.45;
        c=albedo*(1.+streetlights*spotlight*4.*light_level+headlight*vec3(2.5,2.24,1.9));
        // Surface grain breaks up streetlight reflections on the water film.
        float scatter = (.82+1.7*wet)*(1.+water*1.4);
        float gt = clamp(grain,-.53,.68)*(1.-water*.75);
        float lampZ = floor((km + (z-km)*3.7-30.)/32.+.5)*32.+30.;
        vec3 spec = vec3(0.);
        float depth_value = max(0., z-km);
        for(int i=-1;i<=1;i++){
            float lz = lampZ+float(i)*32.;
            float ratio = depth_value/max(lz-km,.001);
            float a = (7.76+curve(lz)-CAMERA_POSITION_WORLD.x)*ratio+CAMERA_POSITION_WORLD.x;
            float delta = point.x-a+gt*.83;
            float dist = abs((ratio-.265)*5.7+gt*1.23);
            float intensity = 1./(1.+sq(delta*5.6)+sq(dist*1.85));
            intensity *= smoothstep(.04,.20,ratio)*(1.-smoothstep(.5,1.1,ratio));
            intensity *= 1.-smoothstep(115.,242.,lz-km);
            spec += light_level*intensity*(1.4+gt*1.5)*lamp_power(lz);
        }
        c += spec*scatter+gold*spotlight*.070;
        c += vec3(.12,.15,.18)*pow(max(.0,1.-abs(x+4.1+gt)/1.95),4.)*(.56+gt);
        // Headlight glints reveal the puddle before the tires reach it.
        c += vec3(.85,.9,1.)*water*headlight*(.55+.9*smoothstep(.2,.7,noise_value));
        c += vec3(.10,.13,.18)*water*(.4+.6*wet);
        if (car_visible>.01){
            float rel = depth_value / max(.5, car.y-km);
            float sx = (car.x-CAMERA_POSITION_WORLD.x)*rel + CAMERA_POSITION_WORLD.x;
            float q = abs(abs(point.x-sx+gt*.42)-.83*rel);
            float ref = 1./(1.+sq(q*7.3)+sq((rel-.65+gt*.31)*8.));
            c+= car_visible*(.35+brake_pressure*1.1)*vec3(.94,.053,.024)*ref*smoothstep(.07,.55,rel)*(1.-smoothstep(.83,1.02,rel))*(1.+water);
            c*=1.-car_visible*.86*(1.-smoothstep(.74,1.60,abs(car.x-point.x)))*(1.-smoothstep(.4,2.1,abs(z-car.y)));
        }
        // Pothole: a dark hollow with a broken rim that catches the headlights.
        c = mix(c, c*.18 + vec3(.01,.012,.016), gap);
        c += edge*(headlight*.55+spotlight*.3)*vec3(.55,.52,.48)*(.5+noise_value);
        c *= .75+.25*smoothstep(0.,1.2,x+6.5);
    }else if(type<1.5){
        // Limestone seawall and coping.
        float m = texture(stone,UV).r;
        float stains = texture(stone,UV*vec2(1.8,.34)).r;
        float s = mix(.44,1.26,smoothstep(.22,.50,stains));
        float seam = smoothstep(.0,.021, abs(fract(z*.25+.5)-.5));
        c=vec3(.238,.214,.186)*s*(.45+m*1.95)*(.62+.38*seam)*(.64+.44*h);
        c += (headlight*.25+pot*streetlights*.116)*light_level*(.32+1.4*m)*s;
        if(run_seed>.5)c+=vec3(.16,.194,.23)*(.53+m)+light_level*streetlights*pot*.08;
    }else if(type<2.5){
        vec3 f = texture(arcades,UV).rgb;
        vec3 b = texture(storefronts,UV).rgb;
        float mix_t = run_seed>.5 ? 1. : 0.;
        vec3 mat = mix(f,b,mix_t);
        vec3 tint = mix(vec3(.35,.415,.51), vec3(.53,.52,.54),era);
        float emissions = smoothstep(.47,.99,mat.r)*smoothstep(.075,.41,mat.r-mat.b);
        float live = max(streetlamp, .25);
        c=mat*(tint*(.55+.45*live) + light_level*streetlights*(.10*streetlamp+spotlight*1.28)+headlight*.32);
        c*=.94-.22*smoothstep(6.,14.,h);
        c+=mat*emissions*(mix_t*.56*streetlights+.28)*live;
        c*=.7+.3*smoothstep(.0,.42,h);
    }else if(type<3.5){
        float m=texture(stone,UV).r;
        c=vec3(.11,.119,.136)*(.42+m*1.4)*(.8+headlight*.6+streetlights*spotlight*2.7*light_level);
        c+=run_seed*vec3(.085,.07,.06);
    }else if(type<4.5){
        c=vec3(.036,.041,.047)+streetlamp*vec3(.36,.204,.096)*pow(max(dot(normalize(NORMAL),normalize(vec3(-.2,.24,.9))),0.),7.)*(.25+.75*h/5.)+headlight*.05;
    }else if(type<5.5){
        c=mix(vec3(.185,.185,.194),vec3(1.,.93,.73),streetlamp);
    }else{
        c=vec3(.042,.056,.08)*(.75+.42*run_seed);
        float window_mask = step(.74,fract(UV.x))*step(.61,fract(UV.y));
        c+=window_mask*step(.948,fract(sin(dot(floor(UV),vec2(23.13,71.17)))*2678.))*streetlamp*vec3(.42,.21,.094);
    }
    float fog = smoothstep(17.,245.,d);
    c=mix(c,mist, min(1.,fog*.91+smoothstep(219.,273.,d)));
    ALBEDO = c;
}
