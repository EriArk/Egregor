# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read-only text for the existing Training book and its one world hint.
## IDs, proofs and map keys always stay in the untranslated namespace.
const GameLanguage = preload("../game_language.gd")
const CHAPTERS = {
	"arrival": "A soft landing",
	"tour": "Find your bearings",
	"suit": "A second skin",
	"field": "Two pieces of glass",
	"arms": "Near and far",
	"ship": "From keel to helm",
	"pilot": "Trial flight",
	"handover": "A pilot in your own right",
	"magic": "Your first wand",
	"optional": "At your leisure",
}
const LANDMARKS = {
	"portal": "Portal · patched mat",
	"reception": "Reception · lit doorway",
	"clinic": "Clinic · ring of lights",
	"dorm": "Dorm · twin galleries",
	"cafe": "Canteen · terrace",
	"archive": "Archive · timber slipway",
	"academy": "Academy · turquoise sail",
	"court": "Practice yard · inverted pads",
	"lab": "Lab · lamp over the bench",
	"range": "Range · covered targets",
	"ring": "Sparring mat · three lines",
	"smith": "Workshop · weapon racks",
	"yard": "Shipyard · crane beam",
	"quay": "Quay · freight scales",
	"council": "Council · chart table",
	"magic": "Water court · open basin",
	"deck": "Wayfarer · gangway",
	"flight": "Trial route · cockpit",
}
const ERRORS = {
	"actor": "Return to your own pilot to resume.",
	"serial": "Check the plate on your assigned Wayfarer.",
	"format": "The result is incomplete. Try the action again.",
	"unknown": "Choose an exercise in Training.",
}
# Short objective in the world, then the explanation available in Training.
const NOTES = {
	"fall": ["Land on the soft mat.",
		"Look between the old boards at the edge of the mat. Can you make out a little stone bird?"],
	"rise": ["Get up beside Ves.",
		"No hurry. You can see the shipyard crane and the Academy sail without even getting up."],
	"register": ["Tell Orri your name.",
		"What should Orri put down for my room and the ship order? If my name won’t come back to me, I can choose one."],
	"stabilize": ["Complete the stability check.",
		"Asha’s ring checks for aftereffects of the crossing. She’ll send the result to Orri."],
	"badge": ["Collect your uniform, pass and key.",
		"Orri’s set my things aside in the tray at her counter. The key has my room number on it."],
	"settle": ["Walk up to your room with the key.",
		"Find the number on your key. The door reads it as you approach. The room is yours between flights."],
	"harbor": ["Find the passenger line by the scales.",
		"Follow the ferry line to Alder 06. Remember the way back. You can get home on that ferry without a ship of your own."],
	"contracts": ["Check one job and its requirements.",
		"Where would you fly, and what does the client need? Find out, then leave the job on the board."],
	"atlas": ["Locate Lantern Reach in the Atlas.",
		"Follow the shipping lane out of Nearshore. Select the neighbouring region to see its ports."],
	"clearance": ["Ask Brin to release %s for a trial.",
		"Brin will check your order against the ship at the berth. Until the trial is over, she still belongs to the yard."],
	"hull": ["Find your Wayfarer · %s",
		"Check the number on the hull under the crane. You can reach Brin from the lift."],
	"pin": ["Mark the Academy entrance.",
		"Choose the doorway under the turquoise sail on your map and set your own marker."],
	"clear": ["Clear the route to the Academy.",
		"Remove the active route. You can pick the same entrance again."],
	"repin": ["Set the Academy route again.",
		"Select the sail again. Check that the guide now points to the door."],
	"reach": ["Enter under the turquoise sail.",
		"Follow the path between the towers. Mark the door on your map if you need a guide."],
	"equip": ["Put on the training suit.",
		"Tavi has a suit for you by the gold ring. Fasten it snugly across the shoulders."],
	"power": ["Check the suit’s power supply.",
		"Read the charge on the suit. You can still jump with an empty pack."],
	"tool": ["Take a field tool in hand.",
		"Select a tool and draw it. The scanner will come in handy by the lamp."],
	"jump": ["Jump from firm ground.",
		"Plant both feet before jumping. After a fall, resume from the nearest pad."],
	"dash": ["Dash in midair.",
		"Jump, then tap sprint while you’re in the air. Leave yourself room to land."],
	"grapple": ["Hook the orange hub.",
		"Look up from the gold ring. Wait for the line to pull you up before you let go."],
	"boots": ["Lock your boots on the blue strip.",
		"Stand upright on the blue strip. Feel the soles grip before you take the bend."],
	"invert": ["Step onto the reverse face.",
		"Keep the boots locked and follow the curve until you’re upside down."],
	"glide": ["Make a short jetpack flight.",
		"Face the high ring. Push off with the pack and fly towards it in short bursts."],
	"touchdown": ["Land on the far pad.",
		"Ease off the thrust over the high ring. Land with both feet inside."],
	"return_pad": ["Get back to the starting pad.",
		"Walk, pull or fly back. Take a break if you like, or go straight to the lab."],
	"scan": ["Scan the loose piece of glass.",
		"Look at the scanner. Which piece has no line running to the lamp?"],
	"source": ["Trace the lamp’s power feed.",
		"Trace the power line on the scanner from the lamp to the glass. Leave that piece in place."],
	"mark": ["Mark the power source on the map.",
		"Pin the connected glass from its reading. The lamp itself is at the other end."],
	"collect": ["Pick up the loose sample.",
		"Want the loose piece? Make room in your bag. You can always send the reading instead."],
	"handoff": ["Give Fenlo the sample or its reading.",
		"Send the reading from the tray at the edge of the bench. You can keep the glass or leave it where it is."],
	"blade": ["Draw a steel practice blade.",
		"Try a steel blade on the mat in the ring. You can swap it for another at no charge."],
	"firearm": ["Draw a practice firearm.",
		"Try the loan carbine. The community covers every round you fire here."],
	"aim_hit": ["Aim and hit a range target.",
		"Take a carbine at the firing line. Keep aiming as you fire. One hit on any of the three plates counts."],
	"reload": ["Reload after firing.",
		"One shot leaves room for a fresh round. Reload and watch the count go up."],
	"close": ["Hit with the blade from a gun stance.",
		"Face the dummy with the carbine out. Tap the blade strike. Or hit the near plate and cut the side pad."],
	"strike": ["Land a blade strike on the dummy.",
		"Borrow a blade on the mat. Face the dummy at the gold line. Still cutting air? Step in a little."],
	"block": ["Block the dummy’s swing.",
		"Face the dummy and keep your guard up until you feel the impact."],
	"evade": ["Dodge a swing on the mat.",
		"Wait for the swing to start, then move out of its path."],
	"parry": ["Parry a blow with the blade.",
		"Parry just before the padded arm hits. Hold your guard too long and it counts as a block."],
	"switch_back": ["Switch back to the firearm.",
		"After a hit, let the same gun come back. If interrupted, face the dummy with it and tap the blade strike again."],
	"match_hull": ["Board Wayfarer %s.",
		"The lift checks the hull number against your order. You’ll find it on the plate by the gangway too."],
	"fox": ["Link up with your mechanical fox.",
		"See how the little fox responds. You can keep her name and turn her voice down if you like."],
	"cabin": ["Step into your cabin.",
		"Walk over to the bunk at the back of the cabin. When Brin hands you the ship, this room goes wherever you go."],
	"hold": ["Inspect the cargo space.",
		"Look to port on the lower deck for the cargo shelves. You can inspect them without fitting a compression module."],
	"locker": ["Inspect your locker.",
		"The locker is between the bunk and the aquarium. See how much space you’ve got."],
	"armory": ["Check the weapon rack.",
		"Look for the brass hooks on the starboard wall. They’re for your own weapons. Loan gear stays at the range."],
	"lower": ["Go down to the lower deck.",
		"Take the lift beside the bunk. Step out onto the lower deck and look back so you’ll know the way up."],
	"rescue": ["Check the emergency equipment.",
		"Find the emergency splitter beside the fuel gauge. If you run low, it can turn supplies into fuel."],
	"systems": ["Identify the installed equipment.",
		"Look at the six sockets beside the weapon rack. Which modules are fitted?"],
	"stow": ["Hang up one of your weapons.",
		"Use the side dials to select a weapon and hang it on the middle hook. If it’s up there already, take it down and put it back."],
	"helm": ["Take the pilot’s seat.",
		"The helm is the middle seat on the bridge. Settle in and take the controls."],
	"fuel": ["Check fuel for the return leg.",
		"Check the route against the fuel gauge. Will you have enough left to get back to the yard?"],
	"assist": ["Choose your level of assistance.",
		"Confirm manual, assisted or automatic docking. Any of the three counts."],
	"start": ["Start the engines.",
		"Check the drive on the bridge. Keep the thrust low until you’re clear of the pad."],
	"undock": ["Leave the dock.",
		"Release the moorings and clear the pad before turning towards the route."],
	"thrust": ["Gain speed with thrust.",
		"Once you’re clear of the roofs, apply thrust until you reach at least 3 m/s."],
	"brake": ["Slow the ship with the brakes.",
		"Brake at 1 m/s or more. Watch the speed drop. You don’t have to come to a stop."],
	"heading": ["Set a course for the trial route.",
		"Set a course for a station in Lantern Reach and line up the nose with the course marker."],
	"cruise": ["Engage cruise.",
		"Line up in open space and check that cruise takes over."],
	"transit": ["Complete the marked crossing.",
		"Make the jump through the gate. Once you’re across, you can head straight back without docking."],
	"approach": ["Approach pad 33 at the yard.",
		"Slow down and follow the marker to pad 33. You don’t need landing permission on the island."],
	"land": ["Touch down on your assigned pad.",
		"Centre the ship over the pad before descending. Overshot it? Just come around for another approach."],
	"dock": ["Secure the ship at the berth.",
		"Once the landing gear touches down, wait for the clamps to close. If they miss, try docking again here."],
	"guide": ["Ask Nevi to start a lesson.",
		"Feel like trying a little magic? Nevi gives lessons by the basin in the water court."],
	"channel": ["Guide a little mana into the basin.",
		"Hold your hand over the water and let a single drop of mana through. Watch for the first ripple."],
	"release": ["Stop the flow of mana.",
		"Stop while you still have mana to spare. Watch the ripples fade."],
	"wand": ["Receive your own wand from Nevi.",
		"Talk to Nevi by the basin. She’ll fit a wand to your hand. It’s yours to keep."],
	"rest": ["Take a break by the terrace.",
		"Sit here or rest in your room. Leave whenever you want."],
	"neighbour": ["Say hello to a classmate.",
		"Try the common table or the dorm gallery. You can always come back another day."],
	"sketch": ["Study the first shoreline sketch.",
		"Lay the present-day courtyard over the old landing place. See the portal? It was there even then."],
	"casting": ["Find the early Wayfarer casting.",
		"Look in the restored workshop. Compare the joint with the one on the slipway."],
	"effect": ["Use your wand on the basin.",
		"Aim your wand at the water and cast. Watch the pattern spread as the basin opens."],
	"weave": ["Combine a weapon mark and a spell.",
		"Mark the plate by the basin with Prism. Switch to the wand and cast Arc with Flow or Link before the mark fades."],
	"graduate": ["Collect Wayfarer %s from Brin.",
		"Brin has the papers by the shipyard crane. Your signature makes the Wayfarer yours."],
}


const OBJECTIVES = {
	"arrival": "Settle in at Threshold",
	"campus": "Find the Academy",
	"suit": "Jump and dash in the suit",
	"rope": "Pull yourself up on the cable",
	"gravity": "Walk upside down in gravity boots",
	"landing": "Land on the far platform",
	"glass": "Find which glass is safe to take",
	"report": "Give Fenlo your findings",
	"shot": "Land an aimed shot",
	"blade": "Strike the dummy with a blade",
	"guard": "Defend against one blow",
	"bridge": "Take the helm of your Wayfarer",
	"launch": "Leave the dock",
	"speed": "Speed up and slow down",
	"crossing": "Set a course and cross the gate",
	"berth": "Return and dock at the yard",
	"graduate": "Accept your Wayfarer",
}


const PURPOSE := {
	"arrival": "Orri puts your name on the order. Asha checks how you came through the portal.",
	"campus": "At the Academy you can try your first spacewalk with solid ground underneath you.",
	"suit": "Try a dash in midair to clear the gap. Keep an eye on your suit charge.",
	"rope": "Too high to jump? Hook the orange hub and let the cable take your weight.",
	"gravity": "Keep your boots locked around the bend. You could walk under a ship the same way.",
	"landing": "Save a little charge to slow your descent over the far pad.",
	"glass": "Which piece keeps Fenlo’s lamp lit? The scanner shows the link. You can take the other one.",
	"report": "Put the loose glass in Fenlo’s tray or send him the scan. That way the glass can stay on the bench.",
	"shot": "Borrow a carbine at the line. The rounds are free too. One aimed hit is enough.",
	"blade": "The lines on the mat help you judge the reach of your blade.",
	"guard": "The padded arm draws back before it swings. One block, dodge or parry is enough.",
	"bridge": "Once Brin clears the lift, ride up for your trial and take the middle seat on the bridge.",
	"launch": "Clear the berth before turning. Leave enough fuel to get back to pad 33.",
	"speed": "Bring her up to 3 m/s, then brake. No need to come to a stop.",
	"crossing": "You can skip cruise. Save fuel for the jump through the gate and the jump back.",
	"berth": "Manual, assisted or automatic, any landing counts. Missed pad 33? Just repeat the approach.",
	"graduate": "Sign with Brin to become a rank F pilot. Your next destination is up to you.",
}


static func route(source: String) -> String:
	return GameLanguage.t(source, "first-outcomes")


static func objective(goal: String) -> String:
	return route(OBJECTIVES[goal])


static func text(source: String) -> String:
	return GameLanguage.t(source, "academy-day")


# Only the walking ribbon uses this wording. Keep the full page for the
# notebook, directions and replay, even after a partial collection.
static func walk_hint(note: Dictionary, prepared: bool) -> String:
	match note.get("id"):
		"register", "stabilize":
			return note.hint
		"badge":
			return GameLanguage.t("Take your things from the tray" if prepared else "Return to Orri", "academy-walk")
		"settle":
			return GameLanguage.t("Open your room door", "academy-walk")
		"reach":
			return objective("campus")
	return ""


static func page(event: String, step: Dictionary, serial: String) -> Dictionary:
	var lines: Array = NOTES[event]
	var hint: String = text(lines[0])
	if event in ["clearance", "hull", "match_hull", "graduate"]:
		hint = hint % serial
	return {
		"id": event, "chapter": step.chapter, "place": step.place, "proof": step.proof,
		"title": text(CHAPTERS[step.chapter]),
		"landmark": text("Reception · tray by the door" if event == "badge" else LANDMARKS[step.place]),
		"hint": hint, "explanation": text(lines[1]),
	}


static func correction(reason: String, note: Dictionary) -> String:
	match reason:
		"": return ""
		"place": return note.landmark
		"requires": return note.hint
		"proof": return note.explanation
		_: return text(ERRORS.get(reason, ERRORS.unknown))
