# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The calls are a repeating three-note phrase. There is deliberately no
## rhythm exam. All three silhouettes and names stay on screen for a deaf
## player. A different pool on this island knows the same phrase.
const BEAT:=.78
const MARKS:=["Wave","Moon","Spiral"]
const N:=3
var notes:=PackedInt32Array()
var count:=0
var cursor:=-1
var next:=-1
var delay:=0.
var glow:=0.
var wrong:=false

func open(seed_value:int)->void:
 var a:=posmod(seed_value,3)
 var b:=posmod(a+1+posmod(seed_value/3,2),3)
 var c:=posmod(b+1+posmod(seed_value/6,2),3)
 notes=PackedInt32Array([a,b,c])
 count=0
 wrong=false
 quiet()

func quiet()->void:
 next=-1;cursor=-1;delay=0.;glow=0.

func replay()->void:
 if notes.size()!=N:return
 quiet()
 next=0
 delay=.19
 wrong=false

func step(dt:float)->int:
 if not is_finite(dt) or dt<=0.:return -1
 glow=maxf(0.,glow-dt*1.48)
 if next<0:return -1
 delay-=minf(.22,dt)
 if delay>0.:return -1
 cursor=next
 next=next+1 if next+1<N else -1
 delay=BEAT
 glow=1.
 return notes[cursor]

func solved()->bool:return count==N and notes.size()==N

func reply(mark:int)->bool:
 if mark<0 or mark>=MARKS.size() or count>=N or notes.size()!=N:return false
 quiet()
 cursor=count
 glow=1.
 wrong=notes[count]!=mark
 if not wrong:count+=1
 return not wrong

