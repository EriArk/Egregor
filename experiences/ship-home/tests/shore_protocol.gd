# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Shore=preload("res://scripts/shared_shore.gd")
const Work=Shore.Work
var failed:=false

func check(value:bool,reason:String):
 if not value:push_error(reason);failed=true

func _initialize():
 var shore=Shore.new()
 var work=shore.work
 var a={"p":[3,0,1,0,0],"i":[1,[1,0,1]],"g":"abc","b":3,"w":[1,2,0]}
 var b=a.duplicate(true)
 var rows={"one":a,"two":b}
 var wire=JSON.parse_string(JSON.stringify(a))
 check(Shore.valid_input(wire),"Allow numeric JSON roundtrip")
 wire.i=[1,[1,0,1,9999]]
 check(not Shore.valid_input(wire),"No damage parameters")
 check(not Work.valid([1,4,1]) and not Work.valid([1,2,-2]),"No unknown resources")
 check(not Shore.Rift.valid_foes([[1,1,48]],1,1),"No partial creature")
 check(work.assign(1,rows,0).is_empty(),"Ore requires an outcrop")
 var claim=work.assign(3,rows,1)
 check(claim.size()==1 and claim[0][0]=="one","Exactly one reservation")
 a.w=JSON.parse_string("[1,2,1]")
 work.expire(100,rows)
 check(work.assign(3,rows,100)[0][3]==1,"Keep the same owner when numbers cross JSON")
 rows.erase("one");work.expire(200,rows)
 check(work.assign(3,rows,200)[0][0]=="two","Disconnect hands the seam to the other player")
 b.w[2]=-1
 check(work.assign(3,rows,201)==[["",1,2,-1]],"Cut stays visible as exhausted")
 work.expire(201+Work.REGROW_MS,rows)
 check(work.assign(3,rows,202+Work.REGROW_MS).is_empty(),"Old completion cannot reserve a second time")
 b.w=[2,2,0]
 work.assign(3,rows,50000);work.expire(50000+Work.LEASE_MS,rows)
 check(work.assign(3,rows,52000).is_empty(),"Silent owner times out")
 shore.members={"one":a,"two":b}
 shore.drivers={"3":"one"}
 var chosen={}
 check(shore.elect("3",["two","one"],chosen)=="one","Arrival order cannot steal a running simulation")
 a.p[0]=8
 check(shore.elect("3",["one","two"],chosen)=="two","A paused driver yields")
 if not failed:print("SHORE PROTOCOL: PASS")
 quit(int(failed))
