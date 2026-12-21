// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

// Curved guards over the hopper and the live printer. No screen copy or
// depth-writing layer between the player, job labels and moving print head.
varying vec3 point;

void vertex() {
    point = VERTEX;
}

void fragment() {
    vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
    float rim = 1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
    float side = abs(ray.y-.47-.054*ray.x);
    float strip = (1.-smoothstep(.009,.078,side))*.42;
    strip += .31*(1.-smoothstep(.003,.018,abs(side-.144)));
    float glass = (1.-smoothstep(.06,.55,abs(ray.x+.493)))*.11;
    float glint = (1.-smoothstep(.006,.065,abs(ray.z-.39*ray.x-.63)))*.24;
    float fresnel = rim*rim;
    float glow = (glass+glint+strip)*(.29+.68*rim);
    if (point.x>.01) glow *= 1.-.53*smoothstep(1.164,1.26,point.y);
    float tint = .047+.215*fresnel;
    ALBEDO = mix(vec3(.045,.18,.207),vec3(.96,.914,.786),glow/(tint+glow));
    ALPHA = min(.57,tint+glow);
}
