// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/copper_mine/oxide.gdshaderinc"
uniform float claim;
varying vec3 point;
varying vec3 eye;

void vertex() {
	point = VERTEX;
	eye = transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
}

void fragment() {
	vec3 p = point;
	vec3 v = normalize(eye-p);
	vec3 n = normalize(cross(dFdx(p),dFdy(p)));
	if (dot(n,v)<0.) n = -n;
	vec3 face = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	NORMAL = dot(face,VIEW)<0. ? -face : face;
	float kind = round(UV.x);
	float relief = smoothstep(-.62,.83,dot(n,vec3(-.45,.77,.37)));
	float shoulder = .5+.5*sin(fold.x+dot(p.xz,vec2(.28,.31)));
	vec2 q = vec2((abs(n.x)>.62 ? p.z : p.x),p.y+.16*p.x-.094*p.z+.71*shoulder);
	vec4 dust = texture(grain,(p.xz+p.y*vec2(.83,-.73))*.094+fold.xy*.1);
	vec4 chisel = texture(grain,q*vec2(.142,.196)+.043*dust.gb);
	vec4 fines = texture(grain,q*vec2(.612,1.135)+.017*chisel.ga);
	float plane = q.y*.85+dust.r*.49+chisel.g*.154;
	float rake = fract(plane);
	float bed = smoothstep(.08,.118,rake)*(1.-smoothstep(.78,.915,rake));
	float fracture = 1.-smoothstep(.007,.065,chisel.b);
	float glint = smoothstep(.52,.84,dust.r+.18*chisel.g);
	float hue = .39*chisel.a+.49*dust.r+.17*chisel.g+.15*bed-.14*fracture;
	float band = stroke(rake-.75,.012,.044)*(.44+.56*glint);
	vec3 c = mix(ink,shale,smoothstep(.04,.92,hue));
	c = mix(c,sand,.48*smoothstep(.59,1.05,hue)+.34*band);
	c *= (.722+.427*relief+.093*(fines.g-.5))*max(.31,UV.y);
	c += .048*stroke(rake-.193,.001,.036)*fines.r;
	float crust = smoothstep(.59,.75,.52*dust.g+.27*chisel.r+.21*fines.r);
	c = mix(c,lichen,crust*(.53+.32*relief));
	if (kind==1.) {
		c = mix(c,lichen,.28+.37*glint);
		c += vec3(.12,.103,.064)*relief;
	}
	float crystal = step(1.5,kind)*(1.-step(3.5,kind));
	vec3 sparkle = vec3(0.);
	if (kind==2.) {
		float slash = sin(p.y*13.-p.x*9.5+11.*dust.r);
		c = mix(lichen*.66,ore,.48+.37*slash);
		c += vec3(.18,.15,.09)*band;
		sparkle = c*.226;
	} else if (kind==3.) {
		float fresnel = pow(1.-clamp(dot(n,v),0.,1.),2.);
		float vein = smoothstep(.45,.93,UV.y+.242*(fines.r-.5));
		c = mix(ink,ore,.34+.696*vein);
		c *= .53+.58*relief;
		c += vec3(.83,.83,.71)*(.43*fresnel+.56*smoothstep(.85,.998,UV.y));
		float scan = stroke(fract(.0390625*cycle.x-p.y*.18)-.49,.012,.06);
		sparkle = ore*(.08+vein*.28+.24*cycle.z);
		sparkle += vec3(.3,.63,.74)*scan*(1.-step(.5,abs(claim-1.)));
	}
	// The former flood line persists as an oxidation stain on dry rock.
	float stain = 1.-smoothstep(-.61,.023,p.y+.167*dust.g);
	float wet = 1.-smoothstep(-.05,.42,p.y-cycle.y+.16*chisel.a);
	c = mix(c,mix(c*.63,lichen*.68,.44),.47*stain*(1.-crystal));
	c = mix(c,vec3(.047,.31,.359),wet*.73);
	float distance_air = smoothstep(12.,39.,length(eye-p));
	if (kind==4.) distance_air = .51+.41*distance_air;
	c = mix(c,air,.69*distance_air);
	ALBEDO = pigment(c);
	EMISSION = pigment(c)*(.19+.263*distance_air)+pigment(sparkle)*(1.-wet*.67);
	ROUGHNESS = .88-.32*wet;
}
