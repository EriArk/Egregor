# Egregore desktop test 2 · 14 December 2026

The three captures below come from the Windows x64 game under Wine on a
separate virtual display using OpenGL software rendering at 1152 × 648.
The fps readout describes this test setup only.

- [F1 from the title screen, on foot](windows-walk.png)
- [Flight controls, selected gamepad button and live reference](windows-helm.png)
- [Detail settings, adaptive resolution and meter](windows-performance.png)

## Results

- Godot title and options checks passed for the browser retry path, a stalled
  pilot sync, new and returning pilots, input swaps, pause navigation, video
  persistence and adaptive scale bounds and recovery. Account state transitions
  used fixtures.
- Both Linux and Windows compatibility launches used OpenGL with a window.
  The existing display configuration survived the temporary session.
- Installed the Windows x64 package over test 1 in an isolated Wine prefix.
  Verified the compatibility Start menu entry, then reinstalled the final
  package and compared the installed guide and saved display file.
- Installed standalone test 2 on Linux with a separate rollback copy of test 1.
  [Package checksums](SHA256SUMS) identify the local files. The public update
  index remains at test 1. There is no binary release for test 2 on the feed.
- Shared Ship Home start menu and flight mode checks passed locally. Updated
  integrated Ship Home on the development PC, Odin 2 and Flip 2. The Odin
  headless start menu check passed. The handheld menu still uses its own guide.

## Next acceptance run

On a Windows x64 PC, install the executable, complete a fresh Fluxer sign-in,
relaunch to check session persistence, try both mouse and a physical pad in
flight, and compare the normal and compatibility shortcuts. Test a native GPU
before drawing conclusions about frame rate.
