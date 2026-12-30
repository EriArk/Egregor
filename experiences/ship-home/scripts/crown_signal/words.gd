# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const L=preload("../game_language.gd")
const Reading=preload("reading.gd")
const KEY:="return-flight/crown"
const COPY:={
	"title":"The click at the window",
	"tip":"Compare the two tracks on Crown Isle",
	"name":"Nox · Crown Isle expedition",
	"gear":"Field recorder",
	"approach":"Listen to the field tape",
	"reason":"Ors chipped a tooth on his ticket punch that day. Why did the expedition want to hear it again at that very window?",
	"lead":"Nox keeps a recorder at the Watch tree. From the landing pad, follow the amber lamps to the guild and take the bridge to the five lamps.",
	"hand":"Watch tree · Field recorder",
	"ready":"I can check the speed of the tape now. Nox left the two takes beside the lens at the Watch tree.",
	"archive":"The first time, both needles moved together. On the pass, the window picked up the click %d ms before Ors squeezed the punch.",
	"next":"There was a clock in that waiting room. What would it show if we could watch it as a ferry went by?",
	"plain":"A scrap of paper is tucked under the reel. “If you’re after the man with the ticket punch, ask for Ors on the Linden ferry. Leave the tape for him, please. Nox.”",
	"delay":"“If you listen to this at the wrong speed you get a most convincing duck. I need the pulse from the five lamps. A scan of the bloom finder will do. Nox.”",
	"tess":"“Tess spotted your name on a freight receipt and lent me the wharf clock to check the speed. Just as well. You should hear this thing running slow. Nox.”",
	"lens":"“You can see a little pulse on a scan of the finder. It keeps our lamps in step. Match the tape to that and you’ll have the speed. Nox.”",
	"play":"Run the tape",
	"again":"Hear it again",
	"compare":"Compare the tracks",
	"recall":"Read the field notes",
	"direction":"Where’s the lens?",
	"finder":"The big lens between the two posts, just along the deck. Take a scan of it from the planks in front of the lamps.",
	"label":"“Left needle, window. Right needle, punch. First take alongside, second as we passed the gap in the timetable.”",
	"zero":"At the pier the two clicks fell together. On the second take the one at the window rang out across a big room.",
	"gap":"The window was %d ms ahead of the punch. You could hear the room answering while Ors still had his hand open.",
	"rue":"“Rue spent half the night swapping leads. At dawn, when I brought her breakfast, she had one question. ‘Nox, did either of us think to ask Ors what time it was on that clock?’”",
	"ask":"About Ors’s recording…",
	"petals":"Any sign of a bloom?",
	"hello":"Do you know how long it takes a bud to open? Exactly as long as it takes me to blink. That’s why I lug a recorder across three bridges every morning.",
	"why":"Ors put his finger on the nick in the brass. “Right here,” he said. So I stuck a pickup there. The other one went on the punch.",
	"walk":"I left both takes on the Watch tree, by the finder. Listen for the room on the second one. Where do you suppose you’d find a ceiling that high on a little ferry?",
	"after":"You heard it too, then. There’s enough time between the clicks to blink. Trust me, I’ve had a lot of practice.",
	"failed":"Couldn’t save the reading. The reel’s still here.",
	"off":"The tape won’t turn. You can try again."
}

static func t(key:String)->String:
	return L.t(COPY[key],"crown-signal")

static func entry(h,past:bool)->Dictionary:
	var book=h.flight.avionics.world.record
	var saved:Dictionary=book.watch_reel
	if book.waiting_room.is_empty() or saved.is_empty()==past:return {}
	var ready:=not past and Reading.calibration(h)!=""
	var step:=t("tip")
	var note:=t("archive")%saved.lead_ms if past else t("reason")
	var lead:=t("next" if past else ("ready" if ready else "lead"))
	return {"key":KEY,"title":t("title"),"art":"receiver","ink":"reel",
		"bazaar_stamp":true,"history":past,"goal":-1 if past else Reading.PORT,"pay":0,
		"tip":step,"steps":[[step,past]],"drop":"","locked":"","contact":t("name"),
		"note":note,"lead":lead,"footer":t("hand"),
		"pilot":h.profile,"session":h.store.pilot.get_instance_id(),
		"stamp":{"visit":book.waiting_room.at,"ready":ready,"reading":saved.duplicate(true)},
		"pin":h.store.tracked_job}
