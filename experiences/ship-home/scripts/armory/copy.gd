# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## English lookup strings for data/i18n/armory.json, under the same SPDX license.
## Keep binding glyphs and prices out of the translation and out of saved data.
const L = preload("../game_language.gd")
const TEXT := {
	"sword": ["Shortsword","Close defence","Cut · Cross guard","Catch a blow on the guard and answer with a short series."],
	"sabre": ["Sabre","Passing cuts","Slice · Long step","The curved edge sweeps a wide arc as you pass."],
	"rapier": ["Rapier","Precision counter","Thrust · Lunge","Keep the point on line. A timely parry opens a stronger reply."],
	"katana": ["Katana","Draw cut","Draw · Sheathing cut","The cut is brief. Leave room to return to your stance."],
	"greatsword": ["Greatsword","Wide sweep","Hew · Turning cut","A long windup carries the steel past several targets."],
	"hammer": ["Hammer","Break balance","Pound · Fracture","Can crack a brittle shell. A miss leaves you open."],
	"axe": ["Field axe","Directed force","Chop · Cleave","A narrow swing clears tangled brush or breaks a guard."],
	"twins": ["Twin blades","Alternating strikes","Weave · Cross step","Change hands on the second cut and step across the target."],
	"daggers": ["Daggers","Quick retreat","Jab · Slip back","Close the gap first. The short blades let you leave quickly."],
	"gauntlets": ["Combat gloves","Air combos","Hook · Uppercut","Lift a light target and follow it into the air."],
	"spear": ["Spear","Hold distance","Pierce · Brace","Meet a rush with the point. Step back if the target gets inside."],
	"halberd": ["Halberd","Intercept a rush","Sweep · Intercept","Time the heavy head to cross a moving target's path."],
	"glaive": ["Glaive","Circle control","Reap · Full turn","The outer edge covers most of a circle. Keep space to turn."],
	"staff": ["Quarterstaff","Make room","Turn · Push","Use the broad guard to hold a gap or nudge loose cargo."],
	"scythe": ["Scythe","Gather at the edge","Harvest · Gather","Cut through brush or draw light targets into the curve."],
	"whip": ["Whip","Reach a handle","Snap · Latch","The tip can catch a marked handle across a gap."],
	"chain": ["Chain blade","Pull or anchor","Cast · Anchor","A handle moves towards you. A fixed anchor takes your weight."],
	"chakram": ["Chakram","Returning throw","Rim cut · Throw","The ring traces the same path back. Watch for new obstacles."],
	"shield": ["Shield","Frontal cover","Bash · Reflect","Face the blow. A well-timed turn can deflect a suitable shot."],
	"bracers": ["Reinforced bracers","Close parry","Elbow · Deflect","Turn aside a close attack and answer before the opening closes."],
	"hands": ["Free hands","Unarmed combat","Punch · Heavy strike","The third punch hits harder. A light strike needs no energy."],
	"pistol": ["Pistol","Quick draw","Single · Double tap","Light enough for a quick change of hand. Each shot uses one round."],
	"revolver": ["Revolver","Heavy single shot","Fire · Deliberate shot","Six distinct beats. Let the sights settle between them."],
	"smg": ["Submachine gun","Mobile fire","Hold to fire · Triple","Short bursts keep the spread tight while moving."],
	"carbine": ["Carbine","Paired shots","Pair · Precise single","Strike once to draw your blade and return. Continue to keep the blade out."],
	"rifle": ["Assault rifle","Mid-range fire","Continuous · Burst","Change targets between bursts to let the sights recover."],
	"shotgun": ["Shotgun","Stop a charge","Spread · Solid shot","The fan loses force with distance. Each pellet meets cover separately."],
	"lmg": ["Light machine gun","Sustained cover","Spin up · Suppress","Give it time to spin up. Long volleys heat the housing."],
	"marksman": ["Marksman rifle","Follow-up shots","Follow up · Focus","Pause on a ledge for a clearer second shot."],
	"sniper": ["Sniper rifle","Distant weak points","Settle · High zoom","High zoom narrows your view. Movement disturbs the sight."],
	"bow": ["Bow","Signal line","Draw · Thread arrow","A longer draw flattens the arc. A thread arrow needs an anchor."],
	"crossbow": ["Crossbow","Remote marker","Bolt · Beacon","Send a beacon to a distant anchor. Reload after each shot."],
	"pulse": ["Pulse","Cell sidearm","Pulse · Surge","The cell holds 12 charges. A surge uses three and triggers a Prism mark."],
	"prism": ["Prism","Prepare a combo","Mark · Trace","Spend five energy to mark for four seconds. One matching hit doubles its force."],
	"needle": ["Needler","Track a sample","Pin · Tag","The needle needs an exposed point. A tag helps track a sample."],
	"ion": ["Ion driver","Circuit work","Disrupt · Bridge","Interrupt a machine or briefly bridge a receptive circuit."],
	"gravity": ["Gravity projector","Move loose objects","Repel · Lift","Works on light, unfastened objects with room to move."],
	"beam": ["Beam emitter","Sustained contact","Track · Weld","Keep the beam on an exposed node or heat a repair seam."],
	"plasma": ["Plasma caster","Visible slow orb","Orb · Flare","The bright orb takes time to arrive. A flare builds heat faster."],
	"rail": ["Rail driver","Charged shot","Charge · Overdrive","Hold to build power. Overdrive uses two charges and leaves more heat."],
	"experimental": ["Echo spindle","Returning field","Echo · Seed","Local quartz guides the returning echo. The seed settles on damp stone or soil."],
	"scanner": ["Field scanner","Identify samples","Aim · Scan","Keep the sample in view until its reading settles."],
	"rod": ["Fishing rod","Pier fishing","Cast · Reel in","Take the rod to a fishing pier and watch the line."],
	"wand": ["Tide wand","Elemental channel","Channel · Tune","The optional course after graduation teaches how to shape a spell."],
	"balance": ["Balance weight","Faster recovery","Fit · Remove","Shortens recovery and softens recoil."],
	"guard": ["Guard plate","Safer block","Fit · Remove","Widens the parry window and reduces the force of a blocked blow."],
	"sight": ["Field sight","Clearer aim","Fit · Remove","Raises magnification and narrows the spread."],
	"sink": ["Cooling fin","Heat control","Fit · Remove","Sheds heat faster between shots."],
	"lens": ["Quartz lens","Longer reach","Fit · Remove","Move the same lens between a scanner, a wand and compatible emitters."],
	"line": ["Woven line","Long cast","Fit · Remove","Adds three metres of working line to a fishing rod."],
	"forge": ["Rusk's Forge","First Temper"],
	"yard": ["Keel Works","Dockwatch"],
	"loom": ["Spindle Weavers","Tidecord"],
	"light": ["Nearshore Optics","Beacon Glass"],
	"self": ["Captain","Unarmed"]
}


static func card(sku: String, maker: String) -> Dictionary:
	var row: Array = TEXT[sku]
	var shop: Array = TEXT[maker]
	return {
		"sku":sku, "name":L.t(row[0], "armory"), "purpose":L.t(row[1], "armory"),
		"controls":L.t(row[2], "armory"), "description":L.t(row[3], "armory"),
		"maker":L.t(shop[0], "armory"), "brand":L.t(shop[1], "armory")
	}
