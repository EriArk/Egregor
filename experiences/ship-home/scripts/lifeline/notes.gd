# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Routes = preload("routes.gd")
const Language = preload("../game_language.gd")
const Catch = preload("../shore_catch.gd")
const Career = preload("../registry/career.gd")
const TITLES := {
	"fan": "Sea fan colony", "shoal": "Nursery shoal", "spawn": "Spawning beds",
	"channel": "Reopen the estuary", "air": "Air for the divers", "ray": "Stranded ray",
	"net": "Drifting net", "launch": "Missing launch"
}
const RELEASES := {
	"shoal": "Let the young fish go in the shallows.",
	"bed": "Release the first group on the spawning bed.",
	"reeds": "Let the second group go among the reeds.",
	"channel": "Check that fish can pass upstream.",
	"ray": "Help the ray out of the shallows.",
	"net": "Free the catch from the torn net.",
	"tag": "Read the tag on the ray. It’s from the missing launch."
}
const TASKS := {
	"crown": "Count the new tips. Mark the fan with the most.",
	"holdfast": "Brace the fan with the fewest roots.",
	"counter": "Where did the most fry survive? Log that channel.",
	"sill": "Open the gate at the middle depth.",
	"estuary": "Divert water into the channel with moderate flow.",
	"intake": "Connect the intake with the strongest airflow.",
	"oxygen": "Give air to the diver with the lowest reserve.",
	"pulse": "Guide the ray into the moderate current.",
	"snare": "Cut the slackest strand first.",
	"relay": "Relay the strongest distress signal.",
	"lights": "Light the deepest channel to guide the crew home."
}


static func t(text: String) -> String:
	return Language.t(text, "lifeline")


static func task(step: String) -> String:
	if Routes.BUOYS.has(step):
		return t(TASKS[step])
	var band: Array = Routes.BANDS[step]
	var fish := Language.t(Catch.SPECIES[band[1]][0], "goods")
	return t("%s · Cast %d–%d m. Release your catch alive.") % [fish, band[2], band[3]]


static func describe(book, marks: Dictionary, id: String) -> String:
	var entry: Array = Routes.CASES[id]
	var track := Career.career_name(entry[0])
	var step := Routes.current(marks, id)
	if step == "":
		return track + " · " + t("Completed") + "\n" + Career.event_name(entry[1])
	var here: String = Catch.WATERS[Routes.site(step)]
	if not Routes.admitted(book, id):
		var level: int = Career.rules().responsibility[entry[1]]
		var hint := t("Keep your catch, send it to the galley or scan local plants and wildlife.") if entry[0] == "biology" else t("Locate a distress signal or bring aid to a ship.")
		return "%s · %d / %d\n%s · %s" % [track, book.score(entry[0]), Career.Catalog.STEPS[level - 1], here, hint]
	var purpose := t(RELEASES[step]) + "\n" if RELEASES.has(step) else ""
	return "%s · %s · %d/%d\n%s%s" % [track, here, entry[2].find(step) + 1, entry[2].size(), purpose, task(step)]


static func report(result: Dictionary) -> String:
	if result.next != "":
		return t("Saved · Continue at %s") % Catch.WATERS[Routes.site(result.next)] + "\n" + task(result.next)
	var entry: Array = Routes.CASES[result.job]
	var field := t("Habitat") if entry[0] == "biology" else t("Comfort")
	var line := "%s · %s %d → %d" % [t("Completed"), field, result.before, result.after]
	if not result.changes.is_empty():
		var change: Dictionary = result.changes.front()
		line += "\n" + Career.event_name(change.key)
		if change.points > 0:
			line += " · +%d" % change.points
	return line
