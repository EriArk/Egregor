# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Echo Orchard's walking map in metres. The last number on a prop is
## the bearing of its front (+Z), in degrees. Pavilions use real terrace
## heights. The same map clears grass and paints the paths on the land.
const PAVILIONS:=[
 Vector4(-50.5,.16,62.,132.),Vector4(-1.,.19,68.2,-92.),
 Vector4(-28.,.69,23.5,-29.),Vector4(13.,5.89,42.,-79.)]
const BENCHES:=[
 Vector3(-37.8,58.02,32.),Vector3(-20.64,53.45,156.),
 Vector3(-4.65,64.40,-128.),Vector3(-19.85,38.38,-16.),
 Vector3(-33.43,33.3,-103.),Vector3(-48.4,12.35,98.),
 Vector3(5.3,48.2,-139.),Vector3(-48.52,36.46,-3.)]
const BEDS:=[
 Vector3(-35.04,57.92,7.),Vector3(-40.02,59.,40.),
 Vector3(-21.84,57.72,94.),Vector3(-18.22,52.41,156.),
 Vector3(-4.93,60.975,-37.),Vector3(-3.72,65.61,-100.),
 Vector3(-22.18,39.61,8.),Vector3(-17.01,46.43,4.),
 Vector3(-17.50,48.49,-78.),Vector3(-7.48,57.03,-80.),
 Vector3(-32.,31.66,-136.),Vector3(-47.,62.52,14.),
 Vector3(-46.31,53.27,-40.),Vector3(8.18,45.82,17.),
 Vector3(-25.22,25.06,31.),Vector3(11.14,39.39,-32.)]
const LIGHTS:=[
 Vector3(-32.41,58.48,77.),Vector3(-28.29,58.10,-87.),Vector3(-40.,57.38,146.),
 Vector3(-45.12,59.19,82.),Vector3(-39.45,51.46,38.),Vector3(-53.29,46.81,37.),
 Vector3(-49.6,34.45,116.),Vector3(-38.34,40.15,107.),
 Vector3(-39.,33.3,15.),Vector3(-45.81,16.,108.),Vector3(-42.86,6.86,-95.),
 Vector3(-42.4,-.73,-30.),Vector3(-31.25,25.84,32.),Vector3(-26.42,30.71,-46.),
 Vector3(-24.64,37.04,-90.),Vector3(-19.98,42.34,129.),Vector3(-16.22,40.1,141.),
 Vector3(-12.2,46.21,-40.),Vector3(-9.96,54.04,-115.),
 Vector3(-19.42,56.51,57.),Vector3(-25.55,58.98,136.),
 Vector3(-6.86,61.05,-56.),Vector3(-7.2,68.94,-152.),
 Vector3(-2.59,52.44,-113.),Vector3(7.15,42.48,34.),Vector3(15.,51.,-98.)]
# The main track to the survey clearing and the landing rings take their
# grade from the rover route. All of these are secondary hiking trails.
const WALKS:=[
 [Vector2(-37.,52.),Vector2(-40.,55.6),Vector2(-44.8,56.72),Vector2(-48.,59.9),Vector2(-50.5,62.)],
 [Vector2(-31.,56.),Vector2(-34.87,56.33),Vector2(-38.,56.13),Vector2(-41.53,55.94)],
 [Vector2(-44.8,56.72),Vector2(-50.,53.),Vector2(-51.72,47.),Vector2(-51.,41.27),
   Vector2(-49.,38.81),Vector2(-44.57,37.),Vector2(-38.,37.31),Vector2(-34.,36.2)],
 [Vector2(-51.,41.27),Vector2(-51.42,37.61),Vector2(-52.,31.6),Vector2(-49.,27.),Vector2(-46.,26.)],
 [Vector2(-35.,27.),Vector2(-31.8,27.67),Vector2(-29.75,26.5),Vector2(-28.,23.5)],
 [Vector2(-31.8,27.67),Vector2(-34.,31.),Vector2(-35.36,33.36),Vector2(-34.,36.2)],
 [Vector2(-26.,40.),Vector2(-26.46,37.25),Vector2(-25.27,34.74),Vector2(-24.61,31.24),
   Vector2(-25.47,28.72),Vector2(-29.75,26.5)],
 [Vector2(-25.,56.),Vector2(-23.8,55.18),Vector2(-22.,52.23),Vector2(-20.,49.26),Vector2(-20.7,45.33),Vector2(-22.,41.)],
 [Vector2(-27.,58.53),Vector2(-23.8,55.18),Vector2(-21.37,55.75),Vector2(-18.68,55.12),Vector2(-16.04,53.52),Vector2(-11.53,52.45)],
 [Vector2(-23.8,55.18),Vector2(-23.67,58.4),Vector2(-24.79,59.89),Vector2(-25.21,61.78),Vector2(-24.,62.88)],
 [Vector2(-9.,60.1),Vector2(-6.57,59.43),Vector2(-3.21,56.7),Vector2(-1.93,54.),Vector2(.12,50.3),
   Vector2(2.,46.6),Vector2(5.46,44.86),Vector2(9.6,42.63),Vector2(13.,42.)],
 [Vector2(-6.36,67.6),Vector2(-4.,68.17),Vector2(-1.,68.2)]]
