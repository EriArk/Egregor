# Egregor

This public tree contains the released Egregore client. Keep server source, internal art, unreleased work, test profiles and private evidence in a separate private repository. Verify the selected repository and the file list before each push. Keep deployment credentials and account data out of both repositories. Preserve the free OctoFox OS integration and its existing Home entry, SDK identity and saves.

The active tracker is [EriArk/Egregor](https://github.com/EriArk/Egregor/issues). Use the [number map](docs/ISSUES_RU.md#перенумерация) for historical references. Former fleet task 313 is now [36](https://github.com/EriArk/Egregor/issues/36). The current ship is Wayfarer. Work on one ship at a time.

**Owner decision, 20 December 2026 — Egregore development team.**
Use a team of agents for Egregore development. Adapt roles to the task.
Assign independent areas in parallel and have one lead integrate and
verify the playable path. Build the visuals alongside each feature.
Include polished UI, ship art or combat effects as applicable in the
same milestone. Judge the combined result in game from the first
playable version. Only additional refinements can wait.
Plan Egregore work in order of first use. Walk through a new player's
choices and prioritize basic game feel and the working backend paths
needed for each step before later activities.

**Owner decision, 19 December 2026 — playable features.** Deliver each
gameplay change as a complete path from discovery through a real result
and a safe return. Before enabling a new dependency, check a new profile
and an existing save, missing equipment, no fuel or money, interrupted
sessions, save failure, cancellation and retry where applicable. Keep
previously earned progress and never duplicate a payment. Provide a
reachable alternative without the missing prerequisite.

Ship the whole path for all eligible players in the same delivery,
including required API support, migrations and runtime configuration. Check
the deployed path. Do not leave a feature waiting for a separate activation
request. Preserve authentication, ownership, payment and gameplay checks.
When a dependency fails, explain the next action and allow a safe retry.
Keep the existing working route until its replacement is usable.

Record every temporary solution, its location, linked issue,
replacement condition and removal test in the
[temporary solutions register](docs/EGREGORE_ROADMAP_RU.md#временные-решения).
Update it when replacing or removing the workaround.

**Owner decision, 19 December 2026 — living roadmap.** Before each batch,
check [the project queue](docs/ROADMAP.md), [issue decisions](docs/ISSUES_RU.md)
and [branch audit](docs/BRANCHES_RU.md). For Egregore start with
[the game roadmap](docs/EGREGORE_ROADMAP_RU.md). Keep it at milestone
level. Derive the tasks for the selected milestone from current issue
bodies, comments, [decisions](docs/EGREGORE_DECISIONS_RU.md) and code
when starting that milestone. Use
`python3 tools/check-roadmap.py` when checking for tracker changes. Read
changed issues and comments before resolving overlaps. Keep the relevant
task current as work progresses. Record the date, decision, evidence,
remaining work and next acceptance step in the same batch. Distinguish code
in main, delivery, live service and device verification. Keep hands-on
checks in [the separate queue](docs/EGREGORE_DEFERRED_CHECKS_RU.md).
Preserve a rollback point before edits. Get explicit owner agreement before
changing approved work, including indirectly through shared components and
any part of Start. Keep existing UI and navigation outside that agreement.

**Owner decision, 20 December 2026 — Egregore.** A change to approved
gameplay or UI explicitly specified by the owner in a new issue already
has that agreement, including for Start. Do not ask again for that change.
For additional effects on approved work, isolate them or explain them and
wait for explicit agreement. Follow the [Persistent guide](docs/EGREGORE_PERSISTENT_RU.md)
when planning long tasks, before changing shared components, at each major
milestone and after context compaction. Keep checks focused on the changes
and the paths they can affect. Stop once the question is answered. Resume
from recorded results after compaction and continue useful work.

For time-limited Egregore sessions, [plan backwards from the deadline](docs/EGREGORE_PERSISTENT_RU.md#как-закончить-к-сроку).
Allow time to integrate, build, verify the affected paths and report.
Finish early at a release-ready point if the next useful change cannot
fit. Release readiness alone does not authorize publishing.

For [Egregore development reports](docs/EGREGORE_PERSISTENT_RU.md#что-показать-владельцу),
provide a short change list and selected in-game screenshots. Even if an
issue asks for video, use clips only for animations or effects that are
better judged in motion. Keep technical notes in the roadmap.

Use creative judgment for small additions that serve the assigned task
and preserve approved decisions. Report discretionary gameplay choices.
The lead should experience the changed sequence as a player would. Keep
controls, terminology, visuals, audio and game state consistent across
transitions. Make the next action, its outcome and the way back clear.
When blocked, explain the next feasible step at the point of interaction.
See [initiative and scope](docs/EGREGORE_PERSISTENT_RU.md#инициатива-и-целостность-игры).

**Owner decision, 18 December 2026, standalone Egregore.** After each
tested batch of Egregore changes on main, install the updated standalone
Armada build on the owner's Odin 2 for hands-on testing. Use the existing
Egregore shortcut and launcher, preserve sign-in and saves, keep a rollback
copy and verify the installed files. Leave the player in control of launch.
If the device is unreachable or a session is active, stage what you can
and report the pending switch. This ongoing request applies to Odin 2 only.


Only publish after an explicit release request. Keep test builds local by default. The historical public Daily uploader has been retired. The [private staging procedure](experiences/egregore-linux/windows/README.md#signed-daily-channel) is for internal work. See [delivery checks](docs/DELIVERY_RU.md) before distributing anything to players. Keep the installed game identifiers and shared build number stable during local tests.

Use disk-backed pc-scratch on the development PC for large intermediates. Preserve a rollback before edits and never force-push shared history. Record results, checks and pending delivery in the project status and roadmap. Keep user-facing reports concise in Russian with Доделано and Недоделано where applicable.
