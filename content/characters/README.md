# content/characters/

Character packages. The data contract is documented in [docs/character-schema.md](../../docs/character-schema.md).

Current packages:

- `blue_warrior/character.json` (0.7.0): blue host dual-blade swordsman. Slot 1 is `blade_combo` (three ground stages, a 1 m first-stage lunge, and an airborne spin that reflects projectiles); slot 2 is `boomerang_blade` (returning left-hand short-sword throw); slot 3 is `guard` (cross-guard, 6-point stamina scale, parry window); passive is `combo_momentum` (`wind_momentum`). All are executed by the game. See [docs/blue-warrior.md](../../docs/blue-warrior.md) and [docs/movesets.md](../../docs/movesets.md).
- `red_mage/character.json` (0.6.0): red client staff mage. Slot 1 is `staff_cast` (posture-based orb and 3 m backward dash follow-up); slot 2 is `staff_sweep` (close-range crescent sweep with knockback); slot 3 is `guard` (moon-mirror barrier with a 0.2 s orb-reflecting parry); passive is `empowered_cast` (`moonlight_charge`). All are executed by the game. See [docs/red-mage.md](../../docs/red-mage.md) and [docs/movesets.md](../../docs/movesets.md).

Both reference the shared `humanoid_a` rig. No model, animation, VFX, or SFX assets exist in the repository yet. Blue Warrior's dual blades, the boomerang short sword, the Red Mage's staff, and the guard barriers are generated at runtime from primitive descriptors. All three active slots, the guards, and the passives are executed by `game/main.gd`; formal skeletal animations and model integration are still pending.

To validate all packages:

```text
python tools/validate_characters.py
```
