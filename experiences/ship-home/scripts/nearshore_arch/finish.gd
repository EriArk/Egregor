# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One opaque finish for Threshold joinery. Borrow just the Orchard grain field.
## UVs follow the cut, UV2 selects the trade and the age of the surface.
const Wharf = preload("res://scripts/pier03/wharf/wharf.gd")
static var resident: WeakRef

const COAT := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying flat int trade;
varying vec3 pigment;
varying vec3 point;
void vertex() {
	trade = int(round(UV2.x));
	pigment = OUTPUT_IS_SRGB ? COLOR.rgb * .89 : pow(COLOR.rgb, vec3(2.2));
	point = VERTEX;
}
void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec4 sample_coat = texture(grain, UV);
	vec3 fleck = sample_coat.gba - .5;
	float patina = UV2.y;
	float wear = smoothstep(.14, .38, fleck.y + fleck.z*.46) * patina;
	float foot = smoothstep(-.04, .52, point.y);
	float edge = pow(clamp(1. - abs(dot(n, VIEW)), .0, 1.), 3.);
	vec3 col = pigment;
	vec3 shine = vec3(0.);
	float rough = .73;
	float metal = 0.;
	if (trade == 0) {
		col *= clamp(1. + (sample_coat.r-.5)*1.38 + fleck.x*.41, .55, 1.48);
		col = mix(col, vec3(.315,.202,.114), wear*.51);
		rough = .49 + .23*patina + fleck.x*.21;
	} else if (trade == 1 || trade == 6) {
		// The reflected horizon travels across the rolled brass and bottle glass
		// even when the mobile camera has no environment reflection probe.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
		float sky = smoothstep(-.23,.33,ray.y + fleck.y*.06);
		float ribbon = 1.-smoothstep(.024,.121,abs(ray.y + .31*ray.x-.35));
		vec3 bounce = mix(vec3(.33,.145,.068),vec3(.54,.84,1.),sky);
		if (trade == 1) {
			col = mix(col*(1.+fleck.y*.25),vec3(.067,.24,.19),wear*.86);
			metal = .69;
			rough = .235+.14*patina+fleck.z*.13;
			shine = col*bounce*(.37+edge*.33+ribbon*.59);
		} else {
			col *= .55+sky*.41;
			metal = .24;
			rough = .17+fleck.y*.06;
			shine = bounce*(.094+edge*.39+ribbon*.23)+col*.12;
		}
	} else if (trade == 2 || trade == 8) {
		col *= 1.+fleck.y*.33+fleck.z*.14;
		col = mix(col, vec3(.37,.158,.061), wear*.62);
		metal = trade == 2 ? .16 : .06;
		rough = (trade == 2 ? .31 : .4)+patina*.17+fleck.y*.17;
		shine = col*(.04+edge*.18);
	} else if (trade == 3) {
		col *= 1.+fleck.z*.29+fleck.y*.16;
		shine = col*(.058+edge*.17);
	} else if (trade == 4) {
		rough = .26;
		col *= .18;
		shine = pigment*(1.37-.49*edge);
	} else {
		col *= 1.+fleck.y*.36+fleck.z*.27;
		if (trade == 5) { shine = col*.14; }
	}
	// A warm bounce below the beam line, independent of the sky clock.
	float recess = 1.-smoothstep(3.84,4.24,max(abs(point.x),abs(point.z)));
	float room = recess*(1.-smoothstep(3.38,4.74,point.y));
	float hem = 1.-.16*(1.-smoothstep(.0,.47,abs(point.y-3.94)));
	float shade = (.67+.33*foot)*hem;
	NORMAL = n;
	ALBEDO = col*shade;
	EMISSION = shine + col*shade*(vec3(.021)+room*vec3(.166,.105,.064));
	METALLIC = metal;
	ROUGHNESS = clamp(rough,.12,.94);
	SPECULAR = .43;
}
"""

static func shared() -> ShaderMaterial:
	if resident:
		var previous := resident.get_ref() as ShaderMaterial
		if previous:
			return previous
	var shader := Shader.new()
	shader.code = COAT
	var enamel := ShaderMaterial.new()
	enamel.shader = shader
	enamel.resource_name = "Nearshore joinery"
	enamel.set_shader_parameter("grain", Wharf._map("grain"))
	resident = weakref(enamel)
	return enamel
