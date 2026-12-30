# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## English lookup strings for data/i18n/armory.json, under the same SPDX license.
## Keep binding glyphs and prices out of the translation and out of saved data.
const L = preload("../game_language.gd")
const TEXT := {
	"sword": ["Shortsword","Close defence","Cut · Cross guard","Catch the blow on the guard. Slip in a few cuts while they draw back."],
	"sabre": ["Sabre","Passing cuts","Slice · Long step","Take a long step as you cut. See how much wider the curved blade sweeps?"],
	"rapier": ["Rapier","Precision counter","Thrust · Lunge","Keep the point in line. Time the parry right and your riposte hits harder."],
	"katana": ["Katana","Draw cut","Draw · Sheathing cut","Draw and cut in a blink. Give yourself longer to get back into stance."],
	"greatsword": ["Greatsword","Wide sweep","Hew · Turning cut","Start the swing early. Give that blade room and it can catch a whole row."],
	"hammer": ["Hammer","Break balance","Pound · Fracture","Fracture can split a brittle shell. Miss and it’s their turn."],
	"axe": ["Field axe","Directed force","Chop · Cleave","Keep the swing tight. Cleave cuts through brush and can break a guard."],
	"twins": ["Twin blades","Alternating strikes","Weave · Cross step","Right, left, right. The blades alternate. Cross step puts you in their path."],
	"daggers": ["Daggers","Quick retreat","Jab · Slip back","Close in for the jab. Slip back lets you strike on the way out."],
	"gauntlets": ["Combat gloves","Air combos","Hook · Uppercut","Light opponent? An uppercut lifts them. Keep the combo going in the air."],
	"spear": ["Spear","Hold distance","Pierce · Brace","Brace for the rush. If they get past the point, step back or you’ll stab air."],
	"halberd": ["Halberd","Intercept a rush","Sweep · Intercept","That head’s heavy. Swing early to catch them halfway through a charge."],
	"glaive": ["Glaive","Circle control","Reap · Full turn","Mind the space behind you. That edge sweeps nearly a full circle."],
	"staff": ["Quarterstaff","Make room","Turn · Push","Hold a doorway with the staff across it. A push will shift loose cargo, too."],
	"scythe": ["Scythe","Gather at the edge","Harvest · Gather","Mow a path through brush. The curve can hook a light opponent and pull them in."],
	"whip": ["Whip","Reach a handle","Snap · Latch","See a marked handle across the gap? Catch it with the tip of the whip."],
	"chain": ["Chain blade","Pull or anchor","Cast · Anchor","Hook a handle and it comes to you. Hook a fixed anchor and you go to it."],
	"chakram": ["Chakram","Returning throw","Rim cut · Throw","The ring comes back the same way. Keep it clear and you can hit them twice."],
	"shield": ["Shield","Frontal cover","Bash · Reflect","Face the shot. Time the turn of your shield right and you can deflect some rounds."],
	"bracers": ["Reinforced bracers","Close parry","Elbow · Deflect","Let the blow glance off your bracer. Get your elbow in while they’re still open."],
	"hands": ["Free hands","Unarmed combat","Punch · Heavy strike","Light punches cost no energy. One, two, three. Feel the weight on that third one?"],
	"pistol": ["Pistol","Quick draw","Single · Double tap","Quick to draw. One round per shot, so count two for a double tap."],
	"revolver": ["Revolver","Heavy single shot","Fire · Deliberate shot","Six in the cylinder. Let the sights settle before you spend the next one."],
	"smg": ["Submachine gun","Mobile fire","Hold to fire · Triple","Firing on the move? Three at a time keeps the group tight."],
	"carbine": ["Carbine","Paired shots","Pair · Precise single","One quick strike brings the carbine back. Chain another to stay in melee."],
	"rifle": ["Assault rifle","Mid-range fire","Continuous · Burst","Three to a burst. Let the muzzle settle as you pick up the next target."],
	"shotgun": ["Shotgun","Stop a charge","Spread · Solid shot","Seven pellets in the spread. Cover can catch some of them. They hit softer at range."],
	"lmg": ["Light machine gun","Sustained cover","Spin up · Suppress","Let it spin up. Keep firing and you’ll feel the heat through the housing."],
	"marksman": ["Marksman rifle","Follow-up shots","Follow up · Focus","Get your feet set on that ledge. Let the sights settle for the second shot."],
	"sniper": ["Sniper rifle","Distant weak points","Settle · High zoom","At high zoom you lose sight of the flanks. Even a step throws off your aim."],
	"bow": ["Bow","Signal line","Draw · Thread arrow","Hold the draw longer for a flatter arc. A thread arrow needs an anchor."],
	"crossbow": ["Crossbow","Remote marker","Bolt · Beacon","One bolt, then reload. Need a beacon across the gap? Aim for a far anchor."],
	"pulse": ["Pulse","Cell sidearm","Pulse · Surge","The cell holds 12 charges. Use three for a surge to set off a Prism mark."],
	"prism": ["Prism","Prepare a combo","Mark · Trace","Spend 5 energy for a 4-second mark. The hit that triggers it packs twice the punch."],
	"needle": ["Needler","Track a sample","Pin · Tag","Wait for a weak spot, then fire the needle. Tag a sample to track it."],
	"ion": ["Ion driver","Circuit work","Disrupt · Bridge","Stall a machine, or bridge a compatible circuit for a few seconds."],
	"gravity": ["Gravity projector","Move loose objects","Repel · Lift","Light crate? Check it’s loose and there’s room to move it. Now lift."],
	"beam": ["Beam emitter","Sustained contact","Track · Weld","Keep the beam on the exposed node. For repairs, weld along the seam."],
	"plasma": ["Plasma caster","Visible slow orb","Orb · Flare","That bright orb takes its time. Lead a moving target. Flare runs hotter."],
	"rail": ["Rail driver","Charged shot","Charge · Overdrive","Hold for a harder hit. Overdrive takes two charges and heats the rails faster."],
	"experimental": ["Echo spindle","Returning field","Echo · Seed","Local quartz guides the echo home. Plant the seed on damp stone or soil."],
	"scanner": ["Field scanner","Identify samples","Aim · Scan","Hold the scanner on the sample. Switch targets halfway and you start over."],
	"rod": ["Fishing rod","Pier fishing","Cast · Reel in","At the fishing pier, watch the float on your line. When it dips, set the hook."],
	"wand": ["Tide wand","Elemental channel","Channel · Tune","The optional course after graduation teaches how to shape a spell."],
	"balance": ["Balance weight","Faster recovery","Fit · Remove","The weapon comes back into line faster. Kicks less, too."],
	"guard": ["Guard plate","Safer block","Fit · Remove","Gives you a little longer to parry. Softens the blow when you block."],
	"sight": ["Field sight","Clearer aim","Fit · Remove","Brings the target closer in the sight and groups your shots tighter."],
	"sink": ["Cooling fin","Heat control","Fit · Remove","Sheds heat faster between shots."],
	"lens": ["Quartz lens","Longer reach","Fit · Remove","One lens fits your scanner, wand, Pulse and Prism. Swap it over as needed."],
	"line": ["Woven line","Long cast","Fit · Remove","Three more metres of line on the spool. If it pulls too tight, ease off the reel."],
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
