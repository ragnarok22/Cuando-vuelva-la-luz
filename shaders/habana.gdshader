shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D piedra : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D portales : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D tiendas : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float faroles = 1.;
uniform float altas = 0.;
uniform float epoca = 0.;
uniform float carro = 0.;
uniform vec2 coche;
uniform float reloj;
uniform float km;
varying vec3 punto;
varying vec2 etiqueta;
float sq(float a){return a*a;}
float curva(float z){return 5.4 * sin(z*.013) + 2.*sin(z*.024);}
void vertex(){
    punto = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    etiqueta = UV2;
}
void fragment(){
    float z = -punto.z;
    float x = punto.x-curva(z);
    float h = punto.y;
    float profundidad = max(0., z-km);
    float d = length(VERTEX);
    vec3 bruma = vec3(.078,.102,.14);
    float tipo = etiqueta.x;
    float semilla = etiqueta.y;
    float dz = mod(z-30.+16.,32.)-16.;
    float pot = max(.0,1.-abs(dz)/16.);
    float foco = 1./(1.+sq(dz*.23)+sq((x-7.76)*.26)+sq((h-3.5)*.25));
    vec3 oro = vec3(1.,.57,.25);
    vec3 luz = oro*(1.0+.21*epoca);
    float faro = (0.58+altas*1.85)*smoothstep(1.,8.,profundidad)*(1.-smoothstep(13.,41.+altas*20.,profundidad));
    vec3 c = vec3(.08);
    if(tipo<0.5){
        vec2 coord = vec2(x,z)*.189;
        vec3 mat = texture(piedra,coord).rgb;
        float surco = texture(piedra, vec2(x*.35,z*.99)).r;
        float ruido = mat.r;
        float grano = (ruido-.28)*.65+(surco-.32)*.95 + .097*sin(z*19.+x*4.+sin(x*65.));
        float mojado = smoothstep(.13,.56,texture(piedra,coord*.23).r);
        float marcas = min(abs(x+4.86),abs(x-6.79));
        float rayas = abs(mod(x+1.50,3.64)-1.82);
        float continua = 1.-smoothstep(.048,.067+min(d*.0006,.20),marcas);
        float discontinua = (1.-smoothstep(.045,.07+min(d*.0006,.2),rayas))*step(5.1,mod(z+3.,9.));
        float linea = max(continua,discontinua)*smoothstep(.14,.43,ruido)*.41;
        float haz = 1.-smoothstep(1.2,3.9+profundidad*.16,abs(x-.30));
        vec3 albedo = (vec3(.049,.065,.087)+vec3(.60,.63,.68)*linea) * (0.48+ruido*1.5);
        c=albedo*(1.+faroles*foco*4.*luz+haz*faro*vec3(2.5,2.24,1.9));
        // Mirror the lamps in the thin film of water, broken up by the road grain.
        float dispersion = (.82+1.7*mojado);
        float gt = clamp(grano,-.53,.68);
        float lampZ = floor((km + (z-km)*3.7-30.)/32.+.5)*32.+30.;
        vec3 spec = vec3(0.);
        for(int i=-1;i<=1;i++){
            float lz = lampZ+float(i)*32.;
            float ratio = profundidad/max(lz-km,.001);
            float a = (7.76+curva(lz)-CAMERA_POSITION_WORLD.x)*ratio+CAMERA_POSITION_WORLD.x;
            float delta = punto.x-a+gt*.83;
            float dist = abs((ratio-.265)*5.7+gt*1.23);
            float intensidad = 1./(1.+sq(delta*5.6)+sq(dist*1.85));
            intensidad *= smoothstep(.04,.20,ratio)*(1.-smoothstep(.5,1.1,ratio));
            intensidad *= 1.-smoothstep(115.,242.,lz-km);
            spec += luz*intensidad*(1.4+gt*1.5);
        }
        c += faroles*(spec*dispersion+oro*foco*.070);
        c += vec3(.12,.15,.18)*pow(max(.0,1.-abs(x+4.1+gt)/1.95),4.)*(.56+gt);
        if (carro>.01){
            float rel = profundidad / max(.5, coche.y-km);
            float sx = (coche.x-CAMERA_POSITION_WORLD.x)*rel + CAMERA_POSITION_WORLD.x;
            float q = abs(abs(punto.x-sx+gt*.42)-.83*rel);
            float ref = 1./(1.+sq(q*7.3)+sq((rel-.65+gt*.31)*8.));
            c+= carro*vec3(.94,.053,.024)*ref*smoothstep(.07,.55,rel)*(1.-smoothstep(.83,1.02,rel));
            c*=1.-carro*.86*(1.-smoothstep(.74,1.60,abs(coche.x-punto.x)))*(1.-smoothstep(.4,2.1,abs(z-coche.y)));
        }
        c *= .75+.25*smoothstep(0.,1.2,x+6.5);
    }else if(tipo<1.5){
        // Limestone seawall and coping
        float m = texture(piedra,UV).r;
        float stains = texture(piedra,UV*vec2(1.8,.34)).r;
        float s = mix(.44,1.26,smoothstep(.22,.50,stains));
        float junta = smoothstep(.0,.021, abs(fract(z*.25+.5)-.5));
        c=vec3(.238,.214,.186)*s*(.45+m*1.95)*(.62+.38*junta)*(.64+.44*h);
        c += (faro*.036+pot*faroles*.116)*luz*(.32+1.4*m)*s;
        if(semilla>.5)c+=vec3(.16,.194,.23)*(.53+m)+luz*faroles*pot*.08;
    }else if(tipo<2.5){
        vec3 f = texture(portales,UV).rgb;
        vec3 b = texture(tiendas,UV).rgb;
        float mix_t = semilla>.5 ? 1. : 0.;
        vec3 mat = mix(f,b,mix_t);
        vec3 tint = mix(vec3(.35,.415,.51), vec3(.53,.52,.54),epoca);
        float emisiones = smoothstep(.47,.99,mat.r)*smoothstep(.075,.41,mat.r-mat.b);
        c=mat*(tint + luz*faroles*(.10+foco*1.28)+faro*.18);
        c*=.94-.22*smoothstep(6.,14.,h);
        c+=mat*emisiones*(mix_t*.56*faroles+.28);
        c*=.7+.3*smoothstep(.0,.42,h);
    }else if(tipo<3.5){
        float m=texture(piedra,UV).r;
        c=vec3(.11,.119,.136)*(.42+m*1.4)*(.8+faro*.4+faroles*foco*2.7*luz);
        c+=semilla*vec3(.085,.07,.06);
    }else if(tipo<4.5){
        c=vec3(.036,.041,.047)+faroles*vec3(.36,.204,.096)*pow(max(dot(normalize(NORMAL),normalize(vec3(-.2,.24,.9))),0.),7.)*(.25+.75*h/5.);
    }else if(tipo<5.5){
        c=mix(vec3(.185,.185,.194),vec3(1.,.93,.73),faroles);
    }else{
        c=vec3(.042,.056,.08)*(.75+.42*semilla);
        float ventana = step(.74,fract(UV.x))*step(.61,fract(UV.y));
        c+=ventana*step(.948,fract(sin(dot(floor(UV),vec2(23.13,71.17)))*2678.))*faroles*vec3(.42,.21,.094);
    }
    float fog = smoothstep(17.,245.,d);
    c=mix(c,bruma, min(1.,fog*.91+smoothstep(219.,273.,d)));
    ALBEDO = c;
}
