// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 stone;

void vertex() {
 stone = VERTEX;
}

void fragment() {
 // One tilted bed through the whole fragment. Keep both grain projections
 // on the rock, including the back and the two poles of the original mesh.
 float bed = dot(stone, vec3(.24, 1., -.31));
 vec2 plane = vec2(stone.x + .47*stone.z, bed);
 float cloud = texture(grain, plane*.22).r - .5;
 float shale = texture(grain, vec2(stone.z - .32*stone.x, bed)*vec2(.38, .92)).r - .5;
 float ice = step(COLOR.r, COLOR.b);
 float h = bed + cloud*.33 + shale*.072;
 float pixel = fwidth(bed);
 float cap = smoothstep(.05-pixel, .32+pixel, h);
 float ledge = 1. - smoothstep(.015, .085+pixel, abs(h+.17));
 ledge *= 1. - smoothstep(.04, .21, pixel);
 vec3 mineral = mix(vec3(.97,.74,.49), vec3(.82,.94,.97), ice);
 vec3 base = COLOR.rgb * (.91 + .39*cloud + .24*shale);
 base = mix(base, mineral, .39*cap + .27*ledge);
 base *= 1. - .21*smoothstep(.22,.56,-h);
 ALBEDO = OUTPUT_IS_SRGB ? base : base*base;
}

void light() {
 // The environment already supplies the cold side. Let the real field
 // light turn across the fractured faces, without self-lit veins.
 float facing = dot(NORMAL,LIGHT);
 float diffuse = LIGHT_IS_DIRECTIONAL ? .055 + .41*max(0., .16 + .84*facing) : max(0.,facing)/PI;
 DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * diffuse;
}
