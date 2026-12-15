# content/rigs/

Shared rig descriptors.

The first vertical slice uses one humanoid rig:

- [humanoid_a.json](humanoid_a.json): 50 skeleton bone names (20 body bones plus 30 finger bones) and anchor points. The finger chains are `Thumb`, `Index`, `Middle`, `Ring`, and `Pinky`, three segments each, suffixed `.L`/`.R`; each first segment parent is the matching `Hand`.

Both characters reference `humanoid_a`. The v2 character GLBs under `content/characters/<id>/models/` (accepted 2026-12-16) carry the matching 50-bone rig. Weapons attach to `Hand.L`/`Hand.R`; there are no separate weapon socket bones. The game now displays these rigs through `CharacterVisual`; formal skeletal animation clips are still pending.
