// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D enamel : repeat_disable, filter_linear_mipmap;
instance uniform float inside_sill = -99.;
// Straight travel and bend radius of the two tambour tracks.
uniform vec2 rail;
instance uniform float leaf_feed = -1.;
instance uniform float inner_travel = -1.;
instance uniform bool enclosed = false;
varying float shelter;
varying float contact;
varying float metallic;
varying vec3 point;
varying vec3 local_normal;
varying vec3 colour;
varying flat int finish;

// Sub-metre plating seams and recessed screw heads. Thickness is measured
// across the *surface*, not in screen-space pixels.
float stroke(float d, float radius, float pixel) {
	float aa=.5*pixel;
	return (1.-smoothstep(radius-aa, radius+aa, d))*min(1., 2.*radius/pixel);
}

vec3 plating(vec3 p, vec3 paint, vec2 wear, vec2 cover, float pixel, bool top) {
	vec2 planar=vec2(p.x, (.26-p.z)/1.025);
	float radius=length(planar);
	float angle=atan(planar.x,planar.y+.00001);
	float divisions=top?14.:16.;
	float bay=angle*divisions/(2.*PI);
	float course=(radius-5.61)*1.03;
	vec2 seam=abs(fract(vec2(bay,course)+.5)-.5)*vec2(2.*PI*radius/divisions,.971);
	if(!top && cover.x>3.5){
		// The stepped surfaces around the launch bay are separate pressed
		// plates. Continue their seams over the compound-curved shoulders.
		vec2 panels=cover.x<7.8 ? vec2((cover.x-4.)/1.16667,cover.y/1.16667) :
			(cover.x<11.9 ? vec2((cover.x-8.)/1.9,cover.y/1.15):
			vec2((cover.x-12.)/1.075,cover.y/.9));
		seam=abs(fract(panels+.5)-.5);
	}
	float gap=min(seam.x,seam.y);
	float worn=max(0.,.26+wear.x+wear.y*.43);
	if (top) {
		// Two ribbons are painted along the cheek, from the bow pennant
		// back beneath the nacelles. The seams continue across the paint.
		float path=1.32+3.73*smoothstep(-6.35,-.38,p.z)-2.91*smoothstep(.34,5.9,p.z);
		float width=.372+.111*smoothstep(-6.22,-1.37,p.z);
		float edge=abs(abs(p.x)-path)-width;
		float stripe=1.-smoothstep(-pixel*.5,pixel*.5,edge);
		paint=mix(paint,vec3(.005,.076,.106),stripe);
		paint*=1.-.185*stroke(abs(edge),.006,pixel);
	}
	float chips=smoothstep(.221,.373,wear.x*.68+wear.y*.85)*max(0.,1.-gap*11.);
	paint=mix(paint,vec3(.201,.137,.071),chips*.75);
	float fleck=max(0.,1.-gap*13.)*worn;
	paint*=1.-fleck*.364;
	paint*=1.-.86*stroke(gap,.0056,pixel);
	paint+=vec3(.143,.112,.084)*stroke(abs(gap-.0083),.0024,pixel);
	float pin=length(seam-vec2(.055,.062));
	paint*=1.-.79*stroke(pin,.014,pixel);
	paint+=vec3(.254,.202,.138)*stroke(pin,.009,pixel);
	return paint;
}

void vertex() {
	// Only a feeding ramp plate overrides inside_sill. Hide its length
	// inside the cassette without changing the spacing of the edge lights.
	point=VERTEX;
	VERTEX.z=max(VERTEX.z,inside_sill);
	if (leaf_feed >= 0.) {
		float side=sign(VERTEX.x);
		float run=abs(VERTEX.x)+leaf_feed;
		float angle=clamp((run-rail.x)/rail.y,.0,PI*.5);
		float c=cos(angle);
		float s=sin(angle);
		float r=rail.y+VERTEX.z;
		VERTEX.x=side*(min(run,rail.x)+r*s);
		VERTEX.z=r*c-rail.y-max(.0,run-rail.x-rail.y*PI*.5);
		NORMAL.xz=mat2(vec2(c,-side*s),vec2(side*s,c))*NORMAL.xz;
	}
	// The shutter rides in five tracks at different depths. Earlier
	// panels catch the later ones, then feed together into the pocket.
	if (inner_travel >= 0.) {
		float slot=round((VERTEX.z-2.095)/.055);
		VERTEX.x+=sign(VERTEX.x)*min(inner_travel,(4.-slot)*.368);
	}
	local_normal=NORMAL;
	colour=pow(max(COLOR.rgb,vec3(0.)), vec3(2.2));
	finish=int(round(COLOR.a*255.));
}

void fragment() {
	vec3 paint=colour;
	vec3 n=normalize(local_normal);
	float pixel=max(.00025,max(length(dFdx(point)),length(dFdy(point))));
	vec2 patch=vec2(point.x+.416*point.y,point.z-.813*point.y);
	vec4 finish_map=texture(grain, patch*.685);
	vec2 aged=finish_map.ba-.5;
	vec2 dust=texture(grain, patch*2.74).ba-.5;
	float bevel=smoothstep(4.,47.,length(fwidth(n))/pixel);
	float rough=.352;
	float metal=.04;
	float polish=.095;
	float occ=pow(max(.046,UV2.x),1.46);
	float sunlight=1.;
	vec2 spill=vec2(0.);
	if (finish==6 || finish==7) {
		vec2 st=(point.xz-vec2(0.,.26))/13.5+.5;
		st.y=.5*(st.y+(finish==7?1.:0.));
		vec4 mask=texture(enamel,st);
		float projected=smoothstep(.24,.48,abs(n.y));
		occ=mix(occ,pow(max(.072,mask.r),1.84),projected);
		sunlight=mask.g;
		occ*=.734+.266*sunlight;
		spill=mask.ba;
	} else if(point.y>.98 && point.z>3.82 && abs(point.x)<3.19){
		// Broad rolled wing between the intake collars.
		occ=max(.684,occ);
	}

	if(leaf_feed>=0.) {
		float x=abs(point.x)+leaf_feed;
		float gasket=smoothstep(1.25,1.71,x)+.29*smoothstep(.84,.967,abs(point.y));
		occ*=1.-min(.61,gasket*.57);
		float seam=abs(fract(point.x/.104+.5)-.5)*.104;
		paint*=1.-.152*stroke(seam,.0023,pixel);
	} else if(!enclosed && point.y<-.719){
		float emitter=length(vec2(abs(point.x)-3.92,abs(point.z-.26)-3.98));
		if(emitter<.61) occ=max(occ,.61);
	}
	bool tunnel=point.z>1.62 || (enclosed && point.y<-.5);
	float cabin_radius=length(vec2(point.x/3.14,(point.z+1.54)/2.58));
	bool inside=enclosed && ((tunnel && point.z<5.64) || (!tunnel && point.y<1.265 && cabin_radius<.959));
	shelter=inside ? 1. : 0.;
	contact=occ;
	if(finish==0) {
		bool flooring=inside && point.y<.20;
		vec2 grain_uv=flooring ? point.xz*vec2(.73,.32) : UV*vec2(.62,.48);
		vec4 rings=texture(grain,grain_uv);
		if(flooring){
			vec2 board=point.xz*vec2(4.76,.81);
			board.y+=floor(board.x)*.48;
			vec2 joint=abs(fract(board+.5)-.5)*vec2(.21,1.23);
			paint*=1.-.58*stroke(min(joint.x,joint.y),.0028,pixel);
		}
		paint*=clamp(1.+1.62*(rings.r-.527)+.72*(finish_map.g-.51),.32,1.47);
		rough=.448+(rings.g-.51)*.23;
	} else if(finish==1) {
		paint*=max(.59,.988+aged.x*.39+dust.x*.28+bevel*.23);
		metal=.693;
		rough=.285+aged.y*.19+dust.x*.11-bevel*.07;
		polish=.455;
	} else if(finish==2 || (finish>=6 && finish<=8)) {
		if(finish==6 || finish==7) {
			paint=plating(point,paint,aged,UV,pixel,finish==6);
		}
		float chipped=inside ? 0. : bevel*smoothstep(.242,.419,aged.x*.84+dust.y*.25+aged.y*.58);
		paint=mix(paint,vec3(.284,.176,.081),chipped*.64);
		paint*=max(.74,1.+aged.x*.153+dust.y*.129);
		metal=.12+chipped*.49;
		rough=.318+aged.x*.122+aged.y*.183+dust.y*.074;
	} else if(finish==3 || finish==5) {
		paint*=1.+.342*dust.x+.233*aged.y;
		rough=.79;
		polish=.017;
	} else if(finish==10) {
		vec2 ribs=fract((point.xz*mat2(vec2(16.,11.),vec2(11.,-16.)))+.5)-.5;
		float tread=1.-smoothstep(.048,.132,min(abs(ribs.x),abs(ribs.y)));
		paint*=1.+.58*tread*(1.-smoothstep(.005,.056,pixel))+.33*aged.x;
		rough=.61+.19*aged.y;
		metal=.23;
	}

	// An intentionally low, cool grazing band separates the ship from
	// dark space. The warm lower bounce picks out the bellies of the pods.
	float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
	vec3 ray=reflect(-VIEW,NORMAL)*mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX);
	ray.xz+=aged*.028+dust*.017;
	float horizon=pow(max(0.,1.-abs(ray.y-.069)),5.);
	float star=pow(max(0.,dot(normalize(ray),vec3(-.52,.79,.321))),13.);
	vec3 sky=mix(vec3(.194,.087,.041),vec3(.194,.298,.49),smoothstep(-.71,.59,ray.y));
	vec3 bounce=mix(vec3(.142,.094,.073),vec3(.18,.219,.298),smoothstep(-.67,.94,n.y));
	vec3 reflection=sky+vec3(.72,.88,1.)*(.39*horizon+.91*star);
	float brilliance=polish+(.21+.26*metal)*edge;
	vec3 lamp=vec3(1.,.389,.094)*min(1.73,UV2.y*6.42);
	if(finish==6 || finish==7) {
		lamp=vec3(1.,.318,.078)*spill.x*1.71+vec3(.064,.743,.634)*spill.y;
	}
	vec3 diffuse=paint*occ;
	if(inside){
		bounce=vec3(.068,.032,.023);
		if(tunnel) {
			// The separate leaves remain in shadow under the ceiling ribs.
			float overhead=1.-smoothstep(.31,2.14,-point.y-.35);
			bounce+=vec3(.39,.183,.071)*overhead;
			lamp*=.87;
		} else {
			// Reading lamps, a pin spot over the helm and cool light from
			// the instruments. All heights are in the scaled outer cabin.
			vec3 to_lamp=vec3(1.69-abs(point.x),.872-point.y,-1.56-point.z);
			vec3 to_helm=vec3(-point.x,1.174-point.y,-2.89-point.z);
			float pool=.51/(.154+dot(to_lamp,to_lamp));
			float spot=.508/(.168+dot(to_helm,to_helm));
			pool*=.58+.42*max(0.,dot(vec3(sign(point.x)*n.x,n.y,n.z),normalize(to_lamp)));
			spot*=.52+.48*max(0.,dot(n,normalize(to_helm)));
			vec3 warmth=vec3(1.,.533,.187);
			bounce+=warmth*(pool+spot)+vec3(.053,.141,.213)*smoothstep(2.37,3.85,-point.z);
			// A warm pilot lamp and the reflected instrument strip distinguish
			// the headrest and rolled edges from the shadowed rear bulkhead.
			if (abs(point.x)<.476 && point.z<-2.16 && point.z>-3.15) {
				float piping=smoothstep(.76,.96,point.y);
				diffuse=mix(diffuse,paint,.45+.15*piping);
				bounce+=vec3(.38,.16,.061)*(.61+.39*piping);
				bounce+=vec3(.02,.23,.27)*max(0.,-n.z)*smoothstep(-.75,-.28,-point.y);
			}
			lamp*=.69;
			if (finish==0 && point.y<.20) {
				diffuse*=.32+.18*smoothstep(.3,.72,length(to_lamp.xz));
			}
		}
		brilliance*=.13;
	}
	float skylight=max(0.,dot(n,vec3(-.502,.746,-.425)));
	if (!inside) {
		bounce+=vec3(.264,.154,.073)*sunlight*skylight;
		if(point.y<-.69) {
			bounce*=vec3(.61,.52,.42);
			float lens=length(vec2(abs(point.x)-3.92,abs(point.z-.26)-3.98));
			float warm=1.-smoothstep(.57,1.28,lens);
			float glow=smoothstep(.919,1.64,-point.y)*warm;
			lamp+=vec3(.059,.616,.478)*glow;
			reflection=mix(reflection,vec3(.087,.982,.646),glow*.44);
		}
	}
	ALBEDO=diffuse;
	metallic=metal;
	SPECULAR=.43;
	METALLIC=metal;
	ROUGHNESS=clamp(rough,.153,.89);
	EMISSION=diffuse*(bounce*.52+lamp*.52)+reflection*mix(vec3(.62),paint,metal)*brilliance*occ*.76;
	if (finish==8 && enclosed) {
		// Gloss of the pressure visor, with warm ceiling lights high on
		// the bubble and the cool line of instruments reflected below.
		float dash=exp(-16.*abs(ray.y+.473));
		float lamps=exp(-23.*abs(ray.y-.47))*max(.0,1.-abs(abs(ray.x)-.51)*3.);
		ALBEDO=paint*.43;
		METALLIC=.64;
		ROUGHNESS=.23;
		EMISSION+=vec3(.043,.429,.566)*(.057+.69*dash)+vec3(1.,.514,.211)*lamps;
		EMISSION+=vec3(.64,.762,.98)*(edge*.59+star*.413);
	}
	if(finish==4 || finish==11) {
		ALBEDO=paint*.075;
		EMISSION=colour*(finish==4 ? 2.52 : 1.06);
		if(colour.r>colour.g) EMISSION*=vec3(1.,.61,.28);
	}
}

// The scale model is not a shadow caster. Prevent sunlight from passing
// through the cabin roof and control glints on very thin rolled edges.
void light(){
	vec3 light_colour=LIGHT_COLOR*ATTENUATION;
	if(LIGHT_IS_DIRECTIONAL) light_colour*=vec3(1.,.946,.881);
	float slope=max(0.,dot(NORMAL,LIGHT));
	float direct=LIGHT_IS_DIRECTIONAL ? 1.-.896*shelter : 1.;
	float strength=LIGHT_IS_DIRECTIONAL ? .162 : .173;
	DIFFUSE_LIGHT+=light_colour*(slope*strength*direct)*(1.-metallic*.52);
	vec3 h=normalize(VIEW+LIGHT);
	float hdot=max(0.,dot(h,NORMAL));
	float r=max(.029,ROUGHNESS*ROUGHNESS);
	float power=max(4.,1.1/(r*r));
	float glint=pow(hdot,power)*min((power+8.)*.019,8.);
	vec3 tint=mix(vec3(.079),ALBEDO*.68,metallic);
	SPECULAR_LIGHT+=contact*direct*light_colour*glint*tint*min(slope*3.,1.);
}
