# SPDX-License-Identifier: GPL-3.0-or-later
extends "../galley.gd"
## Use the existing recipes, inputs, camera and stock operation. Only the
## physical counter mount changes, before Counter.stage creates its bench.

func begin_stage(next: int) -> void:
	if not counter and not ship.outside and ship.hull_fit.active:
		var berth = ship.hull_fit.quarters.berth
		if not berth.set_table(1.):
			return
		counter = Counter.new()
		counter.start(self)
		if not berth.fit_counter(counter):
			close()
			return
	super.begin_stage(next)


func close() -> void:
	super.close()
	if is_instance_valid(ship) and ship.hull_fit.active:
		ship.hull_fit.quarters.berth.set_table(0.)
