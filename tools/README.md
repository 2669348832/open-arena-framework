# tools/

Content validation and creator tooling.

## Character validator

`validate_characters.py` checks CharacterData v0.1 packages without third-party dependencies:

```text
python tools/validate_characters.py
```

It validates:

- required and allowed fields;
- one shared rig reference and rig bones;
- skill/module references and slots;
- VFX/SFX coverage for every skill;
- hitbox/hurtbox shapes and bone references;
- the module budget total.

To validate a specific file:

```text
python tools/validate_characters.py path/to/character.json
```

The eventual creator editor should call the same validation rules, so locally valid packages remain valid when shared.
