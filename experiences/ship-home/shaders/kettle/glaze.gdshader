// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 house;    // deterministic glaze, workshop, embroidered border
uniform vec4 fire;     // local time, heat, spindle angle, hand pressure
uniform vec4 supper;   // daylight, chosen tray, household stage, toast
uniform vec4 balance;  // angle of the tea cradle, cup, thermometer, shared meal
varying vec3 point;
varying flat float finish;
varying flat float stroke;

mat2 swivel(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c,-s),vec2(s,c));
}

void vertex() {
	float mark = round(COLOR.a*255.);
	finish = mod(mark,16.);
	stroke = floor(mark/16.);
	point = VERTEX;
	if (stroke > .5 && stroke < 4.5) {
		float heat = fire.y;
		float t = fire.x;
		if (stroke == 3.) {
			mat2 twist = swivel(-2.14+4.28*balance.z);
			vec2 pivot = vec2(0.,.198);
			VERTEX.xy = pivot+twist*(VERTEX.xy-pivot);
			NORMAL.xy = twist*NORMAL.xy;
		} else {
			// The pressure spring raises the lid by just a few mm. Keep
			// the spindle, petals and ceramic seat together under load.
			float lift = smoothstep(.26,.94,heat);
			float jitter = sin(23.*t)+.36*sin(37.*t+1.4);
			VERTEX.y += lift*(.007+.0019*jitter)+.0015*fire.w;
			if (stroke == 2.) {
				mat2 twist = swivel(fire.z);
				VERTEX.xz = twist*VERTEX.xz;
				NORMAL.xz = twist*NORMAL.xz;
			} else if (stroke == 4.) {
				float fold = 1.-smoothstep(.06,.84,heat);
				float edge = clamp((length(point.xz)-.03)/.087,.0,1.);
				VERTEX.xz *= 1.-edge*fold*.24;
				VERTEX.y += edge*(fold*.061+.002*lift*jitter);
				mat2 twist = swivel(.76*heat);
				VERTEX.xz = twist*VERTEX.xz;
				NORMAL.xz = twist*NORMAL.xz;
			}
		}
	} else if (stroke == 9.) {
		vec2 axle = vec2(.233,-.098);
		mat2 tilt = swivel(-balance.x);
		VERTEX.yz = axle+tilt*(VERTEX.yz-axle);
		NORMAL.yz = tilt*NORMAL.yz;
	} else if (stroke == 10.) {
		vec2 bowl = vec2(-.589,.208);
		VERTEX.xz = bowl+(VERTEX.xz-bowl)*(.65+.35*balance.y);
		VERTEX.y -= .058*(1.-balance.y);
	}
}

vec3 infusion(float mix_id) {
	if (mix_id < -.5) return vec3(.34,.44,.48);
	if (mix_id < .5) return vec3(1.,.68,.12);
	if (mix_id < 1.5) return vec3(.32,.93,.46);
	return vec3(.99,.19,.34);
}

void fragment() {
	vec3 color = COLOR.rgb;
	float time = fire.x;
	float heat = fire.y;
	float night = 1.-supper.x;
	float rough = .6;
	float shine = .16;
	float radiance = .09+.127*night;
	vec3 gloss = vec3(0.);
	vec3 n = NORMAL;
	float rim = 1.-clamp(abs(dot(n,VIEW)),.0,1.);
	float glaze = rim*rim;
	vec3 ray = reflect(-VIEW,n);
	float scale = max(length(dFdx(point)),length(dFdy(point)));
	float near_detail = 1.-smoothstep(.002,.007,scale);
	float grain = sin(719.*point.x+581.*point.z+sin(946.*point.y))*near_detail;
	float ribbon = smoothstep(.42,.74,ray.y)*(1.-smoothstep(.78,.92,ray.y));
	float window = smoothstep(.63,.86,ray.x)*smoothstep(-.12,.44,ray.y);
	vec3 light = vec3(.65,.89,1.)*(.55*ribbon+.73*window);
	light += vec3(1.,.56,.21)*(.64*smoothstep(.19,.77,-ray.x)*smoothstep(-.16,.77,ray.y));
	if (finish == 1.) {
		// Two broad strips of reflected window and copper-coloured bounce.
		rough = .31;
		shine = .30;
		color *= .94+.054*grain+.08*ray.y;
		gloss = .46*color*light+.16*glaze*color;
	} else if (finish == 2. || finish == 8. || finish == 10. || finish == 12.) {
		rough = finish==8. ? .33 : .28;
		shine = .26;
		float band = .5+.5*sin(194.*point.y+3.2*sin(point.x*21.+house.x*6.));
		color *= .962+.044*band+.018*grain;
		if (finish == 8.) {
			color *= vec3(.947+.125*house.x, .963+.095*house.y, 1.08-.125*house.x);
		}
		if (stroke == 10.) {
			color = mix(color,infusion(supper.y)*.83,balance.y*.7);
			light *= .89+.09*sin(15.*time+point.z*67.);
		}
		gloss = (.122+.11*glaze)*light + vec3(.047,.068,.097)*glaze;
	} else if (finish == 3. || finish == 6. || finish == 0.) {
		// Woven crossings and cut timber. Fade the fine threads before
		// a camera step can turn the weave into a screen-space pattern.
		vec2 weft = vec2(point.x+point.y*.66,point.z+point.y*.83);
		float thread = sin(weft.x*717.)*sin(weft.y*694.);
		if (finish == 0.) thread = sin(440.*point.z+2.4*sin(point.x*28.));
		color *= .982+.079*thread*near_detail;
		rough = .78;
		if (stroke == 11.) {
			radiance += .081*supper.z+.17*supper.w;
		}
	} else if (finish == 9. || finish == 11.) {
		// Toasted crumb with a warm, flour-softened silhouette.
		float speck = sin(point.x*617.+point.z*461.)*sin(point.y*691.+point.z*373.);
		color *= .946+.066*speck*near_detail;
		color += vec3(.087,.04,.012)*rim;
		gloss = vec3(.043,.017,.003)*(1.-glaze);
		rough = .81;
	} else if (finish == 5.) {
		color *= .93+.094*sin(19.*UV.y+house.y*6.);
		gloss = .102*glaze*color;
		rough = .56;
	} else if (finish == 13.) {
		if (stroke < 6.) color = infusion(supper.y);
		radiance += .15+.19*heat;
		gloss = .18*glaze*color;
		rough = .32;
	}
	if (stroke == 5.) {
		float hot = smoothstep(.03,.78,heat);
		if (finish == 4.) color = mix(vec3(.23,.097,.061),vec3(1.,.44,.072),hot);
		if (finish == 13.) {
			// The two tubes share the dial scale. The meniscus rises
			// from the bottom ring to the top, even at a slow simmer.
			float edge = .137 + .088*balance.z - point.y;
			float filled = smoothstep(-.0015,.0015,edge);
			color = mix(vec3(.062,.132,.164),color,filled);
			gloss = vec3(.11,.17,.19)*glaze+.35*(1.-smoothstep(.0,.003,abs(edge)));
			hot *= filled;
		}
		radiance += hot*(.32+.039*sin(time*7.3));
	}
	if (stroke >= 6. && stroke <= 8.) {
		float chosen = 1.-step(.5,abs(supper.y-(stroke-6.)));
		radiance += chosen*(.63+.064*sin(time*3.6));
		gloss += chosen*vec3(.118,.081,.046);
		if (supper.y > -.5) color *= .69+.31*chosen;
	}
	if (finish == 9. || finish == 10.) {
		radiance += .07*balance.w + .06*supper.w;
	}
	vec3 bounce = color*radiance+gloss;
	ALBEDO = OUTPUT_IS_SRGB ? color : color*color;
	EMISSION = OUTPUT_IS_SRGB ? bounce : bounce*bounce;
	ROUGHNESS = rough;
	SPECULAR = shine;
}
