// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 season;
uniform vec4 dew; // cycle, shower, flowering, lift
varying flat float finish;
varying flat float tank;
varying vec3 point;
varying float drop;

void vertex() {
	float tag = round(COLOR.a*255.);
	finish = mod(tag,16.);
	tank = step(239.,tag);
	point = VERTEX;
	drop = .0;
	if (floor(tag/16.)==3.) VERTEX.y += dew.w;
	if (finish==1.) {
		// Six fixed nozzles. The upper arc is tight and the heavy part of
		// the shower opens out on its way to the soil. Fade the return.
		drop = fract(UV.x+dew.x*3.8);
		vec2 from = VERTEX.xz-vec2(1.08,-.035);
		VERTEX.xz += from*(drop*(.724+.733*sin(63.*UV.x)));
		VERTEX.y -= .659*drop*drop;
	}
}

float pane_drop(vec2 uv,float t,float footprint) {
	vec2 cell = floor(uv);
	float id = fract(dot(cell,vec2(.1737,.581)));
	vec2 p = fract(uv)-vec2(.26+.42*id,.52-.221*sin(6.*id+t));
	p.y *= 1.52;
	float r = length(p);
	float bead = 1.-smoothstep(.079,.144+footprint,r);
	return bead*smoothstep(.57,.813,id)*(.526+.474*sin(11.*id+t));
}

void fragment() {
	float t = season.x;
	float lamp = season.z;
	vec3 c = COLOR.rgb;
	float alpha = .0;
	float facing = clamp(abs(dot(VIEW,NORMAL)),.0,1.);
	float rim = 1.-facing;
	float scatter = .45*dew.y+.86*dew.z;
	float pixel = max(length(dFdx(point)),length(dFdy(point)));
	if (finish==.0) {
		// Clear optical centre, two reflected mullions and a warm brass
		// bounce. Everything is local to the glass; no scene colour copy.
		vec3 ray = reflect(-VIEW,NORMAL);
		float bar = ray.x-.22*ray.y;
		float arc = smoothstep(.118,.63,ray.y);
		float left = 1.-smoothstep(.031,.155,abs(bar+.762));
		float right = 1.-smoothstep(.019,.082,abs(bar-.524));
		float lights = (left+.68*right)*(.49+.51*arc);
		float top = smoothstep(.75,.89,ray.y)*(1.-smoothstep(.897,.975,ray.y));
		float amber = smoothstep(.235,.916,-ray.y)*smoothstep(.168,.731,ray.x);
		vec2 dim = vec2(UV.y*47.,point.y*11.);
		float water = pane_drop(dim,t*1.6,pixel*6.)*(1.-smoothstep(.003,.009,pixel));
		float moisture = water*(.142*lamp+.637*dew.y+.37*dew.z);
		float base = rim*rim*.347+.061+.035*tank;
		c = c*(.668+.22*season.y)+lights*vec3(.717,.898,1.);
		c += top*vec3(.393,.567,.751)+amber*vec3(.736,.322,.035);
		c += vec3(.057,.386,.348)*scatter+moisture;
		alpha = base+lights*.353+top*.247+amber*.146+moisture;
	} else if (finish==1.) {
		c = vec3(.698,1.,.98)+.267*rim;
		alpha = .959*dew.y*smoothstep(.0,.091,drop)*(1.-smoothstep(.82,1.,drop));
	} else if (finish==2.) {
		float h = clamp((point.y-1.066)/.662,.0,1.);
		float shaft = smoothstep(.0,.464,h)*(1.-smoothstep(.907,1.,h));
		float swirl = .747+.179*sin(28.*point.y+19.*point.x+12.*t);
		alpha = (.216*dew.y+.167*dew.z)*shaft*swirl*facing;
		c = mix(c,vec3(1.,.922,.49),dew.z*.471);
	} else {
		float bed = 1.-smoothstep(.0,.086,abs(point.y-1.12));
		alpha = bed*(.25*dew.y+.234*dew.z)*facing;
		c = mix(c,vec3(.873,1.,.523),dew.z);
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : c*c;
	ALPHA = clamp(alpha,.0,.847);
}
