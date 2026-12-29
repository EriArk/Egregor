// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/pools/tides.gdshaderinc"
uniform vec4 footholds[90]; // 5 survey slots x 18 tiny fragments
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 piece;
varying vec3 local;
varying float finish;

void vertex() {
	mood = attention(INSTANCE_CUSTOM);
	float t = cycle.x;
	float seed = mood.x*6.283185;
	float pop = 1.-smoothstep(.22,.98,cycle.z);
	float kind = UV.x;
	vec3 p = VERTEX;
	// Deep curtains terminate inside the physical bed, even when the
	// upper boundary crosses two triangles on a single little ledge.
	if (kind>5.5) {
		int i = 18*int(INSTANCE_CUSTOM.g*5.)+int(UV2.x+.5);
		vec4 face = footholds[i];
		float ground = dot(vec3(p.xz,1.),face.xyz);
		p.y = ground-.002+p.y*(1.-smoothstep(.143,.20,face.w));
		kind = kind>6.5 ? 4. : .0;
	} else if (kind>4.5) {
		p.y = -4.*INSTANCE_CUSTOM.b;
		kind = 0.;
	}
	vec2 bend = p.xz-UV2;
	if (UV.y>0.) {
		// Fine gills pull in on the flood and uncurl in damp air.
		float breath = .5+.5*sin(t*1.36+seed+UV2.x*15.+5.*p.z);
		float spread = .34+.53*pop+.11*breath+.12*mood.y;
		p.xz = UV2+bend*spread;
		vec2 air = vec2(dot(weather.xy,MODEL_MATRIX[0].xz),dot(weather.xy,MODEL_MATRIX[2].xz));
		p.xz += UV.y*(.19*air*(.64+breath*.36)+.07*sin(t*2.1+seed+11.*p.x));
		p.y -= UV.y*(.05+.43*(1.-pop)+.16*mood.z-.046*breath);
	}
	float ridge = .946+.052*sin(3.1*p.x+seed+1.6*p.z);
	if (p.y>0.) p.y = min(.224,p.y*(UV.x>5.5 ? 1. : ridge));
	float d = length(MODELVIEW_MATRIX[3].xyz);
	p.y -= .26*(1.-view_fade(d));
	VERTEX = p;
	local = p;
	finish = kind;
	piece = mat3(MODEL_MATRIX)*p;
	glance = CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz-piece;
}

void fragment() {
	vec3 v = normalize(glance);
	vec3 n = normalize(cross(dFdx(piece),dFdy(piece)));
	n = dot(n,v)<0. ? -n : n;
	float gem = smoothstep(.24,.89,finish);
	float shell = smoothstep(3.19,3.98,finish);
	float live = smoothstep(1.44,2.,finish)*(1.-smoothstep(3.08,3.84,finish));
	float bloom = smoothstep(2.18,2.99,finish)*live;
	float edge = 1.-abs(dot(v,n));
	vec2 p = local.xz+vec2(.41,-.67)*local.y+mood.x;
	vec3 pores = texture(grain,p*.91).rgb;
	vec3 flake = texture(grain,p*3.17+pores.gr*.062).rgb;
	float seam = local.y-level();
	float wet = 1.-smoothstep(-.007,.043,seam+.026*(pores.g-.5)-.029*weather.z);
	float rim = 1.-smoothstep(.001,.012,abs(seam+.008*(flake.g-.4)));
	rim *= 1.-.91*smoothstep(.28,.91,abs(n.y));
	float clouds = weather.w;
	vec3 sun = normalize(vec3(.41,.82,.36));
	float top = .5+.5*n.y;
	float key = max(.0,dot(n,sun));
	vec3 ambient = vec3(.41,.506,.66)+vec3(.214,.193,.173)*top;
	vec3 direct = vec3(.566,.477,.314)*key*(1.-clouds*.38);
	float occlusion = .54+.46*smoothstep(-.021,.09,local.y);
	vec3 tint = COLOR.rgb;
	float sediment = .61+.59*pores.r+.39*flake.g;
	// Hairline mineral seams interrupted by the grain on split beds.
	float fault = dot(p,vec2(4.36,2.29))+.83*pores.b+.18*flake.g;
	float vein = 1.-smoothstep(.001,.036+fwidth(fault),abs(fract(fault)-.5));
	vein *= smoothstep(.16,.59,pores.g)*(1.-smoothstep(.058,.32,fwidth(fault)));
	float band = .5+.5*cos(193.*local.y+8.*p.x+4.*sin(p.y*13.)+pores.r*5.);
	tint *= mix(sediment*(.87+.19*band-.28*vein),.91+.14*flake.g,gem);
	tint *= 1.-wet*(.21-.12*gem);
	vec3 color = tint*(.82*ambient+.88*direct)*mix(occlusion,1.,.62*gem);
	// The edges of the laminae take different hues as the visitor leans
	// across the bowl. Deposit the tide line at the actual water height.
	float facet = dot(n,v)*5.7+6.*flake.r+dot(p,vec2(5.,2.));
	vec3 sheen = .52+.48*cos(facet+vec3(.4,2.6,4.7));
	float glint = pow(max(.0,dot(n,normalize(sun+v))),24.);
	color += (.24*gem+.14*wet)*sheen*(.24+.76*edge);
	color += (.064+.19*gem+.21*wet)*glint;
	color += rim*mix(nacre,vec3(.81,1.,1.),.7)*(.26+.27*pores.g);
	color += .108*wet*tip*edge;
	float pulse = .54+.46*cos(cycle.x*2.19+local.x*4.7+mood.x*7.);
	float found = step(.5,cycle.w)*(1.-step(1.5,cycle.w));
	float foster = step(2.5,cycle.w);
	float hue = .087+.19*found+.35*foster;
	float response = .52*mood.y+.15*mood.z+.13*pulse;
	color += (shell*.29+bloom*.48)*(.13+hue+response)*mix(nacre,tip,.48*pulse);
	color += .20*live*tip*(.23+foster);
	float emission = (.24+.49*(1.-cycle.y)+mood.y*.35)*(bloom+shell*.84+rim*.54);
	ALBEDO = daylight(color,emission);
}
