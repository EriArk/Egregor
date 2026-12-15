shader_type spatial;
render_mode cull_disabled;
uniform float tide;
varying vec3 mantle;
void vertex(){
 mantle=VERTEX;
 float wing=pow(abs(VERTEX.x)/7.1,1.65);
 VERTEX.y+=wing*(1.30*sin(tide*1.95-abs(VERTEX.x)*0.42-VERTEX.z*0.19));
 VERTEX.x+=0.42*smoothstep(2.0,8.0,VERTEX.z)*sin(tide*1.95-VERTEX.z*0.65);
}
void fragment(){
 float span=abs(mantle.x)/7.1;
 float fringe=smoothstep(0.60,0.98,span);
 float ribs=pow(max(0.0,cos(mantle.z*3.5-span*10.0)),9.0)*smoothstep(0.10,0.33,span);
 float eyes=1.0-smoothstep(0.07,0.20,length(vec2(abs(mantle.x)-0.83,mantle.z+2.65)));
 vec3 blue=vec3(0.027,0.17,0.29), sea=vec3(0.11,0.78,0.63), lilac=vec3(0.56,0.33,0.78);
 float edge=pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.0);
 float phase=mantle.z-span*2.0;
 float wave=0.5+0.5*cos(phase*1.6-tide*2.0);
 vec2 dots=vec2(span*11.0,phase*2.1);
 dots.y+=sin(floor(dots.x)*7.5);
 float lights=(1.0-smoothstep(0.05,0.15,length(fract(dots)-0.5)))*smoothstep(0.08,0.3,span);
 ALBEDO=mix(blue,lilac,fringe*0.74)+sea*(0.09+0.12*wave);
 EMISSION=ALBEDO*0.39+sea*(ribs*0.65+eyes*1.8)+lilac*fringe*0.42;
 EMISSION+=mix(sea,lilac,span)*(edge*0.48+lights*(0.28+wave*1.7)+ribs*wave*0.67);
 ROUGHNESS=0.42;
}
