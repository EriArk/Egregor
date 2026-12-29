# The Atlas wind streets

These are small public neighbourhoods ashore. An established island
keeps its League craft. A new colony works the second good in its local
trade. There is no new service, admission, inventory or save record here.

Pass `District.reserved` to both Landscape passes in raw island coordinates.
At a settled landing or completed trading post, add one `FrontierDistrict`
at the field origin. Call `build(AtlasCoast.new(true),entry,FLOOR,art,climate)`
once, apply the field layers, then call `illuminate(day,now)` on the local
sky tick. The surface is the collision grade, without the visual offset.
The local `waypoints` start a metre west of the existing console and end
at `approach`. The counterpart at hand height is `desk`. Release the
district with the field. There are no background island instances.

The three timber profiles and twelve workshop trades use the Village and
Pier 03 authoring tools. From an isolated project with those tools and
Godot 4.7.2, use a new scratch path outside version control.

```sh
bash tools/districts/rebuild.sh "$scratch/bake"
diff -qr assets/districts "$scratch/bake/out"
"$GODOT" --headless --path . --script res://tests/frontier_district.gd
"$GODOT" --headless --path . --script res://tests/frontier_district_houses.gd
"$GODOT" --headless --fixed-fps 60 --path . --script res://tests/frontier_district_walk.gd
```

The first test surveys every island. The houses test checks all twelve
trades, including two full civilian cycles. A display run adds bounds
checks for the MultiMesh transforms that the headless driver discards.

The walk uses the actual field, quay and walker with a local post fixture.
Set `DISTRICT_SITES=96B,96E,1938B` for a shorter walk or `DISTRICT_SITES=mixed`
for all 130 established ports and 130 potential colonies sampled across
the Atlas. Numbers are zero-based region indices. The walk and views
fixtures expect the host's FieldLanding level-2 integration.

For visual checks run `res://tests/frontier_district_views.gd` with an
existing `FRONTIER_SHOTS` output directory outside the project and the
Compatibility renderer at 960×540. The optional `DISTRICT_VIEWS` filter
accepts a comma-separated selection of `apron,high,lane,reader,counter,alley,night,mill,pilot`.
The pilot view uses the unmodified anonymous walker camera. The remaining
views use an observer camera. The reading bench has a visitor at older ports.
