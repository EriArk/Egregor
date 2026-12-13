// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
varying vec3 leaf;
varying vec2 pos;
void vertex(){
    float h = smoothstep(.45,1.21,VERTEX.y);
    vec3 root = MODEL_MATRIX[3].xyz;
    float sun = .5+.5*dot(NORMAL,vec3(-.45,.76,.47));
    leaf = mix(vec3(.021,.071,.069), vec3(.23,.48,.154),.52*h+.48*sun);
    leaf *= .83+.14*sin(root.x*.4+root.z*.62);
    pos = UV * vec2(1.,.5);
}
void fragment(){
    ALBEDO=leaf*(.74+.42*texture(eddies,pos).r);
}
