// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
uniform vec3 light_filter=vec3(1.);
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
uniform vec4 canopy : source_color=vec4(.63,.8,.4,1.);
varying vec3 leaf;
varying vec2 pos;
void vertex(){
    float h = smoothstep(.45,1.21,VERTEX.y);
    vec3 root = MODEL_MATRIX[3].xyz;

    float wind=sin(TIME*1.15+root.x*.42+root.z*.28);
    VERTEX.x+=.012*h*wind;
    leaf = mix(vec3(.009,.043,.063),canopy.rgb,.53+.47*h);
    leaf *= .83+.14*sin(root.x*.4+root.z*.62);
    pos = UV * vec2(1.,.5);
}
void fragment(){
    float sprig=texture(eddies,pos*1.45).r;
    ALBEDO=light_filter*leaf*(.61+.73*sprig);
    EMISSION=ALBEDO*vec3(.21,.29,.38)+light_filter*vec3(.035,.039,.012)*smoothstep(.64,.76,sprig);
}
void light(){
    if (LIGHT_IS_DIRECTIONAL) {
        float sun=smoothstep(-.31,.92,dot(NORMAL,LIGHT));
        DIFFUSE_LIGHT+=ALBEDO*ATTENUATION*(.12+.82*sun);
    }
}
