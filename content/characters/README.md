# content/characters/

Character packages. The data contract is documented in [docs/character-schema.md](../../docs/character-schema.md).

Current packages:

- `blue_warrior/character.json`: blue host sword fighter. Slot 1 is a `blade_combo` module with three ground stages (the first has a 1 m forward lunge) and an airborne spin. Attack parameters live under the module's free-form `params`; see [docs/blue-warrior.md](../../docs/blue-warrior.md).
- `red_mage/character.json`: red client staff mage. Slot 1 is a `staff_cast` module with a projectile and a 3 m backward dash follow-up; see [docs/red-mage.md](../../docs/red-mage.md).

Both reference the shared `humanoid_a` rig. No model, animation, VFX, or SFX assets exist yet. Blue Warrior's sword and Red Mage's staff are generated at runtime from primitive box descriptors in their packages.

To validate all packages:

```text
python tools/validate_characters.py
```
