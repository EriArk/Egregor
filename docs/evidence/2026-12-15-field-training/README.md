# Work & field · desktop test 4

The second training tab is available at **Pause → Training → Work & field**.
Use left or right to change tabs. These 1280 × 720 images come from the
standalone Linux game with a sample pilot and isolated saves. The capture
script staged the ship and the pilot near the relevant activities.

[Lessons](work.png) · [Local services](port.png) · [Freight offer](contract.png)
· [Ore seam](seam.png) · [Casting](cast.png)

## Verification on 15 December 2026

- [Field training](../../../experiences/ship-home/tests/field_training.gd)
  switches tabs with gamepad events and exercises the mission board, supplier
  warehouse and recipient. The test moves the ship between berths. It checks
  failed writes, unrelated deliveries, stale and rejected replies and the
  per-pilot record after reloading. The dispatcher replies are fixtures.
- [Pilot training](../../../experiences/ship-home/tests/pilot_training.gd)
  exercises the shared navigation and approach logic in simulated flight.
  The freight reservations suite also passed.
- Fishing keeps a real catch on each of two piers. Mining checks a miss,
  cancellation and three successful cuts. Workshop tests feed the client
  sample server replies for timed refining, printing and collection.
  No production inventory or credits were spent.
- On Linux the packaged standalone game passed the title, desktop options,
  pilot and field tests. The installed game passed the field test again.
  Integrated Ship Home revision `61afc4a5fa976993` passed field training,
  flight training and the controller pause menu test.
- Both Odin 2 and Flip 2 selected Ship Home revision `edb2cbc9e5a8fc70`.
  On Odin, both training suites passed headlessly before activation.
  Flip received the same build without duplicating the gameplay tests.
- Under Wine, the x64 installer upgraded a private test 3 install to test 4.
  The settings file matched its original hash and the Windows engine ran
  field training successfully. [Local test build hashes](SHA256SUMS).
  No public release or update feed was changed.

## Follow-up

Try a live network shipment and a timed order on a signed-in test account.
Check the physical controls on a handheld and launch the installer on a
Windows PC. Wine and scripted input do not cover those checks.
