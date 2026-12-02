// SPDX-License-Identifier: GPL-3.0-or-later
float phosphor_line(float distance_to_line,float sharpness,float halo){
 float d=abs(distance_to_line)*sharpness;
 return exp(-d)+halo*exp(-d*.28);
}
