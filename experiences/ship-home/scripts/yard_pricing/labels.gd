# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Compact text for the shared counter and the flight instrument.
const L = preload("../game_language.gd")


static func t(source: String) -> String:
	return L.t(source, "yard-pricing")


static func number(value: int) -> String:
	var digits := str(value)
	var separator: String = {"ru": " ", "es": " ", "pt_BR": "."}.get(L.current(), ",")
	for at in range(digits.length() - 3, 0, -3):
		digits = digits.insert(at, separator)
	return digits


static func money(value: int) -> String:
	return t("%s cr") % number(value)


static func breakdown(q: Dictionary) -> String:
	return t("Hull %d%% · %s   /   Modules %s") % [q.condition, money(q.frame), money(q.modules)] + "\n" \
			+ t("%d fuel · %s   /   %d missiles · %s") % [q.fuel, money(q.fuel_cost), q.missiles, money(q.missile_cost)]


static func balance(funds: Dictionary) -> String:
	if funds.price == 0:
		return t("Cash %s") % money(funds.cash)
	var sources := t("Cash %s") % number(funds.cash)
	if funds.account_due > 0:
		sources += " + " + t("Account %s") % number(funds.account_due)
	var after := t("Left %s") % money(funds.left) if funds.can_pay else t("Short %s") % money(funds.missing)
	return sources + " · " + after
