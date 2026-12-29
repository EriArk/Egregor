// SPDX-License-Identifier: GPL-3.0-or-later
// One world-space crest under the bank, the silhouettes and their prints.
// The outdoor clock supplies phase. A change of wind can shift a crest
// by a few centimetres without multiplying that shift by elapsed time.
float littoral_phase(vec2 point, vec4 current) {
	return dot(point,vec2(.81,-.49))+1.57*current.w+dot(current.xy,vec2(.11,.16));
}
