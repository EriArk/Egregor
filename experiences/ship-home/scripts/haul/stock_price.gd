# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One shelf price for regional shops and supply contracts. Orders can
## recover the signed material rate without constructing a live director.
const GOODS_BASE_PRICE := [3, 6, 4, 3]
const LOT := 4
const MAX_STOCK := 32


static func unit(good: int, free: int) -> int:
	var coverage := clampi(free, 0, 2 * LOT)
	var base: int = GOODS_BASE_PRICE[good]
	return base + ceili(float(base * (2 * LOT - coverage)) / (2 * LOT))
