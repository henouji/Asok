# Report 032: a still opening, a flag that ripples

The user, 2026-12-28: "there's a spin that happens when the fight start, remove that. also the flag moves unnaturally when passed".

- **The start of a fight.** The view began at its default turn and then swung round to the side the knight stands on, while the
  knight and the monster turned to face each other. `Board3D.place_knight` now sets all three at once. The view still
  turns when the knight walks round a corner.
- **The gatehouse flag.** Its swing was worked out from the time since the fight began times a speed that changed during the
  gust, so the flag jumped back and forth, more the longer the fight took (up to 87 degrees in one frame). The wave now adds up
  frame by frame, and the gust eases in and out. The cloth is also cut into columns hinged on each other, so
  it ripples from the pole instead of swinging like a door.

## Checks
- `scripts/smoke_motion.gd` (new) opens a fight on every space of the ring and follows the flag through two gusts: nothing turns
  at the start, and the flag moves at most 1.8 degrees in a frame.
