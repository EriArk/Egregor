// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The solid surface of the nearest trees has no foliage alpha test.
#define FRUIT_SOLID
#include "biome_tissue.gdshaderinc"
