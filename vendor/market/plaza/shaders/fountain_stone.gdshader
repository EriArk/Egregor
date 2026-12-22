// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    float r=length(p.xz);
    float band=abs(p.y-(r>1.6?.52:1.13));
    vec3 glaze=mix(vec3(.12,.34,.38),vec3(.24,.57,.55),smoothstep(.1,.8,p.y));
    vec3 stone=mix(vec3(.72,.63,.48),glaze,1.-smoothstep(.098,.108,band));
    float brass=1.-smoothstep(.012,.021+fwidth(p.y),abs(band-.117));
    ALBEDO=mix(stone,vec3(.91,.62,.24),brass);
    METALLIC=brass*.46;
    ROUGHNESS=.53-.22*brass;
}
