# Report 023: visual polish

A pass over the look of every screen, in the same voxel style. Real screenshots: `docs/shots/023/`.

- **Colours were washed out, now they show as written.** The mesh material didn't say that its colours are screen colours, so
  each came out pale, and sun plus ambient light went far past white, so pale stone and sand lost all detail. The light and
  the sky now live in one place, `art/daylight.gd`.
- **Depth:** `VoxelMesh` shades the nooks between cubes (worked out once, when a mesh is built). A sky gradient lies behind the 3D views.
- **Ground:** the courtyard is sand with a round paved yard, the grass has tufts and small flowers, the water glints.
- **Life:** the standing figures breathe. A small gold arrow marks the player's figure while it stands.
- **Rest and Victory** are small 3D scenes (`scenes/diorama.gd`): a camp at dusk, and a podium with the Warden on its back.
  Defeat keeps its ring and numbers, under a dusk sky.
- **UI:** buttons have a lit top and a shaded foot, reward cards have a field in their family's colour, and the grey empty
  box in place of the Roll button is gone. The second choice on the end screens is a cream button.

No rules changed.

## Checks
- 191 unit tests (2 new), `smoke_ui`, `smoke_menu`, `smoke_playback` and `smoke_tutorial` pass.
- `scripts/shot_polish.gd` takes real shots of every screen; it needs a display (see its first lines).
- Building the scenes takes longer, measured without a display: menu 78 to 138 ms, map 38 to 78 ms, fight 33 to 47 ms.
- Not played by hand, not tried in the web build or on a real graphics card.
