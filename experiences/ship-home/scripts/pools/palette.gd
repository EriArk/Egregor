# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One set of local pigments for both the stone cutter and surface film.
## Foundation, bed, lip, nacre, growing tip, polyp, bowl, refracted sky.
# Array order matches the seven film profiles.
const FORMATIONS := ["orchard","autumn","prism","fen","reed","steppe","ember"]
const PIGMENT := {
	"orchard":["504840","b58863","eab980","fff5cd","7dc49a","ff8079","145363","33d9be"],
	"autumn":["4c2c37","a34d38","e8974b","ffe0a0","eb7639","ffcf6e","123048","50c6bc"],
	"prism":["222945","4965a1","8ac0eb","ebeeff","86fff3","ed98ff","212b68","49cafa"],
	"fen":["1b2238","393858","486676","b2fdd8","32e0b3","ffa8c7","111835","217996"],
	"reed":["273937","726951","bbaf69","fff6aa","94d244","ffe081","103f46","69cfa2"],
	"steppe":["663432","ba5635","feab51","fff1c2","67cacc","ffb933","1b3e50","67d8d3"],
	"ember":["201b33","383045","704053","ffe6ab","ff7537","ffb454","1c162d","8868bd"]
}

static func rgb(id: String, slot: int) -> Vector3:
	var c := Color(PIGMENT[id][slot])
	return Vector3(c.r,c.g,c.b)
