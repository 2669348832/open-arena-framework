# content/characters/

Character packages. The data contract is documented in [docs/character-schema.md](../../docs/character-schema.md).

Current placeholder packages:

- `placeholder_striker/character.json`: fast melee, light guard, speed passive.
- `placeholder_warden/character.json`: heavy melee, heavy guard, guard passive.

Both reference the shared `humanoid_a` rig. No model, animation, VFX, or SFX assets exist yet.

To validate all packages:

```text
python tools/validate_characters.py
```
