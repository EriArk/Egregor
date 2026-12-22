# Shared avatar v1: local model and peer recipes

**4 ноября 2026 — упаковка ресурсов.** Новые клиенты передают
`avatarFormats: ["tav1"]` в `hello`; поля `glb`/`preview` содержат путь к `.tav`,
`format` — `tav1`, а `sha256` по-прежнему относится к распакованным байтам GLB.
Обновляйте client и presenter вместе. На Linux прежний SDK получает временную
модель через анонимную память, без постоянной копии GLB. Формат, зависимости Qt
и границы совместимости: [AVATAR_RESOURCES](../docs/AVATAR_RESOURCES.md).
Описание GLB ниже относится к данным модели после чтения ресурса и старому SDK.


New integration? Start with the [step-by-step guide and runnable Godot demo](AVATAR_QUICKSTART.md).
This page is the protocol/reference companion.

The current source pack is **revision 21**. It provides 14 eye styles, seven
hairstyles, 20 expressions, ten reactions and 58 garments. The resolver fits hair under golf
caps, visors, both racing helmets and all six Workshop hats. Removing a hat
restores the original hair mesh. See [collection integration](../docs/AVATAR_COLLECTION_DELIVERY_20261028.md),
[wardrobe integration](../docs/AVATAR_WARDROBE_20261028.md) and
[facial API](AVATAR_EXPRESSIONS.md). Historical revision descriptions below
remain evidence of earlier deliveries.

The [locked head reference](../assets/avatar/approved/face-2026-10-29/README.md)
supersedes the rejected revision 9 bridge sculpt. The shared resolver darkens
lips, brows and lashes continuously with skin tone, preserving geometry and
the selected hair/iris colours. Recipes and the appearance schema are unchanged.

TrainerOS owns appearance and the installed asset pack. A game distributes only
its SDK adapter, never a copy of the character. The interface is engine-neutral:
ordinary glTF 2.0 / GLB, metres, +Y up, +Z forward, floor at Y=0.

## Skin v1

The Qt host applies the shared skin to the compacted avatar before writing the
game and profile resources. Both use the same 54 joints and 46 corrective
shapes. This is a cache change only. Saved appearances, profile recipes, the
pack and client protocol remain compatible. An old cached descriptor keeps its
old model until the host resolves the recipe again.

A native target compiling `AvatarAssets.cpp` directly needs both Qt resources
`:/avatar-sdk/humanoid-v1.bin` and `:/avatar-sdk/shoulders-v1.bin`. The root CMake project and the standalone
companion preview register it. Consumers of resolved descriptors need no extra
assets. There is no solver in the render loop.

Each SKN1 entry contains SHA-256 of the original tightly packed POSITION,
JOINTS_0 and WEIGHTS_0 bytes, a little-endian row count, and the replacements.
One row is a uint32 vertex index, four uint8 joint indices and four UNORM16
weights summing to 65535. Unrecognised streams pass through. All hashes are
matched before updating shared buffer views. Both table digests participate in
the cache key.

The AXL1 table adjusts existing RaiseMid, RaiseHigh and Reach vectors on
each side. Entries match the exact sparse index bytes or the tag DENSE,
followed by the original vector bytes, using SHA-256. Each entry stores
its quantisation scale and row count as little-endian uint32, then a uint16
row and three signed int16 offsets per edit. The offline fit solves for
deformation in the raised pose, maps the displacement back to bind space
and transfers it to compatible garments. The number of runtime channels
does not increase. Workshop meshes without morphs still follow the skeleton.

### Hairline and fitting preview in revision 21

Run `tools/avatar/fit_hairline.py` with the r20 pack and a separate writable copy of that pack. It adjusts six uncovered fringes and updates the input hashes for the absolute headwear fits. Crop, face and skeleton are unchanged.

The standalone pilot editor opts into neutral fitting drafts for the duration of an edit. Drafts have no recipe and use reduced palette textures. Saving builds the normal animated model for the game and network.

### Hair and reactions in revision 20

Choose `buns`, `waves` or `braid` through the existing `appearance.hair` field.
Deploy the updated profile validator before enabling these options on clients.
The profile stores the cut and colour. Each view computes movement locally.

The selected hair mesh carries signed `HairSide` and `HairBack` targets. Qt and
Godot sample a point behind the head and integrate a damped spring in local
coordinates. Roots stay attached, while the tips of a braid can move farther
than a fringe. Teleports clear inertia. The resolver drops both targets under
a racing helmet. No extra bones or animation clips are required. Compatibility
mode limits CPU hair updates to 20 Hz during motion and applies rest immediately.

To rebuild, copy the revision 19 pack from `53790d16` to two separate
directories. Keep the first unchanged. Use Python with NumPy, SciPy and Pillow.

```sh
python3 tools/avatar/hair_collection.py "$source19" "$pack"
python3 tools/avatar/check_face_reference.py "$pack"
python3 tools/avatar/check_eye_layers.py "$pack"
python3 tools/avatar/check_pack_collection.py "$pack" collection.json
python3 tools/avatar/check_expressions.py "$pack"
godot --path sdk/godot -s res://tests/hair_motion.gd -- /absolute/path/to/braid.json
```

Pass a resolved descriptor for a visible hairstyle to the Godot test. Additional
descriptor paths can include closed helmets. [Linux captures and results](../docs/evidence/2026-12-13-hairstyles-20/README.md)

### Portrait revision 19

The new smile, painted iris sampling and baked shading between locks belong to
the shared pack. The head, eye placement, pupil travel and skeleton are unchanged.
Workshop hats share one reversible fit per hairstyle. The ponytail drops below
the brim as a group of complete locks. The [facial API](AVATAR_EXPRESSIONS.md)
describes blink timing and the switch between ordinary and symbolic eyes.
[Before and after on Linux](../docs/evidence/2026-12-13-portraits-19/README.md)

To reproduce, start with two directories containing the same revision 18 pack
from commit `29e82df1`. Keep the first as the unmodified source. NumPy, SciPy
and Pillow are required.

```sh
python3 tools/avatar/finish_portraits.py "$source18" "$pack"
python3 tools/avatar/check_face_reference.py "$pack"
python3 tools/avatar/check_eye_layers.py "$pack"
python3 tools/avatar/check_expressions.py "$pack"
python3 tools/avatar/check_pack_collection.py "$pack" "$report"
```

### Wardrobe revision 18

The pack contains 34 base pieces and 24 Workshop pieces. The profile and the ship use the same body and catalogue for every character. Existing looks retain their original IDs. The two racing suits and sundress now have independent upper and lower pieces. Selecting a bottom while a suit is active keeps the corresponding jacket or dress top. An optional `gloves` field on schema 3 and 4 looks overrides the racing companion. Omitting it retains the original automatic behaviour. Explicit `none` removes both gloves.

All four beach looks are offered under Outfits. The `reef-set` shortcut resolves to `reef-top` and `reef-shorts` in the saved recipe. The one-piece `reef-suit` and both Hawaiian styles `aloha-shorts` and `sunset-shorts` use the complete outfit slot (`top` with `covers: ["bottom"]`). This removes the default shirt mesh while retaining the previous bottom for when the set comes off. Neither Hawaiian mesh contains a top.

Captain, Botanist and Polar each use the existing four Workshop slots. A blueprint covers all four parts. Each printed item has its own inventory ID and colours. Publish the updated profile validators and Workshop catalogue alongside clients that know the new SKUs. Peer recipes still require a matching pack digest.

Nine loose garments append six masked blend shapes for drag and knee movement. Existing skeleton and facial channels are unchanged. Bind the behaviour once. Call `behavior.correctives.apply(delta)` after pose and IK each frame. Zero delta snaps the garment to the pose for a static preview. Rebinding, resetting, teleporting or a gap over 150 ms clears momentum. Compatibility rendering uses quantised proxy weights. The layer is a damped spring and two knee responses, without a collision solver. Run `tests/garment_motion.gd` with a resolved skirt or coat descriptor and optionally `--cpu`.

To rebuild from the unmodified revision 17 source, run from the repository root with NumPy, SciPy and Pillow installed. Run the skin and shoulder fits below before rebuilding the native resolver if the cut changes.

```sh
work=$(mktemp -d)
pack=assets/avatar/packs/trainer-avatar-1
git archive 5c1d98f1 "$pack" | tar -x -C "$work"
python3 tools/avatar/build_collection18.py "$work/$pack"
mkdir "$work/icons"
"$GODOT" --path experiences/ship-home -s "$PWD/tools/avatar/render_clothing.gd" -- "$PWD/$pack" "$work/icons"
python3 tools/avatar/build_collection18.py --icons "$work/icons"
python3 tools/avatar/check_face_reference.py "$pack"
python3 tools/avatar/check_eye_layers.py "$pack"
python3 tools/avatar/check_pack_collection.py "$pack" "$work/report.json"
```

[Beach outfits, new Workshop sets and movement](../docs/evidence/2026-12-13-wardrobe-18/README.md)

### Wardrobe revision 17

The same 35 identifiers, slots, companion gloves, saved looks and Workshop
dye channels remain in use. The manifest digest changes. Peers exchanging
recipes need matching packs. Existing local appearance choices can be resolved
again without migrating inventory. Folded edges and fitted panels reuse the
donor surface’s four joint weights and corrective channels. The Workshop bake
groups connected pattern pieces before assigning sleeve, torso and leg weights.
This keeps cuffs on forearms and belts on the pelvis without a runtime cloth solver.

To reproduce the cut, extract the previous unmodified source assets into a
temporary directory. The following commands regenerate tracked assets. Run
the joint and shoulder bakes below without `--check` after changing geometry,
then rebuild the native resolver. A graphics driver is required for icons.

```sh
source_dir=$(mktemp -d)
pack=assets/avatar/packs/trainer-avatar-1
ship=experiences/ship-home
git archive 31f4b594 "$pack" "$ship/assets/outfits" | tar -x -C "$source_dir"
python3 tools/avatar/tailor_wardrobe.py "$source_dir/$pack" "$source_dir/$ship/assets/outfits"
mkdir "$source_dir/icons"
"$GODOT" --path "$ship" -s "$PWD/tools/avatar/render_clothing.gd" -- "$PWD/$pack" "$source_dir/icons"
mv "$source_dir/icons/garments.png" "$ship/assets/fabricator/"
cp "$source_dir/icons/"*.png assets/avatar/wardrobe-icons/
python3 tools/avatar/package_ship_garments.py
python3 tools/avatar/check_face_reference.py "$pack"
python3 tools/avatar/check_eye_layers.py "$pack"
python3 tools/avatar/check_pack_collection.py "$pack" "$source_dir/check.json"
```

[Rendered looks and pose comparisons](../docs/evidence/2026-12-13-avatar-wardrobe/README.md).

### Reproduce the fit

Run from the repository root with an already configured desktop build. Set
`GODOT` to the Godot executable. The recorded toolchain was Godot 4.7.2 on
Linux x86-64, NumPy 2.5.5, SciPy 1.18.1 and Pillow 13.0.0. The numerical solver
can produce different rounding on other platforms. The normal client build
uses the committed result.

```sh
cmake --build build --target trainer_avatar_resolve
work=$(mktemp -d)
build/trainer_avatar_resolve "$PWD/assets/avatar/packs/trainer-avatar-1" \
    "$work/cache" "$work/default.json"
"$GODOT" --headless --path sdk/godot --import
"$GODOT" --headless --path sdk/godot -s res://tests/skin_poses.gd -- \
    "$work/default.json" "$work/poses.json" --check-sandals
OPENBLAS_NUM_THREADS=2 python3 tools/avatar/fit_joint_weights.py \
    --poses "$work/poses.json" --check
OPENBLAS_NUM_THREADS=2 python3 tools/avatar/fit_shoulders.py --poses "$work/poses.json" --check
"$GODOT" --headless --path sdk/godot -s res://tests/skin_poses.gd -- \
    "$work/default.json" "$work/live.json" --live
```

The first snapshot holds shoulder behavior at its original calibration for
both offline fits. Use the live snapshot for movement comparisons. Regenerate
the joint table first when changing the base weights, then fit shoulders.
[Shoulder comparisons](../docs/evidence/2026-12-12-avatar-shoulders/README.md).

Omit `--check` to write a new table after validation. Rebuild the host and
resolve fresh descriptors before visual review. For authoring against a new
pack without a matching table yet, omit `--check-sandals` on the first capture.
Review extended arms, running, deep crouches and the tightest garments.
[Recorded comparisons](../docs/evidence/2026-12-12-avatar-skin/README.md).

## Minimal path

After the ordinary Platform API handshake, check `capabilities["avatar.local"] == 1`.
Call `avatar.subscribe` (or one-shot `avatar.get`). Result:

```json
{"avatar":{"schema":1,"profile":"local-profile-id","pack":"trainer-avatar-1",
"revision":"content-key","appearance":{"schema":3,"pack":"trainer-avatar-1","hair":"swept","eyes":"round","hairColor":"#62402c","eyeColor":"#98602d","skinColor":"#f0c4a5","shirtColor":"#ec9e8d","shortsColor":"#577c87","socksColor":"#f4f0df","shoesColor":"#f4f0df","headwearColor":"#234f43","top":"tank","bottom":"base-shorts","socks":"none","shoes":"sandals","headwear":"none"},
"glb":"/absolute/console-cache/content-key.glb","preview":"/absolute/console-cache/content-key-preview.glb",
"sha256":"file-sha256","rig":"trainer-humanoid-54-v1","units":"metres","forward":"+Z","eyeHeight":0.8,"actions":{"wave":"Wave","sit":"Sit","squat":"Squat","step":"Step","raise_arms":"Arms_Up"}}}
```

Appearance schema 2 has the original nine fields plus `top`, `bottom`, `socks`,
`shoes` and `headwear`. Schema-1 stored looks remain accepted and normalize to
`tank`, `base-shorts`, `none`, `sandals`, `none`. Descriptor/recipe envelopes remain
schema 1. IDs and colours are validated, and peer pack hashes must still match.
No purchase is required for these garments; paid saved-look slots remain separate.
The sundress and both racing suits occupy `top` and cover the stored `bottom`.
Removing a whole outfit restores that bottom; equipping a separate bottom replaces
the whole outfit with the default tank. Racing suits include their matching gloves.
These rules belong to the host resolver: games consume the resulting GLB and need
no clothing-specific branches. Appearance schema 3 is unchanged.
Current appearance schema 3 additionally carries `socksColor`, `shoesColor`,
and `headwearColor` as `#RRGGBB`. Schema 1/2 inputs remain accepted; normalization
adds ivory socks/golf shoes, the original blue-grey sandals and forest headwear.
The wardrobe saves equipment and
colour changes immediately in the active look, using the same `avatar.changed`
delivery. A focused catalogue item is distinct from an equipped item.
Garment selection, optional primary fabric colour and headwear fitting belong
to the console resolver. It preserves one 54-joint rig, garment corrective
tracks and facial metadata, omitting unused meshes/buffers within the existing
64 MiB bound. Do not rely on mesh/accessor array indices across resolved looks.

Load `glb` directly at runtime; it contains the chosen face surface, colors,
garments, skin and corrective animation. Do not copy it into a game package or
save its machine-specific path as player identity. The selected preset lives in
the Trainer profile's SQLite record, not in the game or browser storage.

`avatar.changed` carries the same `avatar` object after a saved change. Draft
editor changes are private to the editor. Apply a new visual at a safe boundary
in your game's action; release the old visual. `avatar_not_ready` means generation
is pending; **a subscribe returning this error remains subscribed**. Missing pack
means capability absent. `no_profile` requires choosing a Trainer first.

On `context.revoked`, `host.stopping`, EOF or connection failure, clear the old
identity/visual. A different profile requires a deliberate fresh handshake.
There is no `avatar.set` for games. Never show the local player as the peer.
The host owns content-addressed local-profile cache paths; these have no automatic
eviction. Peer recipes use the bounded temporary lifetime described below.

## Peer recipe, without transferring models

Local descriptors also contain `recipe`: `{schema:1, packRevision:<SHA256 of the
installed manifest>, appearance:<the canonical appearance object>}`. Send only
this object through the game's existing admitted reliable channel, wrapped as
`{"namespace":"traineros.avatar.v1","recipe":{...}}`. An empty recipe withdraws
the appearance. Current recipes are under 1 KiB. Do not send local profile IDs,
GLB paths, textures, credentials or the full local descriptor.

On the receiving console, `avatar.recipe:1` enables
`avatar.resolve({recipe:...}) -> {avatar:<local render descriptor>}`. It validates
the exact schema, preset IDs, colours and installed pack hash, then constructs
the GLB on a worker thread. It never downloads a model or changes the local
profile. The resulting descriptor intentionally has **no `profile` claim**.
`invalid_avatar_recipe`, `avatar_pack_mismatch` and `avatar_busy` are explicit
failures; use an anonymous marker for an unsupported peer appearance.

There is one construction per connection, at most four globally. Each connection
retains only its latest successful temporary result; consume/load that GLB before
requesting another. Disconnect/profile revocation releases the temporary files.
Already loaded Godot scenes retain their resources. Coalesce rapid updates and
wait for a safe action boundary before requesting/replacing another rig.

`godot/avatar_exchange.gd` handles recipe exchange, duplicate suppression,
one-second construction pacing, latest-update/session fencing and withdrawal.
Attach it to the game's existing record bridge (`session`, `channel`, `send`,
`session_ready`, `closed`, `sdk_record`). The bridge routes this namespace outside
game rule messages and verifies the `network.data.peer` against the admitted
session. Set `can_resolve` when the game needs to defer loading during an action.

Identity comes from the admitted session member, **not the recipe**. This is not
a server-account lookup or proof of paid cosmetic ownership. The accepted
[TrainerOS identity API](PROTOCOL.md#backend-identity-preview) is separate: an avatar recipe does not
authenticate a Player UUID, a Fluxer account or a local profile.

## Godot / Pocket Golf

`godot/avatar_client.gd` is a read-only consumer without Lobby dependencies.
`godot/avatar_presenter.gd` validates the file hash and loads the external GLB
using Godot's runtime `GLTFDocument`. Copy/version these **code files** as the SDK
dependency. No art belongs under `res://`.

```gdscript
var client = TrainerAvatarClient.new()
client.app_id = "art.abysstail.pocket-golf.avatar"
add_child(client)
client.appearance_changed.connect(func(description):
    var visual = TrainerAvatarPresenter.from_descriptor(description)
    if visual != null: anchor.install_visual(visual, description.profile))
client.unavailable.connect(func(_reason): anchor.clear_identity())
client.connect_host()
```

The existing Pocket Golf `AvatarAnchor.install_visual` is the intended seam.
Use `eye_height` for a head camera and the presenter's +Z forward convention.
Visuals do not participate in ball collision or control shot timing. The first
pack has joint/pose clips, **not** an authored `golf_putt` animation; unsupported
`play_action` returns false. Pack revision 5 adds [facial expressions and mouths](AVATAR_EXPRESSIONS.md)
through the shared presenter; cloth physics remains outside this minimum.
Pocket Golf binds local and remote presenters, positions the
golfer side-on to the ball, uses model eye height and waits until a shot finishes
before replacing appearance. Pack revision 4 was installed on Odin/Flip on
27 October; game/runtime verification is recorded separately.

The Godot presenter adapts linear glTF vertex colors for Compatibility rendering.
It updates only the imported color attribute, preserving UVs, skin, corrective
buffers and the hashed source file. Mobile/Forward+ keep linear colors. Use the
helper as a versioned unit instead of adding game-specific material overrides.
See [Godot's vertex color behavior](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html#class-basematerial3d-property-vertex-color-is-srgb).

The 28 October presenter also evaluates body/garment corrective morphs on the
CPU in Compatibility, where GPU morph playback corrupted otherwise unchanged
head vertices. Original clips drive per-instance weights; skeleton skinning
stays on GPU. Dirty surfaces update before rendering and revocation disconnects
the updater. Other renderers retain GPU morphs. Run `tests/correctives.gd` with a
resolved descriptor to check all eight clips, unchanged head/skin and instance
isolation. Update the SDK code in consumers; an asset-pack update cannot replace
a presenter's code already embedded in a game package.

## Local preparation

### Facial rig, pack revision 5 (28 October 2026)

Revision 5 retains the approved appearance and adds eight mouth poses, nine
expressions and four transient reactions. The full GLB carries named morphs and
`extras.trainerFace` metadata. The resolver's optional `eyeBodyMeshes` mapping
keeps legacy painted eyes attached to their original face surface; the twelve
modular sets retain the prepared face. Install the updated resolver together
with this pack. Descriptors, recipes and saved appearance fields do not change.
Pack hashes still reject peers with a different installed revision.

See the [game API and example](AVATAR_EXPRESSIONS.md) and
[authoring / verification record](../docs/AVATAR_EXPRESSIONS_20261028.md).
The revision 4 delivery below is historical, not proof of revision 5 on devices.

### Approved art, pack revision 4 (27 October 2026)

The shared pack now includes the corrected standalone body (head scale 0.92 and
the retained shorts repair), separate thin-strap tank and four approved anime
hairstyles. The source body remains in
[`approved/base-body`](../assets/avatar/approved/base-body/README.md).

The `eyes` field accepts the retained `round` / `almond` choices and twelve new
IDs: `rogue-base`, `rogue-feminine`, `innocent-base`, `innocent-feminine`,
`sly-base`, `sly-feminine`, `calm-base`, `calm-feminine`, `sleepy-base`,
`sleepy-feminine`, `determined-base`, `determined-feminine`. The wardrobe exposes
them to touch and controller input. Saved legacy choices are preserved.

The resolver selects the matching prepared face and exactly one eye set, retaining
the same skeleton and animation clips. Iris, skin, hair/brows, shirt and shorts
follow the existing appearance colours. Facial blinking/gaze and cloth simulation
are not added. Consumers still load one resolved GLB; they do not assemble meshes
or copy art into games. Descriptor/recipe schema and identity rules are unchanged;
pack hashes fence peers with different installed revisions.

`tools/avatar/import_approved.py APPROVED_ROOT LEGACY_V3_PACK OUTPUT` reproduces
revision 4 from the approved source models and retained v3 face textures/masks.
The v3 inputs can be restored from commit `ebfdd07c` under
`assets/avatar/packs/trainer-avatar-1`. Only the resulting runtime pack installs
on a console; Blender sources and comparison renders remain authoring assets.

### Static player portraits

Games can capture the resolved model once into a 256px transparent portrait.
Use [Qt cards](qt/README.md) or `godot/avatar_portrait.gd`; the portrait retains
the saved appearance and requires no copied model assets or new host method.
Use the existing recipe exchange for a peer, the admitted session identity for
seat mapping, and an anonymous fallback for bots, local guests or unavailable
avatars. Clear on withdrawal/revocation and fence asynchronous completion.
The renderer must be released after capture rather than running behind each card.


The checked-in pack lives in `assets/avatar/packs/trainer-avatar-1` and installs
once under `share/traineros/avatar/packs`. A development build also finds that
source pack. `TRAINEROS_AVATAR_PACK` explicitly overrides discovery.

For a future authoring rebuild, run `tools/avatar/fit_shirt.py` with Blender and a Tank Top `.blend`
and coordinate `.npz`, then
`tools/avatar/build_pack.py CONSTRUCTOR_PUBLIC_ASSETS OUTPUT --shirt FITTED_SHIRT.glb`
with Python/numpy/scipy/Pillow. Keep intermediate source meshes outside Git. The
compiler retains the complete body's original index accessor and applies
a conservative shirt coverage index only to the rendered outfit. It transfers
donor weights/correctives to the fitted shirt and binds hair/shoes to head/feet.
The owner deleted `TrainerAvatar-local` on 24 October, including those external
authoring inputs and old review captures. The checked-in runtime pack is intact;
using it and changing runtime appearance does not require those deleted inputs.

`tools/avatar/install_pack.py EXTERNAL_OUTPUT` installs once into the user's
shared `traineros/avatar/packs/trainer-avatar-1` data directory. Development can
instead set `TRAINEROS_AVATAR_PACK`; children need only the SDK endpoint.
Qt profile preview requires matching Qt Quick 3D, Quick Timeline and AssetUtils
plugins, including the Assimp import plugin's dependencies. The
shared resolved GLB has no Python, Three.js or Godot runtime dependency.

The owner authorized including the prepared pack in the repository. The
[asset notices](../assets/avatar/README.md) preserve third-party attribution and
the remaining body/Anime Hair 14/20 redistribution review. This is not a final
public binary asset release.
