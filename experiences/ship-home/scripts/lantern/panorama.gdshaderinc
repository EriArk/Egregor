// SPDX-License-Identifier: GPL-3.0-or-later
// Terminal-space, box-projected reflections from the actual fittings.
uniform sampler2D radiance : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool anchored = true;

vec3 polish(vec3 p, vec3 r, float width) {
    float k = 2.;
    vec3 centre = vec3(0.,1.47,1.7);
    vec3 extents = vec3(11.,4.,10.);
    if (anchored && p.y<2.78 && p.y>-.05) {
        if (p.x < -15.8 && p.z>14.29 && p.z<22.43) {
            k=5.;
            centre=vec3(-19.81,1.13,18.67);
            extents=vec3(4.47,1.37,4.12);
        } else if(p.x < -10.31 && p.z>=22.36) {
            k=6.;
            centre=vec3(-12.92,1.06,25.16);
            extents=vec3(2.71,1.31,2.98);
        } else if (p.x < -4.05 && p.z>15.25) {
            k = 1.;
            centre = vec3(-10.,1.19,18.62);
            extents = vec3(6.05,1.24,3.32);
        } else if (abs(p.x)<4.21 && p.z>9.1) {
            k = p.z>20.72 ? 3. : 0.;
            centre = vec3(0., k==3. ? 1.08:1.16, k==3. ? 23.41:17.);
            extents = vec3(4.,1.26,k==3. ? 2.83:3.77);
        }
    }
    if (anchored && p.y>3.33 && p.y<5.6 && abs(p.x+1.)<6. && abs(p.z-17.33)<7.07) {
        k=4.;
        centre=vec3(-1.32,4.42,18.26);
        extents=vec3(5.95,1.12,7.05);
    }
    vec3 q = clamp(p-centre, -extents+.02, extents-.02);
    vec3 t = (extents-sign(r)*q) / max(abs(r),vec3(.0001));
    r = normalize(q + r*min(t.x,min(t.y,t.z)));
    vec2 st = vec2(atan(r.z,r.x)/(PI*2.)+.5, asin(clamp(r.y,-1.,1.))/PI+.5);
    st.y=(clamp(st.y,.04,.96)+k)/7.;
    vec3 reflection=textureLod(radiance,st,width).rgb;
    return reflection*reflection*7.58;
}
