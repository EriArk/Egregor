// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded;
uniform sampler2D leaves : filter_linear_mipmap, repeat_enable;
varying vec3 dye;
varying vec3 canopy_pos;
varying vec3 weights;
void vertex(){
    vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float breeze = sin(world.x*.65 + world.z*.38 + TIME*1.1);
    canopy_pos = world*.106 + vec3(.004*breeze,0.,0.);
    VERTEX.x += .011*breeze*smoothstep(.45,1.3,VERTEX.y);
    vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    weights = n*n;
    float sun = smoothstep(-.7,1.,dot(n,vec3(-.58,.71,.40)));
    float top = smoothstep(.51,1.24,VERTEX.y);
    vec3 wash = mix(vec3(.44,.60,.75),vec3(1.17,1.08,.88),.48*sun+.52*top);
    dye = COLOR.rgb * wash + vec3(.092,.065,.025)*sun*top;
}
void fragment(){
    // Dapple each lobe without stretching highlights along the tree silhouette.
    vec3 leaf = vec3(texture(leaves,canopy_pos.yz).r,
                     texture(leaves,canopy_pos.xz).r,texture(leaves,canopy_pos.xy).r);
    float clusters = dot(leaf,weights);
    float tip = smoothstep(.55,.76,clusters);
    float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    ALBEDO = dye*(.78+.32*clusters)+vec3(.11,.10,.055)*tip;
    ALBEDO += vec3(.12,.085,.025)*rim*smoothstep(.34,.68,clusters);
}
