// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 skin : source_color;
uniform vec4 brow : source_color;
uniform vec4 iris : source_color;
uniform vec3 expression; // openness of lids, syllable, smile
uniform vec3 features; // eyelid shape, freckles, silver eyebrows
uniform vec2 glance;
varying vec3 local;

// Ear length, rise, height and bow. Both tips reach out sideways. The
// per-resident settings are constant for the lifetime of the portrait.
uniform vec4 pinna = vec4(.14,0.,1.,0.);
void vertex() {
	if (UV2.x > .5) {
		float side = sign(VERTEX.x);
		float u = UV.x;
		float centre = -.042+.030*u;
		float bow = 4.*pinna.w;
		float rise = pinna.y+.008*(expression.z-.5)+.002*(expression.x-1.);
		VERTEX.x = side*(.126+pinna.x*u);
		VERTEX.y = centre+(VERTEX.y-centre)*pinna.z+u*(rise+bow*(1.-u));
		// Inverse transpose of the shear and taper. Keep the highlights on
		// the folded rim when changing a short leaf to a long, narrow ear.
		float slope = .030*(1.-pinna.z)+rise+bow*(1.-2.*u);
		vec3 n = NORMAL;
		n.y /= pinna.z;
		n.x = (.140*n.x-side*slope*n.y)/pinna.x;
		NORMAL = normalize(n);
	}
	local = VERTEX*1000.;
}

float ink(float d, float blur) {
	return 1.-smoothstep(-blur,blur,d);
}
float dot_ink(vec2 p, vec2 ctr, vec2 span, float aa) {
	return ink((length((p-ctr)/span)-1.)*min(span.x,span.y),aa);
}

void fragment() {
	vec2 p = local.xy;
	float aa = clamp(.62*max(fwidth(p.x),fwidth(p.y)),.22,7.);
	float awake = expression.x;
	float saying = expression.y;
	float joy = expression.z;
	vec2 q = vec2(abs(p.x),p.y);
	float warmth = dot_ink(q,vec2(94.,-47.),vec2(35.,20.),24.);
	float bridge = dot_ink(q,vec2(0.,-30.),vec2(9.,8.),8.);
	float shadow = smoothstep(27.,120.,q.y)*.41 + .27*(1.-smoothstep(-145.,-79.,p.y));
	shadow += smoothstep(78.,158.,q.x)*.24;
	vec3 paint = skin.rgb * (1.-shadow);
	float gloss = 0.;
	float grit = 1.-smoothstep(.32,1.3,aa);
	vec3 g = fract(vec3(floor(local*.74))*.1031);
	g += dot(g, g.yzx+33.33);
	paint *= 1.+.062*grit*(fract((g.x+g.y)*g.z)-.5);
	if (local.z>0. && UV2.x < .5) {
		paint *= 1.-vec3(.018,.368,.31)*warmth - vec3(.075,.195,.237)*bridge;
		paint += vec3(.012,.002,.003)*warmth;
		if (features.y > .0) {
			// Staggered lopsided constellations follow the cheek curve.
			vec2 f = q - vec2(103.,-48.);
			f.y += sign(p.x)*3.;
			float flecks = dot_ink(f,vec2(-11.,8.),vec2(1.65,1.4),aa)
				+ dot_ink(f,vec2(-4.,-2.),vec2(1.1),aa)
				+ dot_ink(f,vec2(5.,5.),vec2(1.8),aa)
				+ dot_ink(f,vec2(14.,-4.),vec2(1.05),aa)
				+ dot_ink(f,vec2(18.,12.),vec2(1.7),aa)
				+ dot_ink(f,vec2(-21.,-4.),vec2(1.45,1.25),aa)
				+ dot_ink(f,vec2(-1.,14.),vec2(.9),aa)
				+ dot_ink(f,vec2(7.,-11.),vec2(.9),aa);
			paint *= 1.-vec3(.39,.68,.68)*clamp(flecks,0.,1.)*features.y*(1.-smoothstep(1.4,5.,aa));
		}

		// Desaturate the brow relative to the main dye. The traveller's
		// raised brows are modelled locks and don't need a second shadow.
		float lift = saying*2.+joy*2.;
		vec2 b = q - vec2(71.,39.+lift);
		float arch = b.y + .016*b.x*b.x + .14*b.x;
		float stroke = 5.2 - .081*b.x - .004*b.x*b.x;
		float cap = length(vec2(max(0.,abs(b.x+1.)-18.),arch))-max(.2,stroke);
		float brow_shape = max(length(b*vec2(.46,.57))-14.2,cap);
		paint = mix(paint,brow.rgb,ink(brow_shape,aa)*(1.-features.z));

		float elder = step(1.5,features.x);
		vec2 e = q - vec2(65.,-11.+18.*elder*awake);
		float lash = step(.5,features.x) * (1.-step(1.5,features.x));
		float slope = lash * e.x * .105;
		float w = 17.8 + lash*1.15;
		float h = 30.5-lash*2.5-elder*13.;
		float arc = 7.7 - .029*e.x*e.x;
		e.y -= mix(arc,slope,awake);
		vec2 span = vec2(w,h*awake+4.3*(1.-awake));
		float outer = (length(e/span)-1.)*min(span.x,span.y);
		float mask = ink(outer,aa);
		vec3 plum = vec3(.012,.004,.006);
		float top = sqrt(max(0.,1.-e.x*e.x/(w*w)))*span.y;
		float sweep = 22.+.007*(e.x-21.)*(e.x-21.)+.045*e.x;
		float wing = ink(max(max(abs(e.y-sweep)-(5.3-.14*e.x),10.-e.x),e.x-32.),aa);
		wing = max(wing, ink(max(max(abs(e.y-15.-.25*e.x)-(3.-.08*e.x),11.-e.x),e.x-25.),aa));
		float upper = ink(max(abs(e.y-top)-1.62, abs(e.x)-.92*w),aa);
		paint = mix(paint,plum,awake*max(wing*lash,upper));
		if (mask>.0) {
			vec2 sight = e - vec2(glance.x*sign(p.x),glance.y);
			float scale = 1./max(.06,awake);
			sight.y *= scale;
			float bottom = 1.-smoothstep(-24.,9.,sight.y);
			float pupil = dot_ink(sight,vec2(0.,5.),vec2(13.6,19.5),aa);
			vec3 dark = vec3(.006,.003,.009);
			vec3 hue = iris.rgb*(.27+.37*bottom);
			hue = mix(hue, dark, pupil*.79);
			hue = mix(dark,hue,ink(outer+1.7,aa)*awake);
			float shine = dot_ink(sight,vec2(-5.6*sign(p.x),12.),vec2(3.65,4.25),aa);
			hue += vec3(.028,.019,.016)*smoothstep(.0,18.,sight.y)*awake;
			float fleck = dot_ink(sight,vec2(7.*sign(p.x),-17.),vec2(2.0),aa);
			hue = mix(hue,vec3(1.,.87,.76),awake*clamp(shine+.32*fleck,0.,1.));
			paint = mix(paint,hue,mask);
			gloss = mask*.8*awake;
		}

		// Upturned corners, a narrow upper tooth edge and an interior
		// tongue. Even a quiet half-smile has an unbroken ink contour.
		float width = 22.+12.*joy+3.*saying;
		float opening = 2.2+28.*joy+8.*saying;
		float u = clamp(q.x/width,0.,1.);
		float lip = -72.+(4.+3.*joy)*u*u;
		float floor_y = lip-opening*sqrt(max(0.,1.-u*u));
		float cut = max(q.x-width,max(p.y-lip,floor_y-p.y));
		cut = max(cut, dot(vec2(.57,.82),vec2(q.x-width,p.y-lip))+1.8);
		float mouth = ink(cut,aa);
		paint *= 1.-.17*ink(cut-1.7,aa+2.);
		paint *= 1.-.11*dot_ink(q,vec2(width-1.5,-67.),vec2(4.5,3.),aa+2.);
		vec3 smile = vec3(.090,.018,.019)*(.83+.17*u);
		float tongue = dot_ink(p,vec2(2.,-74.-opening),vec2(21.,opening*.50),aa);
		smile = mix(smile,vec3(.42,.081,.086),tongue);
		float tooth = dot_ink(p,vec2(0.,-65.),vec2(23.,14.7),aa)*smoothstep(8.,18.,opening);
		float inner_shade = smoothstep(0.,4.4,lip-p.y);
		smile = mix(smile,vec3(.85,.66,.51)*(.54+.46*inner_shade),tooth);
		paint = mix(paint,smile,mouth);
	}
	if (UV2.x > .5) {
		// Flushed inner folds in the resident's own skin tone. No flat
		// painted triangle on the back of the ear.
		float cup = UV2.y;
		float roll = smoothstep(.58,.94,abs(UV.y));
		float edge = smoothstep(.54,1.,UV.x);
		paint = skin.rgb*(.72+.20*roll+.075*edge);
		paint *= mix(vec3(1.),vec3(1.01,.55,.52),cup);
		paint += vec3(.022,.006,.007)*cup + vec3(.017,.006,.002)*edge;
		gloss = .08*roll;
	}
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO = paint;
	ROUGHNESS = .78-.46*gloss;
	SPECULAR = .21 + .12*gloss;
	EMISSION = paint * (.072 + rim*.06);
	BACKLIGHT = vec3(.054,.02,.008);
}
