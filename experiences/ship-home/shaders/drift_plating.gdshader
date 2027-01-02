// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 paint : source_color;
// Siskin also uses this shader. Only the drift batches opt into aged armour.
uniform bool derelict = false;
uniform bool drum = false;
varying vec3 point;
varying vec3 normal_local;
varying vec2 extent;
varying vec3 across;
varying vec3 along;

void vertex() {
 vec3 span = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
 point = VERTEX*span;
 normal_local = abs(NORMAL);
 // Project in metres on each box face. Axes turn with the hull in EVA.
 vec3 x = MODELVIEW_MATRIX[0].xyz/span.x;
 vec3 y = MODELVIEW_MATRIX[1].xyz/span.y;
 vec3 z = MODELVIEW_MATRIX[2].xyz/span.z;
 across = normal_local.x>.7 ? z : x;
 along = normal_local.y>.7 ? z : y;
 extent = .5*(drum ? span.xy : (normal_local.y>.7 ? span.xz : (normal_local.z>.7 ? span.xy : span.zy)));
}

void fragment() {
 vec2 uv = normal_local.y>.7 ? point.xz : (normal_local.z>.7 ? point.xy : point.zy);
 if (derelict) {
  if (drum) uv = vec2(point.x + .52*point.z, point.y - .28*point.z);
  float cloud = texture(grain,uv*.043 + extent*.13).r;
  float brush = texture(grain,uv*vec2(.089,.30)).r;
  float pixel = max(.001,max(fwidth(uv.x),fwidth(uv.y)));
  float wear = 0.;
  float groove = 0.;
  if (!drum) {
   vec2 inset = max(extent-abs(uv),vec2(0.));
   float width = min(.19, .32*min(extent.x,extent.y));
   float coverage = width/(width+pixel);
   vec2 roundover = (1.-smoothstep(vec2(0.),vec2(width+pixel),inset))*coverage;
   vec2 slope = roundover*sign(uv);
   NORMAL = normalize(NORMAL + .81*(across*slope.x + along*slope.y));
   wear = max(roundover.x,roundover.y);
   float seam = abs(min(inset.x,inset.y)-.29);
   groove = (1.-smoothstep(.018,.042+pixel,seam)) * smoothstep(.5,.9,min(extent.x,extent.y))
           * (1.-smoothstep(.045,.25,pixel));
  }
  // Oxide gathers in recesses. A worn edge exposes pale metal, never a lamp.
  float rust = smoothstep(.57,.81,.71*cloud+.29*brush) * (.31+.4*groove);
  vec3 oxide = vec3(.60,.31,.18);
  vec3 bare = vec3(.88,.84,.73);
  vec3 coat = paint*(.77+.32*cloud+.14*brush);
  coat = mix(coat, OUTPUT_IS_SRGB ? oxide : oxide*oxide, rust);
  coat = mix(coat, OUTPUT_IS_SRGB ? bare : bare*bare, wear*(.28+.39*brush));
  ALBEDO = coat*(1.-.31*groove);
  EMISSION = vec3(0.);
 } else {
  float grain_a=texture(grain,uv*.144).r;
  float grain_b=texture(grain,uv*.67+grain_a*.21).r;
  vec2 cell=abs(fract(uv*vec2(.38,.72)+.5)-.5);
  float score=max(cell.x,cell.y);
  float scale=1.-smoothstep(.04,.25,length(fwidth(uv)));
  float panel=1.-.68*scale*smoothstep(.47,.497,score);
  float edge=scale*smoothstep(.43,.478,score)*smoothstep(.3,.74,grain_b);
  float age=smoothstep(.56,.82,grain_a*.73+grain_b*.27);
  vec3 surface=mix(paint,vec3(.20,.065,.022),age*.76);
  float glint=pow(1.-abs(dot(normalize(NORMAL),VIEW)),3.);
  ALBEDO=(surface*(.28+.66*grain_a+.27*grain_b)+.046*edge)*panel;
  EMISSION=ALBEDO*vec3(.15,.18,.24)+vec3(.04,.085,.13)*glint+.003;
 }
}

void light() {
 if (derelict) {
  // Broad reflected skylight follows the same field light as the ship.
  float facing = dot(NORMAL,LIGHT);
  float bounce = OUTPUT_IS_SRGB ? .215 : .093;
  float response = LIGHT_IS_DIRECTIONAL ? bounce+.395*smoothstep(-.29,.97,facing) : max(0.,facing)/PI;
  DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*response;
 } else {
  // Use the field bearing even during free look or EVA.
  float incidence=max(0.,dot(NORMAL,LIGHT));
  float glint=max(0.,dot(reflect(-LIGHT,NORMAL),VIEW));
  float spec=glint*glint;
  spec*=spec;spec*=spec;spec*=spec;
  DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*incidence*(ALBEDO*(LIGHT_IS_DIRECTIONAL?.63:.32)+.096*spec);
 }
}
