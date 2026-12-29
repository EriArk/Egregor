// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Lantern finish numbers and UV2 convention. All pieces of a port share the
// same local frame, even when the room is streamed independently of the pad.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear;
uniform sampler2D radiance : repeat_enable, filter_linear_mipmap;
uniform vec3 enamel : source_color;
uniform bool quay = false;
uniform vec3 signal_colour : source_color;
varying vec3 p;
varying vec3 n;
varying vec3 to_eye;
varying vec3 colour;
varying flat int finish;
varying float shelter;
varying float alloy;
varying float access;

void vertex() {
	p = VERTEX;
	n = NORMAL;
	to_eye = (inverse(MODELVIEW_MATRIX) * vec4(0.,0.,0.,1.)).xyz - p;
	colour = pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
	finish = int(round(COLOR.a*255.));
}

// Project the reflected ray onto the actual room before sampling the
// corresponding panorama. Each quarter of the texture has a separate probe.
vec3 polish(vec3 ray, float level) {
	float k = 0.;
	vec3 centre = vec3(0.,1.47,1.7);
	vec3 half_size = vec3(10.,4.,10.);
	if (quay) {
		centre = vec3(0.,1.47,0.);
		half_size = vec3(12.2,4.,13.5);
		if (p.x>12.) {
			if (p.x<17.3) {
				k = 1.;
				centre = vec3(14.91,1.19,1.4);
				half_size = vec3(2.88,1.8,6.36);
			} else if (p.z<4.3) {
				k = 2.;
				centre = vec3(18.99,1.29,1.4);
				half_size = vec3(2.83,1.66,3.35);
			} else {
				k = 3.;
				centre = vec3(18.2,1.12,5.01);
				half_size = vec3(3.45,1.86,2.77);
			}
		}
	} else if (p.z>9.13 && abs(p.x)<4.25 && p.y<3.27 && p.y>-.1) {
		if (p.z<13.) {
			k = 1.;
			centre = vec3(0.,1.2,11.17);
			half_size = vec3(1.66,1.25,1.83);
		} else if (p.z<20.72) {
			k = 2.;
			centre = vec3(0.,1.25,16.85);
			half_size = vec3(4.,1.6,3.85);
		} else {
			k = 3.;
			centre = vec3(0.,1.12,23.25);
			half_size = vec3(4.,1.37,2.89);
		}
	}
	vec3 q = clamp(p-centre,-half_size+.021,half_size-.021);
	vec3 t = (half_size-sign(ray)*q)/max(abs(ray),vec3(.0001));
	vec3 r = normalize(q+ray*min(t.x,min(t.y,t.z)));
	vec2 uv = vec2(.5+atan(r.z,r.x+.00001)/(2.*PI),.5+asin(clamp(r.y,-1.,1.))/PI);
	uv.y = (k+clamp(uv.y,.056,.944))*.25;
	vec3 env = textureLod(radiance,uv,level).rgb;
	return env*env*5.;
}

void fragment() {
	vec3 normal = normalize(n);
	vec3 eye = normalize(to_eye);
	vec3 base = colour;
	vec2 patch = vec2(p.x+p.y*.618,p.z*.827+p.y*.713);
	vec2 worn = texture(grain,patch*.67).ba-.5;
	vec3 grit = texture(grain,patch*3.82).bga-.5;
	float edge = smoothstep(3.5,54.,length(fwidth(normal))/max(.0004,length(fwidth(VERTEX))));
	bool interior = !quay && p.z>9.17 && p.z<26.36 && abs(p.x)<(p.z<12.81 ? 1.73:4.062)
		&& p.y>-.025 && p.y<(p.z<12.91 ? 2.55:(p.z<20.79 ? 3.245:2.873));
	shelter = interior ? .946 : 0.;
	bool upper = p.y>-.064 && p.y<.045 && normal.y>.71;
	vec2 local = UV2;
	if (quay && upper && p.x>12.16) {
		local = textureLod(contacts,(p.xz+vec2(-12.,5.6))/vec2(10.,14.),0.).rg;
	} else if (quay && upper && finish==10) {
		// The landing inlay is less than 2 cm proud of the tiles. Keep
		// occlusion at the guard, avoiding black wedges from its rivets.
		float curb = min(12.10-abs(p.x),13.36-abs(p.z));
		local = vec2(.72+.249*smoothstep(-.04,.65,curb),0.);
	} else if (quay && p.y>.006 && p.y<.021 && length(p.xz)<8.5) {
		local = vec2(.968,0.);
		normal = vec3(0.,1.,0.);
	} else if (!quay && upper && p.z>9.121 && abs(p.x)<4.112) {
		local = textureLod(contacts,(p.xz+vec2(5.,-8.))/vec2(10.,20.),0.).rg;
	}
	access = pow(clamp(local.x,.085,1.),1.32);
	float gloss = .058;
	alloy = .043;
	float rough = .428;
	if (finish==0) {
		vec2 fibres = texture(grain,UV*vec2(.74,.534)).rg;
		base *= clamp(.96+1.82*(fibres.x-.5)+.7*(texture(grain,UV).r-.5),.33,1.55);
		rough = .432+(fibres.y-.5)*.15;
		gloss = .084;
	} else if (finish==1) {
		base *= .94+worn.x*.39+grit.x*.18+edge*.163;
		alloy = .712;
		rough = .288+worn.y*.189+grit.x*.136-edge*.056;
		gloss = .374;
	} else if (finish==2 || finish==8) {
		if (finish==8) base *= enamel;
		base *= .982+worn.x*.31+grit.x*.134;
		float wear = edge*smoothstep(.24,.41,worn.x+worn.y*.41+grit.x*.323);
		base = mix(base,vec3(.298,.167,.076),wear*.54);
		rough = .354+worn.y*.16+grit.x*.128;
		gloss = .064;
		alloy = .094+.431*wear;
	} else if (finish==3 || finish==6) {
		vec2 thread=UV*vec2(420.,263.);
		base *= 1.+.15*cos(thread.x)*cos(thread.y)*(1.-smoothstep(1.1,3.47,length(fwidth(thread))))+.4*grit.x;
		rough = .78;
		RIM = .156;
		RIM_TINT = .37;
		gloss = .015;
	} else if (finish==5) {
		BACKLIGHT = base*.493;
		rough = .534;
	} else if (finish==10) {
		base *= .94+worn.x*.42+grit.x*.218+worn.y*.22;
		rough = .344+worn.y*.17;
		alloy = .348;
		gloss = .127;
	}
	vec3 ray = reflect(-eye,normal);
	ray.xz += worn*.021+grit.xy*.024;
	float grazing = pow(1.-clamp(abs(dot(normal,eye)),0.,1.),4.);
	vec3 reflected = polish(normalize(ray),clamp(rough*7.6-.56,1.06,3.47));
	vec3 warm = vec3(1.,.479,.177);
	vec3 bounce = interior ? vec3(.264,.152,.112)+signal_colour*.12 : vec3(.108,.107,.163);
	if (interior) {
		float skylight = max(normal.y,0.)*smoothstep(13.,14.2,p.z)*(1.-smoothstep(19.8,20.8,p.z));
		bounce += signal_colour*.138*skylight;
		float strip = abs(abs(p.x)-1.1);
		bounce += warm*.284*float(upper)/(1.+45.*strip*strip);
	} else {
		vec3 key = normalize(vec3(.73,.87,-.64));
		float incidence = max(dot(key,normal),0.);
		float glow = pow(max(dot(ray,key),0.),11.);
		float band = pow(clamp(1.-abs(ray.y-.064)*.72,0.,1.),8.);
		vec3 fill = mix(vec3(.82,.45,.29),vec3(.74,.84,1.12),smoothstep(-2.,4.,p.y));
		bounce += fill*(.171+.754*incidence);
		reflected += fill*(glow*1.82+band*.232);
		if (quay) {
			// Warm pools below the canopy and the two illuminated guide rails.
			vec2 gap = max(vec2(0.),abs(p.xz-vec2(19.27,1.4))-vec2(1.78,2.86));
			bounce += warm*max(0.,2.83-p.y)*.24/(1.+dot(gap,gap));
			if (upper && p.x>10.96 && p.x<18.21) {
				float stripe = abs(p.z-1.4)-1.109;
				bounce += warm*.61/(1.+64.*stripe*stripe);
			}
		} else if (upper && p.z<9.17) {
			float r = length(p.xz)-8.395;
			bounce += warm*.84/(1.+r*r*14.);
		}
	}
	ALBEDO = base*access*(1.-.143*alloy);
	EMISSION = access*(base*(bounce+warm*min(1.56,local.y*4.7))+
		reflected*mix(vec3(1.),base,alloy)*(gloss+(.224+.35*alloy)*grazing));
	ROUGHNESS = clamp(rough,.174,.86);
	METALLIC = alloy;
	SPECULAR = .412;
	if (finish==4 || finish==11) {
		bool hot = base.r>base.b*1.41;
		vec3 bulb = base*(hot ? vec3(1.,.83,.68):vec3(1.));
		EMISSION = bulb*(finish==4 ? 1.94:1.12);
		if (finish==11 && !hot && p.y>3.39) {
			// Coloured facets have a bright heart and a cold grazing reflection.
			float flare = .71+.47*abs(dot(normal,eye))+.29*grazing;
			EMISSION = bulb*flare*1.367+signal_colour*.109;
		}
		ALBEDO = base*.07;
	}
	// Compatibility composites light directly in sRGB. Keep the enamel and
	// reflected sky legible on the shaded side there, too.
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(max(vec3(0.),ALBEDO))*.86;
		EMISSION = sqrt(max(vec3(0.),EMISSION))*.89;
	}
}

void light() {
	float cosine = max(dot(NORMAL,LIGHT),0.);
	float shine = max(dot(NORMAL,normalize(VIEW+LIGHT)),0.);
	float power = max(4.,1.72/pow(max(.174,ROUGHNESS),4.));
	vec3 flux = LIGHT_COLOR*ATTENUATION*(LIGHT_IS_DIRECTIONAL ? 1.-shelter:1.);
	DIFFUSE_LIGHT += flux*.234*cosine*(1.-alloy*.49);
	SPECULAR_LIGHT += access*flux*mix(vec3(.108),ALBEDO*.827,alloy)*pow(shine,power)*
		min((power+8.)*.027,12.)*min(1.,cosine*3.74);
}
