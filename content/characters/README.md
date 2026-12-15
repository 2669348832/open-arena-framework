# content/characters/

Character packages. The data contract is documented in [docs/character-schema.md](../../docs/character-schema.md).

Current packages:

- `blue_warrior/character.json` (0.7.0): blue host dual-blade swordsman. Slot 1 is `blade_combo` (three ground stages, a 1 m first-stage lunge, and an airborne spin that reflects projectiles); slot 2 is `boomerang_blade` (returning left-hand short-sword throw); slot 3 is `guard` (cross-guard, 6-point stamina scale, parry window); passive is `combo_momentum` (`wind_momentum`). All are executed by the game. See [docs/blue-warrior.md](../../docs/blue-warrior.md) and [docs/movesets.md](../../docs/movesets.md).
- `red_mage/character.json` (0.6.0): red client staff mage. Slot 1 is `staff_cast` (posture-based orb and 3 m backward dash follow-up); slot 2 is `staff_sweep` (close-range crescent sweep with knockback); slot 3 is `guard` (moon-mirror barrier with a 0.2 s orb-reflecting parry); passive is `empowered_cast` (`moonlight_charge`). All are executed by the game. See [docs/red-mage.md](../../docs/red-mage.md) and [docs/movesets.md](../../docs/movesets.md).

Both reference the shared `humanoid_a` rig. Each package now contains its imported v2 model files under `models/`:

- `blue_warrior/models/`: `blue_warrior.glb` (50,318 tri, 50 bones including 30 finger bones), `long_sword.glb`, `long_scabbard.glb` (0.8×), `short_sword.glb`, `short_scabbard.glb`.
- `red_mage/models/`: `red_mage.glb` (50,000 tri, 50 bones including 30 finger bones) and `staff.glb`.

Godot 4.8 has imported these GLBs and generated the sibling extracted textures and `.import` sidecars. Both `character.json` files now populate `visuals` with the body model, per-bone weapon/scabbard attachments, and a static base pose. The game displays them through `CharacterVisual`; the old capsule and box-weapon visuals are only a fallback. All three active slots, guards, and passives are executed by `game/main.gd`. Formal skeletal animation clips, VFX, and SFX assets are still absent; attack/guard/traversal poses currently stay in the static base pose. Asset license and attribution are recorded in the root [ASSETS_LICENSE.md](../../ASSETS_LICENSE.md).

To validate all packages:

```text
python tools/validate_characters.py
```
