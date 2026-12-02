// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float level : hint_range(0,1)=0.0;
uniform vec4 tint : source_color=vec4(.49,.89,.83,1.0);
#include "res://shaders/phosphor.gdshaderinc"
void fragment(){
 vec2 p=UV*2.0-1.0;
 float r=length(p);
 if(r>.994)discard;
 float turn=atan(p.x,-p.y)/TAU+.5;
 float scale=smoothstep(.081,.089,turn)*(1.0-smoothstep(.911,.919,turn));
 float ring=phosphor_line(r-.89,105.0,.06)*scale;
 float active=1.0-smoothstep(.085+.83*level,.09+.83*level,turn);
 float ticks=pow(.5+.5*cos((turn-.085)*TAU*24.0),13.0)*smoothstep(.65,.77,r)*(1.0-smoothstep(.82,.84,r));
 ALBEDO=vec3(.008,.015,.019)+tint.rgb*(ring*(.17+.86*active)+.13*ticks*scale);
}
