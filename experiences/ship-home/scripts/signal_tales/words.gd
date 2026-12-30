# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Language=preload("../game_language.gd")

const CUES:={
 "Hatch override":"Override the hatch lock",
 "Escape pod":"Open the escape pod",
 "Oxygen valve":"Open the oxygen valve",
 "Nursery pod":"Open the nursery pod",
 "Beacon battery":"Hold to repair the battery",
 "Home beacon":"Hold to restore the beacon",
 "Coolant loop":"Hold to repair the coolant loop",
 "Seed vault":"Hold to restart the seed vault",
 "First echo":"Copy the first echo",
 "Second echo":"Copy the second echo",
 "Final echo":"Copy the final echo",
 "Third pulse":"Copy pulse three",
 "Second pulse":"Copy pulse two",
 "Last pulse":"Copy the last pulse",
 "Bass shard":"Collect the bass shard",
 "Alto shard":"Collect the alto shard",
 "Treble shard":"Collect the treble shard",
 "Violet scale":"Collect the violet scale",
 "Blue scale":"Collect the blue scale",
 "Green scale":"Collect the green scale"}

static func t(source:String)->String:
 return Language.t(source,"signal-tales")

static func title(source:String)->String:
 return Language.t(source,"dock")
