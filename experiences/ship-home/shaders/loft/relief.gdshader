// SPDX-License-Identifier: GPL-3.0-or-later
// Cast shadowless relief from the selected destination. Coordinate labels
// stay with the pilot's map. Here a brass hole marks the actual berth.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D sheets : repeat_disable, filter_linear;
uniform vec4 slot; // tile index XY, local pad UV
uniform vec3 leaf;
uniform vec3 water;
uniform float lamp;
varying vec3 local;
varying float crest;

float survey(vec2 uv) {
    return textureLod(sheets,(slot.xy*64.+vec2(.5)+clamp(uv,vec2(0.),vec2(1.))*63.)/vec2(textureSize(sheets,0)),0.).r;
}

void vertex() {
    crest = survey(UV);
    VERTEX += NORMAL*crest*.173;
    local = VERTEX;
}

void fragment() {
    vec3 n = normalize(cross(dFdx(local),dFdy(local)));
    if (dot(n,vec3(-.80756,.58979,0.))<0.) n = -n;
    float h = mix(crest,survey(UV),.74);
    float coast = smoothstep(.052,.125,h);
    float rim = 1.-smoothstep(.006,.094,abs(h-.079));
    vec2 delta = UV-.5;
    float d = length(delta);
    float aa = min(.019,fwidth(d)*.56);
    float ring = abs(fract(d*8.+.5)-.5);
    float grid = min(abs(delta.x),abs(delta.y));
    float wires = max(1.-smoothstep(.0,.035+aa*7.,ring),1.-smoothstep(0.,.0025+aa,grid));
    vec3 sea = water*water*.416+vec3(.011,.046,.113);
    sea += vec3(.16,.279,.31)*wires;
    vec3 metal = mix(vec3(.529,.298,.074),leaf*leaf*.79,smoothstep(.14,.225,h));
    metal = mix(metal,vec3(1.,.89,.68),smoothstep(.41,.847,h));
    float stripe = abs(fract(h*8.+.38)-.5);
    float edge = min(.19,fwidth(h)*3.881);
    metal *= 1.-.451*(1.-smoothstep(.015,.047+edge,stripe));
    float sun = clamp(dot(n,vec3(-.157,.81,-.564)),.0,1.);
    vec3 land = metal*(.456+.849*sun);
    vec3 ink = mix(sea,land,coast)+rim*vec3(.614,.413,.143);
    float pilot = distance(slot.zw,UV);
    float crosshair = max(1.-smoothstep(.012,.018,pilot),
                          1.-smoothstep(.001,.006+aa,abs(pilot-.043)));
    ink = mix(ink,vec3(1.,.384,.021),crosshair);
    ink += vec3(.948,.663,.145)*(.44+.41*lamp)/(1.+1420.*pilot*pilot);
    ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(ink,vec3(0.))) : ink;
}
