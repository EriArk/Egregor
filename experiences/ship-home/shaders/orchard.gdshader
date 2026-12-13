// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
varying vec3 leaf;
varying vec2 pos;
void vertex(){
    float h = smoothstep(.45,1.21,VERTEX.y);
    vec3 root = MODEL_MATRIX[3].xyz;
    vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    float sun = smoothstep(-.24,1.,dot(n,vec3(-.47,.77,-.42)));
    float wind=sin(TIME*1.15+root.x*.42+root.z*.28);
    VERTEX.x+=.012*h*wind;
    leaf = mix(vec3(.009,.043,.063),vec3(.34,.58,.114),.36*h+.64*sun);
    leaf *= .83+.14*sin(root.x*.4+root.z*.62);
    pos = UV * vec2(1.,.5);
}
void fragment(){
    float sprig=texture(eddies,pos*1.45).r;
    ALBEDO=leaf*(.61+.73*sprig)+vec3(.072,.065,.016)*smoothstep(.61,.76,sprig);
}
