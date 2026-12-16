// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 shell;
void vertex(){
 shell=NORMAL;
}
void fragment(){
 float edge=1.-max(0.,dot(NORMAL,VIEW));
 float braid=sin(18.*shell.y+6.*sin(2.*shell.z+TIME*.06)+5.*shell.x);
 float streak=pow(.5+.5*braid,5.);
 vec3 nacre=mix(vec3(1.,.57,.23),vec3(1.,.89,.79),.52+.48*braid);
 ALBEDO=.67*nacre+vec3(.62,.7,1.)*(edge*edge+.37*streak)+vec3(.43,.36,.26)*(1.-edge);
}
