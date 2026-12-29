# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One explicitly verified pilot. send_dispatch is the sole transport.
## poll/stage propose changes. Only ack after the caller's atomic save publishes
## them. A timeout, disconnect or cancel cannot drop an unacknowledged result.
const Wire = preload("protocol.gd")
const Journal = preload("journal.gd")
const Orders = preload("orders.gd")
const PilotProjection = preload("projection.gd")
const Manifest = preload("manifest.gd")
const Course = Wire.Course
const Career = Journal.Career
const REFRESH_MS := 60000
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
var _ticket := ""
var _operation := ""
var _refusal := ""
var _problem := ""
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
	_offer = {}
	_refusal = ""
	_problem = ""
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
		"held": held,
		"bound": not _state.is_empty() and not _revoked, "online": _online(),
		"version": _state.get("head", {}).get("version", -1),
		"queued": _state.get("rows", []).size(), "pending": not _state.get("pending", {}).is_empty(),
		"busy": _ticket != "", "saving": not _offer.is_empty(), "issue": _problem,
		"retry_ms": maxi(0, _after - _now()), "stopped": _stopped or _revoked
	}

func retry() -> void:
	if not _bound():
		return
	_after = 0
	_due = 0
	_stopped = false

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
	var summary := remote.duplicate()
	summary.erase("history")
	return {
		"token": _sequence, "next": state.duplicate(true), "remote": summary.duplicate(true),
		"course": changes.get("course", {}), "career": changes.get("career", {}),
		"import_keel": changes.get("import_keel", false)
	}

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

func observe_manifest(data: Dictionary) -> bool:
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
	if issue != "":
		if issue in ["profile_changed", "identity_changed"]:
			_revoke()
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

func _project(course: Course, career: Career) -> Dictionary:
	var data := _mail
	var changes := PilotProjection.merge(course, career, data, _state.rows)
	if changes.has("problem"):
		_mail = {}
		_fail(changes.problem)
		return {}
	var state := _state.duplicate(true)
	var error := Orders.reconcile(state, data, changes.seen, _refusal)
	if error != "":
		_mail = {}
		_fail(error, error in STOP)
		return {}
	# Piggyback the next durable intent on the same disk transaction. It still
	# cannot be sent until ack, even if several batches are ready offline.
	if changes.course.is_empty() and changes.career.is_empty():
		Orders.prepare(state, course, data)
		# Even an unchanged read may have work to seal after a restart.
		if state == _state:
			_accept(data)
			return {}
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
		if _ticket != "" or not _latest.is_empty() or not _mail.is_empty() or not _manifest.is_empty():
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
	if not _mail.is_empty():
		return _project(course, career)
	if not _manifest.is_empty() and career.rank >= 0:
		var with_entries := _state.duplicate(true)
		if Manifest.enqueue(with_entries, _manifest, career):
			return _propose(with_entries, "manifest")
		_manifest = {}
	if _refusal != "":
		_send({})
	elif not _state.pending.is_empty():
		if not matches(course, career):
			_fail("journal_mismatch", true)
		else:
			_send(_state.pending.order.duplicate(true))
	elif _latest.is_empty() or now >= _due:
		_send({})
	elif not _state.rows.is_empty() or not Orders.course_action(course, _latest).is_empty():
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
