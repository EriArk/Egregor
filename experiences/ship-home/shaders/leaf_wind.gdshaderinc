// SPDX-License-Identifier: GPL-3.0-or-later
// Instances have their own rotation and scale. Bend in the same island
// direction, retaining the authored root and twig weights of each mesh.
uniform vec3 airflow=vec3(.56,0.,.15);
vec2 local_wind(mat4 model){
 return vec2(dot(airflow,normalize(model[0].xyz)),dot(airflow,normalize(model[2].xyz)));
}
