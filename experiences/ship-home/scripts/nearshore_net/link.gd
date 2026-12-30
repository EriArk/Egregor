# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One explicitly verified pilot. send_dispatch is the sole transport.
## poll/stage propose changes. Only ack after the caller's atomic save publishes
## them. A timeout, disconnect or cancel cannot drop an unacknowledged result.
const Wire = preload("protocol.gd")
const Journal = preload("journal.gd")
const Orders = preload("orders.gd")
const PilotProjection = preload("projection.gd")
const SpecialReceipts = preload("special_receipts.gd")
const Manifest = preload("manifest.gd")
const Course = Wire.Course
const Career = Journal.Career
const REFRESH_MS := 60000
const FUND_FRESH_MS := 10000 # Two usual manifest intervals, as in the island tour.
const IDLE_MS := 400
const PACE_MS := 180
const TIMEOUT_MS := 26000 # workshop_client expires dispatch at 25 seconds
const BACKOFF := [800, 2000, 5000, 12000, 30000, 60000]
const REREAD := [
	"voyage_changed", "lesson_recorded", "graduation_unavailable", "practice_recorded",
	"trial_already_used", "general_right_required", "professional_right_required",
	"title_unavailable", "trial_evidence_required", "trial_score_required", "trial_major_required",
	"lesson_prerequisite", "ship_not_issued", "wand_required", "practice_complete"
]
const STOP := ["operation_payload_conflict", "practice_source_conflict", "practice_source_invalid",
	"practice_receipt_invalid", "invalid_request", "lesson_unknown", "practice_unknown"]
var _client
var _profile := ""
var _owner := ""
var _state := {}
var _sequence := 0
var _offer := {}
var _latest := {}
var _mail := {}
var _manifest := {}
var _supplied := {}
var _ticket := ""
var _operation := ""
var _refusal := ""
var _clinic_wait := ""
var _fund_cash := -1
var _fund_until := 0
var _problem := ""
var _saturated := 0
var _attempt := 0
var _after := 0
var _due := 0
var _deadline := 0
var _stopped := false
var _revoked := false

func _now() -> int:
	return Time.get_ticks_msec()

func arm(client) -> void:
	if is_instance_valid(_client) and _client.dispatch_reply.is_connected(_reply):
		_client.dispatch_reply.disconnect(_reply)
	_clear_session()
	_client = client
	if is_instance_valid(_client):
		_client.dispatch_reply.connect(_reply)

func unbind() -> void:
	_clear_session()
	_profile = ""
	_owner = ""
	_state = {}
	_revoked = false

func bind(profile: String, owner: String, saved: Variant = {}) -> bool:
	unbind()
	if profile.strip_edges().is_empty() or profile.to_lower() == "guest" or owner == "" or Wire.Yard.uuid(owner) != owner:
		_problem = "invalid_owner"
		return false
	var state := Journal.restore(saved, owner)
	if state.is_empty():
		_problem = "invalid_journal"
		return false
	_profile = profile
	_owner = owner
	if _changed():
		unbind()
		_problem = "identity_changed"
		return false
	_state = state
	return true

func _clear_session() -> void:
	_ticket = ""
	_operation = ""
	_latest = {}
	_mail = {}
	_manifest = {}
	_supplied = {}
	_offer = {}
	_refusal = ""
	_clinic_wait = ""
	_fund_cash = -1
	_fund_until = 0
	_problem = ""
	_saturated = 0
	_attempt = 0
	_after = 0
	_due = 0
	_deadline = 0
	_stopped = false

func _changed() -> bool:
	if not is_instance_valid(_client) or not _client.active:
		return false
	return (_client.profile_id != "" and _client.profile_id != _profile) \
		or (_client.dispatch_player != "" and _client.dispatch_player != _owner) \
		or (_client.inventory.has("player_id") and _client.inventory.player_id != _owner)

func _bound() -> bool:
	if _state.is_empty() or _revoked:
		return false
	if _changed():
		_revoke()
		return false
	return true

func _online() -> bool:
	return not _revoked and not _state.is_empty() and is_instance_valid(_client) \
		and _client.active and not _client.connecting and _client.boarding_authorized \
		and _client.supported and _client.voyage_capable and _client.profile_id == _profile \
		and _client.dispatch_player == _owner and not _changed()

func _revoke() -> void:
	_clear_session()
	_revoked = true
	_problem = "identity_changed"

func snapshot() -> Dictionary:
	return _state.duplicate(true) if _bound() else {}

func matches(course: Course, career: Career) -> bool:
	return _bound() and Orders.matches(_state, course, career)

func status() -> Dictionary:
	var held := 0
	for row: Array in _state.get("rows", []):
		if row[0] == "held":
			held += 1
	return {
		"held": held, "saturated": _saturated,
		"bound": not _state.is_empty() and not _revoked, "online": _online(),
		"version": _state.get("head", {}).get("version", -1),
		"queued": _state.get("rows", []).size(), "pending": not _state.get("pending", {}).is_empty(),
		"busy": _ticket != "", "saving": not _offer.is_empty(),
		"issue": _clinic_wait if _clinic_wait != "" else _problem,
		"retry_ms": maxi(0, _after - _now()), "stopped": _stopped or _revoked or _clinic_wait != ""
	}

func retry() -> void:
	if not _bound():
		return
	_after = 0
	_due = 0
	_stopped = false

# A notice belongs to the sealed, locally paid selection. Never expose a
# command key, grant a right, or use a world balance as payment authority.
func clinic_status(actor: String) -> Dictionary:
	if actor != _owner or not _bound() or not _online():
		return {}
	var info := {}
	if _fund_cash >= 0 and _now() < _fund_until:
		info.cash = _fund_cash
	if _clinic_wait != "":
		var row: Array = _state.rows[0]
		var general: bool = row[0] == "general"
		info.deferred = {"issue": _clinic_wait, "kind": row[0], "rank": row[1] if general else row[3],
			"career": "" if general else row[1], "effect": "" if general else row[2]}
	return info

func retry_clinic(actor: String, notice: Dictionary) -> bool:
	if notice.is_empty() or clinic_status(actor).get("deferred") != notice or not _offer.is_empty():
		return false
	_clinic_wait = ""
	_problem = ""
	retry()
	return true

func _fail(problem: String, stop := false) -> void:
	_problem = problem
	_stopped = stop
	_after = _now() + int(BACKOFF[mini(_attempt, BACKOFF.size() - 1)])
	_attempt = mini(_attempt + 1, BACKOFF.size())

func _propose(state: Dictionary, kind: String, remote: Dictionary = {}, changes: Dictionary = {}) -> Dictionary:
	Journal.seal(state)
	if state.rows.size() > Journal.MAX_ROWS or JSON.stringify(state).to_utf8_buffer().size() > Journal.MAX_BYTES:
		_fail("journal_full")
		return {}
	_sequence += 1
	_offer = {"token": _sequence, "state": state, "kind": kind, "remote": remote}
	# Count only reconciled personal drafts with zero remaining credit.
	# Session diagnostic, never a server result, a receipt or a refusal.
	if kind == "reply":
		_offer["saturated"] = changes.capped.size()
	var summary := remote.duplicate()
	summary.erase("history")
	if changes.get("import_keel", false):
		_offer["authority"] = summary
		_offer["replacements"] = changes.replacements
	return {
		"token": _sequence, "next": state.duplicate(true), "remote": summary.duplicate(true),
		"course": changes.get("course", {}), "career": changes.get("career", {}),
		"import_keel": changes.get("import_keel", false)
	}

# Profile calls this on its detached Fund inside the same write as Career
# and the journal. The receipt plan never leaves the current verified offer.
func import_accepted(world, actor: String, data: Dictionary) -> bool:
	if not _bound() or not _online() or actor != _owner or _offer.get("authority") != data:
		return false
	if _offer.replacements.is_empty():
		return world.keel.import_accepted(world, actor, data)
	return SpecialReceipts.settle(world.keel, actor, data, _offer.replacements, world.now)

func stage(course: Course, career: Career, action: Dictionary, operation_id: String = "") -> Dictionary:
	if not _bound() or not _offer.is_empty() or course.summary().get("owner") != _owner \
			or career.owner != _owner or course.graduated != (career.rank >= 0):
		return {}
	var state := _state.duplicate(true)
	if not Journal.append(state, career, course.has_wand(), action, operation_id):
		return {}
	return _propose(state, "local")

func ack(token: int) -> bool:
	if not _bound() or _offer.get("token") != token:
		return false
	if _offer.kind != "local" and not _online():
		_clear_session()
		return false
	_state = _offer.state
	match _offer.kind:
		"reply":
			_saturated += _offer.saturated
			_accept(_offer.remote)
		"manifest":
			_manifest = {}
		"order":
			_after = 0
		"local":
			if _attempt == 0:
				_after = 0
	_offer = {}
	return true

func cancel(token: int) -> bool:
	if _offer.get("token") != token:
		return false
	if _offer.kind != "local":
		# Retain _mail for a new projection against the latest local game.
		_fail("save_failed")
	_offer = {}
	return true

static func _reported_cash(fund: Variant) -> int:
	if not fund is Dictionary:
		return -1
	for field: String in ["opening", "cash", "income", "spent"]:
		if not Wire.Yard.whole(fund.get(field), 0, Wire.Yard.MAX_TOTAL):
			return -1
	if int(fund.cash) + int(fund.spent) != int(fund.opening) + int(fund.income):
		return -1
	return int(fund.cash)

func supplied(actor: String, dest: int) -> bool:
	return actor == _owner and _online() and _supplied.has(dest)

func observe_manifest(data: Dictionary) -> bool:
	_fund_cash = -1
	if not _bound() or not _online():
		return false
	var parsed := Manifest.parse(data, _owner)
	if parsed.is_empty():
		return false
	# A slow request or local save must not overwrite an earlier rack of
	# unprocessed claims. The durable outbox also de-duplicates these refs.
	var entries := _manifest.merged(parsed.entries)
	if entries.size() > Journal.MAX_ROWS:
		return false
	_manifest = entries
	_supplied = Manifest.supply(data.nearshore)
	_fund_cash = _reported_cash(data.nearshore.get("fund"))
	_fund_until = _now() + FUND_FRESH_MS
	if _attempt == 0:
		_after = 0
	return true

func _accept(data: Dictionary) -> void:
	_latest = data
	_mail = {}
	_refusal = ""
	_problem = ""
	_attempt = 0
	_due = _now() + REFRESH_MS
	_after = _now() + PACE_MS

func _reply(id: String, method: String, data: Dictionary, issue: String) -> void:
	if method != "voyage" or _ticket == "" or id != _ticket:
		return
	_ticket = ""
	if not _bound():
		return
	if not _online():
		_clear_session()
		return
	var clinic: bool = _state.pending.get("order", {}).get("action") in ["general", "special"]
	if issue != "":
		if issue in ["profile_changed", "identity_changed"]:
			_revoke()
		elif clinic and _operation != "" and issue == "campaign_fund_empty":
			# No order was opened. Retain its exact key, version and payload.
			_clinic_wait = issue
			_fund_cash = -1
		elif _operation != "" and (issue in REREAD or (issue == "practice_unconfirmed" and _attempt > 0)):
			_refusal = issue
			_fail(issue)
		else:
			_fail(issue, issue in STOP)
		return
	var result := Wire.parse(data, _owner, _operation)
	if result.is_empty():
		_fail("invalid_voyage_reply")
		return
	if not Journal.newer(_state.head, result):
		_fail("stale_voyage_reply")
		return
	_mail = result
	_after = 0
	# A lost funding race can close a version without changing ANY result.
	# Hold this verified read for the usual reconciliation on explicit retry.
	# A real peer change (including an applied or displaced effect) still merges.
	if clinic and _operation == "" and _refusal == "voyage_changed" and result.version > _state.head.version \
			and Wire.digest(result.merged({"version": _state.head.version}, true)) == _state.head.stamp:
		_clinic_wait = _refusal
		_fund_cash = -1

func _project(course: Course, career: Career) -> Dictionary:
	var data := _mail
	var changes := PilotProjection.merge(course, career, data, _state.rows, _state.head)
	if changes.has("problem"):
		_mail = {}
		_fail(changes.problem)
		return {}
	var state := _state.duplicate(true)
	var error := Orders.reconcile(state, data, changes.seen, _refusal, changes.capped, changes.displaced)
	if error != "":
		_mail = {}
		_fail(error, error in STOP)
		return {}
	# Reconcile the sealed command in its original form first. Only the
	# unsent suffix changes body, so it needs a fresh send key on sealing.
	for edit: Dictionary in changes.replacements:
		if edit.row in changes.displaced:
			continue
		var index: int = state.rows.find(edit.row)
		if index < 0:
			_mail = {}
			_fail("effect_conflict")
			return {}
		state.rows[index][2] = edit.effect
		state.rows[index][4] = ""
	# Piggyback the next durable intent on the same disk transaction. It still
	# cannot be sent until ack, even if several batches are ready offline.
	if changes.course.is_empty() and changes.career.is_empty():
		Orders.prepare(state, course, data)
		# Even an unchanged read may have work to seal after a restart.
		if state == _state:
			_accept(data)
			return {}
	# A reread may repair provenance or retire an obsolete intent without
	# importing the same authority into Keel a second time.
	if _state.head.get("version", -1) == data.version:
		changes.import_keel = false
	return _propose(state, "reply", data, changes)

func _send(order: Dictionary) -> void:
	var args := Wire.request(_owner, order)
	if not Wire.fits(_client, args):
		_after = _now() + PACE_MS
		return
	_operation = order.get("operation_id", "")
	_ticket = _client.send_dispatch("voyage", args)
	_deadline = _now() + TIMEOUT_MS
	if _ticket == "":
		_fail("dispatch_unavailable")

func poll(course: Course, career: Career) -> Dictionary:
	if not _bound() or not _offer.is_empty():
		return {}
	if not _online():
		if _ticket != "" or not _latest.is_empty() or not _mail.is_empty() or not _manifest.is_empty() \
				or _clinic_wait != "" or _fund_cash >= 0:
			_clear_session()
		return {}
	var now := _now()
	if _ticket != "":
		if now >= _deadline:
			_ticket = ""
			_fail("dispatch_timeout")
		return {}
	if _stopped or now < _after:
		return {}
	if career.owner != _owner or course.summary().get("owner") != _owner or (career.rank >= 0) != course.graduated:
		_fail("personal_state_mismatch")
		return {}
	if not _mail.is_empty() and _clinic_wait == "":
		return _project(course, career)
	if not _manifest.is_empty() and career.rank >= 0:
		var with_entries := _state.duplicate(true)
		if Manifest.enqueue(with_entries, _manifest, career):
			return _propose(with_entries, "manifest")
		_manifest = {}
	if _clinic_wait != "":
		return {}
	if _refusal != "":
		_send({})
	elif not _state.pending.is_empty():
		if not matches(course, career):
			_fail("journal_mismatch", true)
		elif Journal.obsolete(_state):
			# The service can finish a previously accepted intent on read.
			# Never present a now-ineligible batch as a fresh command.
			_send({})
		else:
			_send(_state.pending.order.duplicate(true))
	elif _latest.is_empty() or now >= _due:
		_send({})
	# A parked receipt needs a new manifest or an authoritative read. Polling
	# it as an order would back off even after its recovery page arrives.
	elif _state.rows.any(func(row: Array) -> bool: return row[0] != "held") \
			or not Orders.course_action(course, _latest).is_empty():
		if not matches(course, career):
			_fail("journal_mismatch", true)
			return {}
		var state := _state.duplicate(true)
		var problem := Orders.prepare(state, course, _latest)
		if problem != "":
			_fail(problem)
		elif not state.pending.is_empty():
			return _propose(state, "order")
	else:
		_after = now + IDLE_MS
	return {}
