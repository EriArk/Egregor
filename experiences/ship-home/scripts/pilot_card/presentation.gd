# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Idra sees the same short line as the consent preview. No pilot, ledger,
## job lookup or access check belongs in the conversation.
const Held = preload("hand_card.gd")
const Career = Held.Career
const Language = Held.Language


static func t(key: String) -> String:
	return Language.t(key, "card-presentation")


static func visible_fields(packet: Dictionary) -> String:
	if not Held.valid(packet):
		return ""
	var form := "Temporary pass" if packet.form == "temporary" else "Independent pilot"
	var fields := PackedStringArray([Language.t(form, "pilot-card")])
	if packet.has("rank"):
		fields.append(Language.t("Rank %s", "pilot-card") % Career.rank_letter(int(packet.rank)))
	if packet.has("title"):
		fields.append(Career.stage_title(packet.title, int(packet.stage)))
	return " · ".join(fields)


static func invitation(packet: Dictionary) -> String:
	# The greeting must not hint at a hidden profession, even for a regular.
	if packet.form == "temporary":
		return t("I see your pass. Shall we find the boat to Alder 06 together?")
	match packet.get("title", ""):
		"ground", "space", "rescue":
			return t("Meeting a team at the pier? Let's check boarding for Alder 06.")
		"trade", "logistics", "settlement", "management":
			return t("Travelling together? Let's see how many seats are left to Alder 06.")
		"research", "chart", "biology", "magic":
			return t("Heading out on fieldwork? Let's check the crossing time to Alder 06.")
		"engineering", "craft", "industry", "pilot":
			return t("Leaving your ship here? I can show you the passenger run to Alder 06.")
	return t("Thanks! Would you like the timetable for Alder 06?")
