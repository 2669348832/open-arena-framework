# content/characters/

Character packages. The data contract is documented in [docs/character-schema.md](../../docs/character-schema.md).

Current packages:

- `blue_warrior/character.json`: blue host sword fighter. Slot 1 is a `blade_combo` module with three ground stages and an airborne spin. Attack parameters live under the module's free-form `params`; see [docs/blue-warrior.md](../../docs/blue-warrior.md).
- `placeholder_warden/character.json`: red client placeholder. Its final weapon and moveset are still to be defined.

Both reference the shared `humanoid_a` rig. No model, animation, VFX, or SFX assets exist yet. Blue Warrior's sword is generated at runtime from a primitive box descriptor in its package.

To validate all packages:

```text
python tools/validate_characters.py
```
