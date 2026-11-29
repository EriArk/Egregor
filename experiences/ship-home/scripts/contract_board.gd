# SPDX-License-Identifier: GPL-3.0-or-later
# ContractBoard transitions adapted from The Space Project, MIT, © 2026 Kalcode.
# See licenses/Regional-simulation.md and licenses/The-Space-Project-MIT.txt.
extends RefCounted

# Operate on the director's authoritative record. No second copy or UI-owned claim.
static func accept(job:Dictionary,owner:int) -> bool:
 if job.phase!="open" or job.owner!=-1:return false
 job.phase="claimed";job.owner=owner
 return true

static func release(job:Dictionary,owner:int) -> bool:
 if job.phase!="claimed" or job.owner!=owner:return false
 job.phase="open";job.owner=-1
 return true

static func pick_up(job:Dictionary,owner:int,site:int,stock:Array,units:int) -> bool:
 if job.phase!="claimed" or job.owner!=owner or job.source!=site or stock[job.good]<units:return false
 stock[job.good]-=units;job.phase="aboard"
 return true

static func deliver(job:Dictionary,owner:int,site:int,stock:Array,units:int) -> bool:
 if job.phase!="aboard" or job.owner!=owner or job.dest!=site:return false
 stock[job.good]+=units;job.phase="delivered"
 return true

static func freight_id(job:Dictionary) -> String:
 # At most one lot per destination per production tick, including legacy worlds.
 return "lot-%d-%d-%d"%[job.source,job.dest,job.born]
