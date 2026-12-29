// SPDX-License-Identifier: GPL-3.0-or-later
// A continuous floor. Gold wire follows the walking lanes around the mosaic.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D windows : repeat_disable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear_mipmap;
uniform sampler2D flower : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 house;
uniform vec3 trim;
uniform vec3 sky;
uniform float atmosphere;
uniform vec4 shift;
varying vec2 point;
varying vec3 eye;

void vertex() {
	point = VERTEX.xz;
	eye = -(transpose(mat3(MODELVIEW_MATRIX))*MODELVIEW_MATRIX[3].xyz);
}

float line(float d,float width,float aa) {
	return 1.-smoothstep(max(.0,width-aa),width+aa,abs(d));
}

vec3 parquet(vec2 p, vec3 brush, float aa) {
	vec2 tile = vec2(.283,1.468);
	vec2 plank = p;
	plank.y += .471*floor(plank.x/tile.x+.5);
	vec2 seam = abs(fract(plank/tile)-.5)*tile;
	vec3 base = vec3(.521,.236,.087);
	if (atmosphere>.5 && atmosphere<1.5) {
		// Octagonal salt-glazed flags and a fired inset at every joint.
		vec2 q = abs(fract(p/.613)-.5)*.613;
		float corner = q.x+q.y-.456;
		float key = smoothstep(.147-aa,.147+aa,abs(corner));
		base = mix(vec3(.456,.383,.273),vec3(.598,.527,.396),key);
		base = mix(base,.143+house*house*.449,smoothstep(-aa,aa,corner));
		base *= 1.-.735*line(corner,.007,aa);
		seam = vec2(.3065)-q+step(0.,corner);
	} else if (atmosphere>1.5) {
		// Cross-lapped bamboo mats. Alternate warp and weft every block.
		vec2 block = floor(p/.632);
		bool vertical = mod(block.x+block.y,2.)<1.;
		float pick = vertical ? p.x : p.y;
		seam = (.5-abs(fract(p/.632)-.5))*.632;
		float ribbon = line(fract(pick/.158)-.5,.049,min(.36,aa/.158));
		base = (vertical ? vec3(.429,.224,.11) : vec3(.348,.151,.072))*(1.-ribbon*.33);
	} else {
		float rag = texture(grain,p*vec2(1.341,.211)).g-.5;
		vec2 board = floor(plank/tile+.5);
		float stain = fract(dot(board,vec2(.639,.393)))-.5;
		float pin = length(seam-vec2(.036,.049));
		float steel = line(pin,.009,aa)*(1.-smoothstep(.003,.012,aa));
		base *= max(.4,.922+rag*.77+stain*.202);
		base *= 1.-.702*steel;
	}
	base *= 1.+brush.y*.646+brush.z*.367;
	float gap = min(seam.x,seam.y);
	return base*(1.-.668*line(gap,.005,aa)+.123*line(gap-.014,.006,aa));
}

vec3 phase_colour(float phase) {
	if (phase<.5) return vec3(.128,.063,.035);
	if (phase<1.5) return vec3(.882,.432,.147);
	if (phase<2.5) return vec3(1.,.197,.033);
	if (phase<3.5) return vec3(1.,.774,.394);
	if (phase<4.5) return vec3(.162,.999,.633);
	return vec3(.256,.71,1.);
}

void fragment() {
	float day = shift.w;
	vec2 p = point-vec2(0.,.10);
	vec3 v = normalize(eye-vec3(point.x,0.,point.y));
	vec3 brush = texture(grain,point*vec2(.507,.619)).rgb-.5;
	float aa = min(.045,.49*max(fwidth(p.x),fwidth(p.y)));
	vec3 ware = parquet(p,brush,aa);
	vec2 q = abs(p);
	vec3 blue = house*house*.436+.017;
	vec3 gold = vec3(.872,.469,.115)*(1.+.37*brush.b);
	// Paired lines and studs. The seat-side border stops at both jambs.
	float radius = length(q);
	float lane = min(abs(q.x-.921),abs(q.y-.852)+max(q.x-3.388,0.));
	float frame = min(abs(q.x-3.276),min(abs(p.y+2.616),abs(p.y-4.849)));
	frame += max(p.y-2.758,0.);
	float groove = min(lane,frame);
	float edge = 1.-smoothstep(.066,.077,groove);
	ware = mix(ware,blue,edge);
	float wire = line(groove-.064,.012,aa);
	vec2 stud = abs(fract(p/.333)-.5);
	float stud_d = mix(stud.y,stud.x,step(abs(q.y-.852),abs(q.x-.921)))*.333;
	wire = max(wire,line(groove+stud_d,.035,aa));
	wire = max(wire,line(radius-1.386,.02,aa));
	float disc = 1.-smoothstep(1.29-aa,1.29+aa,radius);
	vec3 design = texture(flower,p/2.58+.5,-.32).rgb;
	vec3 tile = vec3(.008,.029,.043);
	tile = mix(tile,trim*trim*.586+.019,design.g);
	tile = mix(tile,vec3(.761,.574,.294),design.b);
	ware = mix(ware,tile,disc);
	wire = mix(wire,smoothstep(.126,.971,design.r),disc);
	ware = mix(ware,gold,wire);
	// Project the two real cartoons with one soft, oblique daylight sample.
	float throw_length = 5.73-point.y;
	vec2 pane = vec2(point.x-throw_length*.434,throw_length*.775);
	vec2 aperture = vec2(abs(pane.x)-4.182,pane.y-.765);
	float rise = max(0.,1.-aperture.x*aperture.x*.342);
	float rim = max(abs(aperture.x)-1.712,max(-aperture.y,aperture.y-1.976-.95*sqrt(rise)));
	float sun = 1.-smoothstep(-.11,.155,rim);
	sun *= .225+.771*smoothstep(.0,.148,abs(abs(aperture.x)-1.131));
	vec2 uv = vec2((pane.x<0. ? .75 : .25)-aperture.x*sign(pane.x)/6.84,1.-aperture.y/2.93);
	vec3 coloured = textureLod(windows,uv,2.4).rgb;
	vec3 air = mix(vec3(.246,.382,.658),sky,day);
	vec3 amber = vec3(1.,.542,.236);
	vec3 light = mix(vec3(.318,.288,.369),vec3(.762,.718,.671),day);
	light += (.673-.429*day)*amber*max(0.,1.-radius*.217);
	light += air*.32*(1.-smoothstep(.367,2.011,q.x+.163*p.y));
	light += (.441+1.862*coloured*coloured)*sun*day;
	// A broad clerestory reflection cut by the ribs. Keep the medallion
	// legible in the foreshortened view immediately inside the doors.
	float slot = 1.-smoothstep(.97,1.264,abs(point.x+.211*point.y-.61));
	float rib = abs(fract((point.y+.058*point.x)/2.855+.457)-.5);
	light += vec3(1.,.864,.652)*day*.209*slot*smoothstep(.018,.084,rib)*(1.-disc);
	float tread = min(1.,min(abs(3.478-q.x),abs(p.y+2.914)));
	light *= .861+.139*smoothstep(.071,.977,tread);
	vec2 gate = p-vec2(0.,4.932);
	light += amber*(.64-.417*day)/(1.+dot(gate,gate)*.831);
	vec2 end = vec2(q.x-3.246,p.y);
	light += phase_colour(p.x<0. ? shift.x : shift.z)*.283/(1.+dot(end,end));
	vec2 north = p+vec2(0.,2.778);
	light += phase_colour(shift.y)*.323/(1.+dot(north,north));
	float gloss = .046+.034*disc+.191*wire;
	vec2 projected = point-v.xz*2.63/max(.31,v.y);
	float spec = 1.-smoothstep(.35,1.73,abs(projected.x));
	float window = 1.-smoothstep(.039,.961,abs(projected.y-5.702));
	vec3 gleam = air*spec*.415+(amber+day*sky)*window*.786;
	gleam += coloured*sun*day*.564;
	gleam += gold*wire*.376;
	float ao = texture(contacts,UV).r;
	vec3 result = (light*ware+gloss*gleam)*(.056+.944*ao*ao);
	result /= 1.+.73*max(vec3(0.),result-.43);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(vec3(0.),result)) : result;
}
