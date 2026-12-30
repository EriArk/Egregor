# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The harbourmaster looks at the same skiff as the signal desk. A held
## approach can stop even between catching the hull and opening the hatch.
const P=preload("../skyharbour/pilotage.gd")
const L=preload("../game_language.gd")

static func t(text:String)->String:
 return L.t(text,"quay-shift")

static func invitation()->String:
 return t("Pick a village. We’ll bring the ferry in together, one light at a time. Three in all.")

static func approach(craft:P,regular:int)->String:
 if craft.held:return t("We’re holding here. When you’re ready, you can let them carry on from the signal desk.")
 match craft.phase:
  P.FLIGHT:return t("Look out the front window. I always catch myself leaning back to give them room.")
  P.CLAMP:return t("Watch the clamps take hold. That’s the bit I like. Then comes the hatch.")
  P.HATCH:return t("There goes the hatch. Once it’s open, you can welcome them at the signal desk.")
  P.BERTH:
   if regular>=0:return t("Hatch open. The old route stays ours till you welcome this ferry at the signal desk.")
   return t("Hatch open. I’ll do the waving. You can welcome the ferry at the signal desk.")
  P.WAIT:
   if craft.step==1:return t("One light down. They’ll come as far as the next mark on the second. Take your time at the desk.")
   if craft.step==2:return t("One last light at the desk. That’ll bring them close enough for the clamps.")
 return t("They’ll wait. See what’s blinking on the signal desk? Give them that light.")

static func regular_line()->String:
 return t("See that village on our line? Three minutes between regular trades there. Just time for tea.")

static func terminal(same_stop:bool,address:String)->String:
 if same_stop:return t("Your terminal and our ferry, same village. Two minutes between regular trades. The tea’s still hot!")
 return t("Our ferry takes one route, your terminal keeps %s supplied. I like seeing both on the chart.")%address
