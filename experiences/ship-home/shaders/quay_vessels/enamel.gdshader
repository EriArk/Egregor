// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The original Reed ferry atlas carries two slices of blue noise. Body,
// windows, lamps and machinery share one depth-writing surface and one draw.
uniform sampler2D field : filter_linear, repeat_enable;
uniform vec4 livery : source_color;
uniform vec4 piping : source_color;
uniform vec4 axle;
uniform vec4 running;
uniform vec4 crank;
uniform bool cargo;
varying vec3 local;
varying flat float heat;

mat2 hinge(vec2 v) { return mat2(v,vec2(-v.y,v.x)); }

void vertex() {
	local = VERTEX;
	float part = floor((UV2.y+.001)*.125);
	heat = UV2.y-part*8.;
	if (part == 1.) {
		// Opposed jet impellers or one transverse paddle axle.
		float hand = sign(VERTEX.z);
		float a = running.x;
		if (axle.w > 2.) {
			mat2 spin = hinge(vec2(cos(a),sin(a)*hand));
			vec2 pivot = vec2(axle.y,axle.z*hand);
			VERTEX.yz = pivot+spin*(VERTEX.yz-pivot);
			NORMAL.yz = spin*NORMAL.yz;
		} else {
			mat2 spin = hinge(vec2(cos(a),sin(a)));
			VERTEX.xy = axle.xy+spin*(VERTEX.xy-axle.xy);
			NORMAL.xy = spin*NORMAL.xy;
		}
	} else if (part == 2.) {
		vec2 joint = axle.xy+vec2(.224,0.);
		VERTEX.xy = joint+crank.xy+hinge(crank.zw)*(VERTEX.xy-joint);
		NORMAL.xy = hinge(crank.zw)*NORMAL.xy;
	} else if (part == 3.) {
		VERTEX.x += crank.x+1.225*(crank.z-1.);
	} else if (part == 4.) {
		vec2 pivot = vec2(-2.52,0.);
		mat2 sweep = hinge(vec2(cos(running.w),sin(running.w)));
		VERTEX.xz = pivot+sweep*(VERTEX.xz-pivot);
		NORMAL.xz = sweep*NORMAL.xz;
	}
}

vec3 linear_tint(vec3 c) {
	return OUTPUT_IS_SRGB ? c*(c*(c*.305306+.682171)+.012523) : c;
}

void fragment() {
	vec3 p = local;
	float paint = round(COLOR.a*8.);
	float pattern = 1.-smoothstep(.014,.069,max(length(dFdx(p)),length(dFdy(p))));
	vec2 uv = vec2(p.x+p.z*.37,p.y+p.z*.71);
	vec2 flecks = texture(field,uv*.19).rg;
	vec2 grain = texture(field,uv*vec2(.046,.715)+.009*flecks).rg;
	vec3 c = COLOR.rgb;
	float damp = 1.-smoothstep(-.86,-.63,p.y+.046*flecks.r);
	float rough = UV.x;
	vec3 light = c*heat*running.z;
	if (paint == 1.) {
		vec3 base = linear_tint(livery.rgb);
		c = mix(c,base*(.4+5.3*COLOR.g),.86);
		float chips = smoothstep(.76,.91,.63*grain.r+.37*flecks.g)*pattern;
		c = mix(c,vec3(.308,.135,.061),.49*chips);
		c *= (1.-damp*.47)*(.89+.18*flecks.r);
		rough += .16*chips;
	} else if (paint == 2.) {
		c *= mix(vec3(.99,.97,.92),vec3(.49,.49,.33),damp);
	} else if (paint == 3.) {
		c *= .86+.21*flecks.g+.14*grain.g*pattern;
		rough = max(.31,rough+.08*flecks.g);
	} else if (paint == 4.) {
		// Deck stock runs along X. Narrow seams, plank wear and a rubbed
		// loading outline are flush with the crane's landing plane.
		vec2 timber = vec2(p.x,p.z+p.y);
		float fibre = texture(field,timber*vec2(.041,.82)+flecks*.002).r;
		rough = max(rough,.69);
		c *= 1.+(.46*fibre-.23)*pattern;
		if (abs(p.y)<.002 && abs(p.z)<1.68) {
			float joint = abs(fract(timber.y*4.83+.5)-.5);
			c *= 1.-.37*(1.-smoothstep(.005,.03,joint))*pattern;
			if (cargo) {
				vec2 edge = abs(p.xz)-vec2(.84,.83);
				float line = max(edge.x,edge.y);
				float corner = smoothstep(-.43,-.16,min(edge.x,edge.y));
				c = mix(c,vec3(.94,.60,.21),corner*(1.-smoothstep(.021,.032,abs(line)))*(.59+.27*grain.x));
				c *= 1.-.27*(1.-smoothstep(-.1,.08,line));
			}
		}
	} else if (paint == 6.) {
		c *= 1.+pattern*(grain.y-.5)*.36;
	} else if (paint == 7.) {
		c = linear_tint(piping.rgb)*(.75+.2*flecks.g);
	} else if (paint == 8.) {
		// Smoked wheelhouse glazing. Warm lower blind, reflected sky
		// and a thin travelling highlight above the opaque cabin line.
		vec3 ray = reflect(-VIEW,NORMAL);
		float fringe = 1.-clamp(dot(VIEW,NORMAL),.0,1.);
		float horizon = smoothstep(-.3,.24,ray.y+.23*(p.y-1.37));
		float sun = smoothstep(.86,.987,abs(sin(ray.x*3.7+ray.z*2.1+.17*p.x)));
		c = mix(vec3(.011,.024,.044),vec3(.054,.211,.263),horizon);
		c += vec3(.17,.24,.29)*(fringe*fringe+.31*sun);
		float cabin = 1.-smoothstep(.99,1.79,p.y+.032*ray.x);
		light = vec3(.55,.201,.056)*cabin*cabin+vec3(.017,.042,.067);
		rough = .24;
	}
	c *= .96+.072*flecks.x;
	// The Reed palette is baked linear. Compatibility performs direct
	// lighting in display space, which otherwise crushes the hull trim.
	vec3 pigment = OUTPUT_IS_SRGB ? sqrt(max(c,vec3(0.))) : c;
	ALBEDO = pigment;
	METALLIC = min(.64,UV.y);
	ROUGHNESS = clamp(rough,.23,.96);
	CLEARCOAT = UV2.x*(paint == 4. ? .07 : .55);
	CLEARCOAT_ROUGHNESS = .31;
	EMISSION = light+(.056+.016*pattern)*pigment;
}
