# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Use both axes and the real capture timer, never start the decoder directly.
static func centre(tuner,row:Dictionary):
 tuner.search.position=Vector2(row.mhz,row.elevation)
 tuner.activate()
 for i in 45:tuner._process(.09)
