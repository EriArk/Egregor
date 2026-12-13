// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
uniform vec3 mineral:source_color;
uniform vec3 spores:source_color;
varying vec3 rock;
void vertex(){
 rock=VERTEX;
}
void fragment(){
 vec2 s=rock.xz+rock.y*vec2(.56,-.71);
 float n=texture(eddies,s*.054).r;
 float grain=texture(eddies,s*.42+.08*n).r;
 float stratum=sin(rock.y*2.8+rock.z*.18+8.*n);
 vec3 base=COLOR.rgb;
 if(UV.x>.5){
  vec2 p=rock.xz;
  float wave=texture(eddies,p*.095+TIME*vec2(.004,.021)).r;
  float wave2=texture(eddies,p*vec2(.072,.51)+vec2(.01*TIME,.24*wave)).r;
  float fresnel=pow(1.-abs(VIEW.y),3.);
  float shine=smoothstep(.625,.87,wave2+.1*wave);
  ALBEDO=mix(vec3(.012,.042,.092),mineral,.06+.29*wave+.2*fresnel)+spores*(shine*.57+.03);
 }else{
  float pulse=.86+.14*sin(rock.x*.43+rock.z*.31+rock.y*.65+TIME*1.34);
  float wash=.56+.42*n+.16*grain+.08*stratum;
  float vein=smoothstep(.984,1.,stratum)*smoothstep(.52,.81,grain);
  float fade=1.-smoothstep(23.,90.,length(VERTEX));
  vec3 tone=base*wash+mineral*vein*.085;
  ALBEDO=mix(vec3(.025,.032,.079),tone,.42+.58*fade)+base*UV.y*pulse;
 }
}
