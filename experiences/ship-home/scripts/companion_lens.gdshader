// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_schlick_ggx;
uniform float side = 1.;
uniform vec2 gaze;
uniform vec2 shutters;
varying vec2 optic;

void vertex() {
    // UV and UV2 store closed and smiling sections of the two shutters.
    // Moving the aperture leaves the iris circular through the whole blink.
    VERTEX.yz = mix(VERTEX.yz, mix(UV,UV2,shutters.y), shutters.x);
    // Both catchlights reflect the same window on the shared mesh.
    optic = vec2(VERTEX.x * side, VERTEX.y);
}

void fragment() {
    vec2 p = (optic - gaze) / vec2(.127,.15);
    float r = length(p);
    float aa = clamp(fwidth(r),.008,.3);
    float v = clamp(.48 - p.y*.53,.0,1.);
    float t = atan(p.y,p.x+.00001);
    float etch = .051*(sin(t*38.+r)+sin(t*81.-r*7.)+sin(t*153.+r*6.))*max(0.,1.-10.*aa);
    vec3 green = mix(vec3(.012,.049,.038),vec3(.242,.784,.337),v);
    green *= .73 + etch + .26*sin((r-.52)*6.);
    green += vec3(.21,.084,.013)*(1.-smoothstep(.54,.67,r));
    vec3 pupil = mix(vec3(.012,.003,.006),vec3(.022,.028,.016),v);
    vec3 iris = mix(pupil,green,smoothstep(.493-aa,.493+aa,r));
    iris *= 1.0-.73*smoothstep(.805,1.,r);
    vec3 ivory = mix(vec3(.106,.075,.029),vec3(.92,.80,.494),v);
    vec3 glass = mix(iris,ivory,smoothstep(1.-aa,1.+aa,r));
    glass *= COLOR.r;
    float gleam = 1.-smoothstep(.139-aa,.139+aa,length(p-vec2(-.306,.278)));
    gleam += 1.-smoothstep(.090-aa,.090+aa,length(p-vec2(.007,.424)));
    float edge = 1.-smoothstep(.052-aa,.052+aa,length(p-vec2(.409,-.496)));
    float lid = step(.5,COLOR.a);
    ALBEDO = mix(glass*.42,COLOR.rgb*COLOR.rgb,lid);
    EMISSION = mix(glass*.495 + gleam*vec3(2.58,1.92,.93)+edge*vec3(.47,.98,.666),vec3(.003,.001,.0012),lid);
    METALLIC = .13;
    ROUGHNESS = mix(.213,.279,lid);
    SPECULAR = .30;
}
