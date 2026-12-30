# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pause-menu playback, driven entirely by the caller. Keep elapsed at zero
## until the first actual Watch frame, so speech can start on ready.
const Watch = preload("watch.gd")
const Stage = preload("watch_replay_set.gd")
const DURATION := Watch.DURATION
var elapsed := 0.
var ready := false
var _host: WeakRef
var _screen: ColorRect
var _image: TextureRect
var _view: SubViewport
var _stage: Stage
var _watch: Watch
var _jobs: Array[Callable] = []
var _intensity := 100.

func begin(h, root: Control) -> bool:
	finish()
	elapsed = 0.
	if not is_instance_valid(h) or not h.paused or not is_instance_valid(root) \
			or not root.is_inside_tree() or root.is_queued_for_deletion():
		return false
	var chart: Array = h.flight.chart_islands.get(Stage.Site.Channel.HOME, [])
	if not Stage.LightRig.available(chart) or not is_instance_valid(h.art):
		return false
	_host = weakref(h)
	_intensity = clampf(float(h.preferences.values.get("Effect intensity", 100.)), 0., 100.)
	_screen = ColorRect.new()
	_screen.name = "WatchReplay"
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.color = Color("081718")
	root.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = SubViewport.new()
	_view.name = "WatchView"
	_view.world_3d = World3D.new()
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.process_mode = Node.PROCESS_MODE_DISABLED
	var pixels := root.size * root.get_screen_transform().get_scale().abs()
	# Fit a 16:9 image, from the handheld's 800×450 up to 1280×720.
	var units := clampi(ceili(minf(pixels.x / 16., pixels.y / 9.)), 50, 80)
	_view.size = Vector2i(16, 9) * units
	_screen.add_child(_view)
	_image = TextureRect.new()
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.hide()
	_screen.add_child(_image)
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image.texture = _view.get_texture()
	_stage = Stage.new()
	_stage.origin = Node3D.new()
	_stage.origin.name = "SouthApproach"
	_stage.origin.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_stage.origin)
	if _stage.origin.get_world_3d() != _view.world_3d or _view.world_3d == root.get_viewport().find_world_3d():
		finish()
		return false
	# No await, thread, deferred callback or background build survives Back.
	_jobs = [_stage.light.build.bind(_stage.origin, chart, h.flight.avionics.orbit_time, h.flight.coast.clock),
			_stage.waterfront, _stage.paving, _stage.berth, _stage.slipway.bind(h.art), _stage.wayfarer]
	for draw: Callable in [Stage.Skyline.runout, Stage.Skyline.shed, Stage.Skyline.ridge,
			Stage.Skyline.terraces, Stage.Skyline.pinnacles]:
		_jobs.append(_stage.skyline.bind(draw))
	_jobs.append(_stage.gardens)
	for id: String in Stage.FRONT:
		_jobs.append(_stage.facade.bind(id))
	_jobs.append(_stage.reception.bind(h.art))
	_jobs.append(_stage.landing.bind(h.art))
	_jobs.append(_stage.wardrobe)
	return true

func step(dt: float) -> bool:
	var h = _host.get_ref() if _host else null
	if not is_instance_valid(h) or not h.paused or not is_instance_valid(_view) \
			or not _view.is_inside_tree() or _screen.is_queued_for_deletion():
		finish()
		return false
	if not _jobs.is_empty():
		# One production module per menu frame. Leave the opaque backing
		# in place throughout assembly, including the final skin retarget.
		var build: Callable = _jobs.pop_front()
		if not build.call():
			finish()
			return false
		return true
	if not ready:
		_watch = Watch.new()
		# Watch reads only these three fields. Never hand it a live ship
		# or a camera belonging to the paused world.
		var scene := {"exterior": _stage.exterior, "art": _stage.light,
				"preferences": {"values": {"Effect intensity": _intensity}}}
		if not _watch.begin(scene, _stage):
			finish()
			return false
		ready = true
		_image.show()
	else:
		if not is_finite(dt) or dt <= 0.:
			return true
		elapsed = minf(DURATION, elapsed + dt)
		if elapsed >= DURATION:
			finish()
			return false
		# Watch.begin already sampled zero, including the reduced-motion cut.
		_watch.step(elapsed, _intensity <= 35.)
	var lens := _view.get_camera_3d()
	if not is_instance_valid(lens):
		finish()
		return false
	_stage.frame(lens, 0. if _intensity <= 35. else elapsed)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

func finish() -> void:
	_jobs.clear()
	ready = false
	if is_instance_valid(_view):
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _watch:
		_watch.finish()
		_watch = null
	if is_instance_valid(_image):
		_image.texture = null
	if is_instance_valid(_screen):
		_screen.free()
	_image = null
	_view = null
	_screen = null
	_stage = null
	_host = null
