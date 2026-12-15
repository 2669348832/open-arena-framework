# content/characters/

Character packages. The data contract is documented in [docs/character-schema.md](../../docs/character-schema.md).

Current packages:

- `blue_warrior/character.json`: blue host dual-blade swordsman. Slot 1 is the implemented `blade_combo` with three ground stages (the first has a 1 m forward lunge) and an airborne spin. Draft slot 2 is `boomerang_blade` (returning left-hand short-sword throw), slot 3 is the `guard` module retuned for the 6-point stamina scale with a parry window, and the passive is a data-only `combo_momentum` draft. See [docs/blue-warrior.md](../../docs/blue-warrior.md) and [docs/movesets.md](../../docs/movesets.md).
- `red_mage/character.json`: red client staff mage. Slot 1 is the implemented `staff_cast` with a projectile and a 3 m backward dash follow-up. Draft slot 2 is `staff_sweep` (close-range crescent sweep), slot 3 is `guard` configured as a projectile-reflecting barrier, and the passive is a data-only `empowered_cast` draft. See [docs/red-mage.md](../../docs/red-mage.md) and [docs/movesets.md](../../docs/movesets.md).

Both reference the shared `humanoid_a` rig. No model, animation, VFX, or SFX assets exist in the repository yet. Blue Warrior's sword and Red Mage's staff are generated at runtime from primitive box descriptors in their packages. Only slot 1 is executed by the game; slots 2-3, guard, passives, and the new module kinds are data drafts awaiting engine work and formal animations.

To validate all packages:

```text
python tools/validate_characters.py
```
