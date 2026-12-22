# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Offline generator for the four linear masks shared by the ship fittings.
## Run from ship-home with --headless -s res://tests/bake_finish.gd -- --bake
## No material generation, image conversion or file writes during gameplay.
const SIDE:=256
const FILE:="res://assets/cabin/finish-masks.png"

func _initialize() -> void:
 if not "--bake" in OS.get_cmdline_user_args():quit(1);return
 var rng:=RandomNumberGenerator.new()
 rng.seed=300871
 var mask:=Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
 var cells:=FastNoiseLite.new()
 cells.seed=71032;cells.noise_type=FastNoiseLite.TYPE_CELLULAR
 cells.cellular_return_type=FastNoiseLite.RETURN_DISTANCE2_SUB
 cells.frequency=.19;cells.fractal_octaves=1
 var pores:=cells.get_seamless_image(SIDE,SIDE,false,false,.25)
 for y in SIDE:
  var brushed:=rng.randf_range(.22,.78)
  var phase:=rng.randf()*TAU
  for x in SIDE:
   # Raised grain, horizontal machining lines, alternating twill, fine wear.
   var fleck:=rng.randf()-.5
   var hide:=pores.get_pixel(x,y).r*.75+.12+fleck*.23
   var lathe:=brushed+sin(x*TAU/SIDE*3+phase)*.14+fleck*.13
   var warp:=cos(x*TAU/4.);var weft:=cos(y*TAU/4.)
   var twill:=.49+.27*(warp if (x/4-y/4+64)%4<2 else weft)+fleck*.21+.065*sin((x-y)*TAU/16.)
   mask.set_pixel(x,y,Color(hide,lathe,twill,.03))
 for i in 62:
  var from:=Vector2(rng.randi_range(0,255),rng.randi_range(0,255))
  var line:=Vector2.RIGHT.rotated(rng.randf_range(-.92,.92))
  var length:=rng.randi_range(6,58)
  var strength:=rng.randf_range(.3,.94)
  for j in length:
   var p:=Vector2i((from+line*j).round().posmod(SIDE))
   var value:=mask.get_pixelv(p)
   value.a=maxf(value.a,sin(PI*j/length)*strength)
   mask.set_pixelv(p,value)
 quit(mask.save_png(FILE))
