# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A setting, an object in hand and an outcome. There is no clock, reward
## inventory or second journal behind these scenes.
const Visit = preload("recess.gd")
const Site = Visit.Site
const Archive = preload("field_archive.gd")
const Guide = preload("../academy_day/guide.gd")
const MARKS := ["reception","portal","yard"]
const ICONS := {"cafe":"tea", "dorm":"user", "archive":"chart"}
const TITLES := {"cafe":"The long table", "dorm":"A bunk by the window", "archive":"The first shoreline"}
const TABS := {
	"tray":["Lunch","A quiet seat"],
	"bread":["Dip it","Keep it crisp"],
	"letter":["Little boat","Glider","Rest"],
	"trace":["Roof","Arch","Slipway"],
}
const SOUNDS := {
	Visit.Traffic.QUIET: "The fish slips over a beam and disappears. The spoon lies still. All you hear is the breeze.",
	Visit.Traffic.FERRY_IN: "Ping, ping. The spoon taps the rim of the cup as the Alder ferry settles over the pier.",
	Visit.Traffic.FERRY_OUT: "The Alder ferry lifts off from the pier. The spoon rings twice against the cup, high and clear.",
	Visit.Traffic.FREIGHT_IN: "The spoon hums one low note. A freighter is coming in over the harbour.",
	Visit.Traffic.FREIGHT_OUT: "A freighter heads out of the harbour. The spoon holds its low note a moment longer, then falls quiet.",
}
const LEAVE := "Get up"
const TABLE_END := [LEAVE,"Sit a little longer"]
const BUNK_END := [LEAVE,"Lie down"]
const CLOSE := "Roll up the sketch"
const RETRY := "Try again"
const FAILED := "Couldn’t save this moment. Try again or come back later."

var visit := Visit.new()
var place := ""
var scene := ""
var index := 0
var garnish := false
var traffic := Visit.Traffic.QUIET
var failed := false
var _name := ""
var _retry := ""
var _rest_choices := []
var _field := {}


func open(day, id: String) -> bool:
	if id not in [Visit.TABLE,Visit.BED,Visit.CHART] or not visit.bind(day,id):
		return false
	place = Visit.SPOTS[id].place
	match id:
		Visit.TABLE:
			garnish = visit.lunch()
			scene = "tray"
		Visit.BED:
			_name = visit.name_on_card()
			scene = "letter"
		Visit.CHART:
			scene = "scroll"
			_field = Archive.record(day.pilot.world)
	return true


func choices() -> Array:
	if scene == "scroll" and not _field.is_empty():
		return ["First sketch",_field.choice]
	return _rest_choices if not _rest_choices.is_empty() else TABS.get(scene,[])


func select(i: int) -> void:
	if not choices().is_empty():
		index = posmod(i,choices().size())


# Both layers use the same local east/south axes as the map and wall roll.
# Sliding a landmark onto the pin translates the *entire* modern sheet.
static func offset(mark: int) -> Vector2:
	var d := Site.LANDING - Site.at(MARKS[mark])
	return Vector2(d.x,d.z)


func _record() -> void:
	var ok := visit.compared() if _retry == "survey" else visit.rested()
	failed = not ok
	if ok:
		# Only an acknowledged rest offers a continuation, including after a retry.
		match scene:
			"dipped","crust","still": _rest_choices = TABLE_END
			"rested": _rest_choices = BUNK_END
		_retry = ""


# True means release the desk. A failed save leaves the actual result on
# the page. Retry never takes another helping or replays the conversation.
func act() -> bool:
	if not visit.current():
		return true
	if failed:
		_record()
		return false
	match scene:
		"tray":
			if index == 0:
				scene = "bread"
			else:
				# Keep the same observation on screen through a save retry.
				traffic = visit.listen()
				scene = "still"
				_retry = "pause"
		"bread":
			scene = "dipped" if index == 0 else "crust"
			_retry = "pause"
		"letter":
			if index == 2:
				scene = "rested"
				_retry = "pause"
			else:
				scene = "keel" if index == 0 else "wing"
		"keel": scene = "boat"
		"wing": scene = "glider"
		"scroll":
			if field_page():
				return false
			scene = "trace"
		"trace":
			if offset(index).is_zero_approx():
				scene = "joined"
				_retry = "survey"
			else:
				scene = "roof" if MARKS[index] == "reception" else "yard"
		"roof","yard":
			index = 0 if scene == "roof" else 2
			scene = "trace"
			return false
		_: return true
	index = 0
	if not _retry.is_empty():
		_record()
	return false


func _line() -> Array:
	match scene:
		"tray":
			if index == 1:
				return ["A spoon in the sun", "Light from the window pools in the spoon. Tilt it a little and a bright fish swims along the ceiling.", "Catch the light"]
			return ["Soup and a warm roll", "Green onion curls on top of the broth. The roll leaves flour on your fingers." if garnish else "Light broth with no green onions today. Press the crust of the warm roll and you can hear it crackle.", "Break the roll"]
		"bread":
			if index == 1:
				return ["The crisp heel", "You put the crust on the saucer, well clear of the broth. That last bite’s going to crunch.", "Eat the soup and bread"]
			return ["A boat of bread", "There’s a little hollow inside the roll. A spoonful of broth fits nicely.", "Dip and eat"]
		"dipped": return ["A blue sail", "The last bite melts on your tongue. A little blue boat comes into view at the bottom of the bowl.", LEAVE]
		"crust": return ["The last crumb", "Crunch! For a second it’s louder than the yard. There’s a little blue boat at the bottom of the bowl.", LEAVE]
		"still": return ["A quiet minute", SOUNDS[traffic], LEAVE]
		"letter":
			if index == 2:
				return ["The cool side of the pillow", "Set the paper aside. There’s room to stretch out under the quilt.", "Lie down and rest"]
			if index == 1:
				return ["A paper glider", "The paper is light. There’s a breeze between the two galleries. Fold the corners in to give it a nose.", "Fold the nose"]
			return ["A scrap of sky", "A folded note on the quilt. “A ship of your own, in two folds.” The back is the colour of the sea.", "Fold the keel"]
		"keel": return ["A crease down the middle", "Lift the two blue corners. One makes the bow and the other catches the wind.", "Raise the sail"]
		"wing": return ["A sharp nose", "Fold the long edges back and give the tips a little lift.", "Spread the wings"]
		"boat": return ["A harbour of your own", "The little boat rides the folds of the quilt. The lamp above your pillow makes a fine lighthouse.", LEAVE]
		"glider": return ["A soft landing", "One loop past the wardrobe, a dip of the wing and a perfect landing on the pillow.", LEAVE]
		"rested": return ["A moment to yourself", "You let your shoulders sink into the pillow. The curtain brushes the quilt and drifts away.", LEAVE]
		"scroll": return ["Under the roll", "Someone stuck a pin through the end of the path. On the tracing paper above it you can make out the courtyard as it is today.", "Unroll the tracing"]
		"trace":
			return [["The first roof","The old arch","The timber slipway"][index],
				"Slide the tracing until a landmark covers the red pinhole. Do both ends of the path match up?", "Hold it to the light"]
		"roof": return ["A roof for the next arrival", "The roof lines up with the start of the path. The pin went in at the other end, farther east. Look closely. Someone drew a pair of boots there.", "Shift the tracing"]
		"yard": return ["A boat on rollers", "The slipway is much farther south than the path. The boat hasn’t even got a mast yet and two tiny figures are already pushing it along.", "Shift the tracing"]
		_: return ["The same landing place", "Both ends fit. The old paving is still under that soft mat. And the arch? It was standing here before anyone put up the first roof.", CLOSE]


func field_page() -> bool:
	return scene == "scroll" and index == 1 and not _field.is_empty()


func page() -> Dictionary:
	var line := _line()
	var note := ""
	match place:
		"cafe": note = Visit.t("One big pot for everyone. Lunch is free.")
		"dorm": note = Visit.t("Bunk tag · %s") % _name
		"archive": note = Visit.t("Another hand has added a line in the margin. ‘Leave a dry blanket here.’")
	var titles := []
	for title: String in choices():
		titles.append(Visit.t(title))
	if field_page():
		return {"scene":scene, "index":index, "tabs":titles, "place":place, "icon":"scan",
				"location":Guide.text(Guide.LANDMARKS[place]), "title":_field.title,
				"heading":Visit.t("Olin’s notes"), "body":_field.line, "after_rest":false,
				"verb":Visit.t("Locate the lab"), "caption":_field.note, "failed":false,
				"garnish":false, "traffic":traffic, "survey":_field}
	var after_rest := not _rest_choices.is_empty()
	return {"scene":scene, "index":index, "tabs":titles, "place":place, "icon":ICONS[place],
			"location":Guide.text(Guide.LANDMARKS[place]), "title":Visit.t(TITLES[place]),
			"heading":Visit.t(line[0]), "body":Visit.t(line[1]), "after_rest":after_rest,
			"verb":titles[index] if after_rest else Visit.t(RETRY if failed else line[2]),
			"caption":Visit.t(FAILED) if failed else note, "failed":failed, "garnish":garnish,
			"traffic":traffic}
