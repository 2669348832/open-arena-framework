# Character package schema v0.1.0

Status: draft data contract for the first 1v1 vertical slice.

A character is a **data package**. The engine code owns the generic rules; the package describes a specific character. The first schema is intentionally small. It is versioned so it can grow without silently breaking existing characters.

## Package layout

```text
content/
  rigs/
    humanoid_a.json                 # shared rig descriptor
  characters/
    blue_warrior/
      character.json
      models/                       # imported GLBs and Godot import sidecars
    red_mage/
      character.json
      models/
```

A character package is a directory named after its character `id`, containing `character.json` and its visual/animation/audio assets. The two v2 packages currently ship their final model GLBs in `models/`.

## Top-level fields

| Field | Type | Required | Notes |
|---|---|---|---|
| `schema_version` | string | yes | Must be `0.1.0` for this document. |
| `id` | string | yes | Lowercase `snake_case`; must match the package directory name. |
| `version` | string | yes | Semantic version of this character's data/balance. |
| `display_name` | string | yes | Human-readable name. |
| `description` | string | yes | Short description. |
| `status` | string | yes | e.g. `placeholder`, `draft`, `approved`. |
| `tags` | array[string] | yes | Free-form tags for filtering/search. |
| `rig` | string | yes | Must reference `content/rigs/<rig>.json`. |
| `visuals` | object | yes | Required keys: `model`, `materials`, `animation_set` (strings or `null`). Optional keys: `attachments` and `base_pose`; see Visual assets below. |
| `stats` | object | yes | Flat numeric attributes. The current spike reads `max_health`, `height`, `move_speed`, `jump_height`, `max_stamina`, `stamina_regen`, and `dodge_distance`; crouch height is derived from `height`. |
| `budget` | object | yes | `{ "total": <number> }`; see Budget below. |
| `modules` | object | yes | `attack`, `defense`, and `passive` module arrays. |
| `skills` | array | yes | Active skills; each references a module. |
| `hitboxes` | object | yes | Named attack hitboxes. |
| `hurtboxes` | object | yes | Named body hurtboxes. |
| `vfx` | object | yes | Maps every skill id to a VFX path or `null`. |
| `sfx` | object | yes | Maps every skill id to an SFX path or `null`. |
| `license` | object | yes | `content_license`, `author`, `source`. |

Unknown top-level fields are rejected in v0.1; adding a field requires a schema version bump.

## Visual assets

`visuals.model` points to the character's imported body GLB. `materials` is reserved for a future material override and `animation_set` will point at the animation clips; both are still `null`. Two optional fields are used by the current v2 packages:

- `attachments` (object): keys are lowercase `snake_case` attachment roles. Each entry has:
  - `model`: a `res://` path to an independent weapon/scabbard GLB.
  - `bone`: an existing bone in the character's rig.
  - `position`: three numbers in bone-local space.
  - `rotation_degrees`: three numbers, composed by the engine as `B_x * B_y * B_z` with positive rotation about the named axes.
  - Current roles are `primary_weapon`, `offhand_weapon`, `scabbard_left`, and `scabbard_right`. The game uses `offhand_weapon` to hide the short sword while it is thrown.
- `base_pose` (array): a static display pose, not an animation clip. Each entry has `bone`, `axis` (three numbers in the bone's rest-local space), and `degrees`. The engine applies `rest_rotation * Quaternion(axis, degrees)`. The current poses lower the arms, curl the gripping fingers, and counter-rotate the mage's staff hand. Formal animation clips will replace this pose.

Example:

```json
"visuals": {
  "model": "res://content/characters/blue_warrior/models/blue_warrior.glb",
  "materials": null,
  "animation_set": null,
  "attachments": {
    "primary_weapon": {
      "model": "res://content/characters/blue_warrior/models/long_sword.glb",
      "bone": "Hand.R",
      "position": [0.0, 0.06, 0.0],
      "rotation_degrees": [90.0, 0.0, 0.0]
    }
  },
  "base_pose": [
    {"bone": "UpperArm.R", "axis": [1.0, 0.0, 0.0], "degrees": -58.0}
  ]
}
```

The GLBs are authored facing Godot +Z; the game's forward is -Z. `CharacterVisual` rotates the whole model wrapper 180° about Y at display time (user decision A), so the asset files stay unmodified. The validator checks that visual and attachment model paths exist and that attachment/base-pose bones exist in the referenced rig.

## Modules

`modules` contains arrays of module objects:

```json
{
  "id": "slash",
  "kind": "melee_sweep",
  "cost": 25,
  "hitbox": "slash_arc",
  "params": {
    "damage": 12,
    "range": 2.2
  }
}
```

- `id`: unique module id, `snake_case`.
- `kind`: the generic behavior type the future combat code will implement.
- `cost`: numeric budget cost.
- `params`: generic, free-form parameter object for now.
- `hitbox`: optional reference to a key in `hitboxes`.
- `attack` and `defense` arrays must be non-empty. `passive` may be empty.
- Every `attack`/`defense` module must be referenced by at least one skill.

### Module kinds currently executed

The v0.1 validator accepts free-form `params`; the Godot 0.12.0 combat code interprets these kinds:

- `melee_sweep`: one startup/active/recovery swing using `damage`, `range`, `arc_degrees`, and the three timing fields.
- `blade_combo`: a three-stage ground sword combo plus an optional airborne spin. A stage may also declare a `forward_lunge` distance (Blue's first stage uses `1.0`). The full parameter shape and current blue reference values are in [blue-warrior.md](blue-warrior.md).
- `staff_cast`: a staff raise, a projectile launch (grounded or airborne), and an optional jump-key follow-up dash. The orb hit check is posture-based: the caster's launch posture and the target's posture at contact select hit/miss; see [red-mage.md](red-mage.md). The current Red Mage parameter shape is in that file.
- `boomerang_blade`: a returning left-hand short-sword throw. It reads `startup`, `recovery`, `projectile` (speed, return speed, maximum distance, height, radius, spin, outgoing/return damage and on-hit entries) and `lock_slots_while_away`. Blue's slot 2 is the reference at `Q`; see [movesets.md](movesets.md).
- `staff_sweep`: a ground-or-air close-range crescent hit with `startup`, `active`, `recovery`, `damage`, `range`, `hit_arc_degrees`, `knockback_distance`, `knockback_duration`, and an optional `on_hit`.
- `guard`: a held stance with `damage_multiplier`, `stamina_cost`, `hold_drain_per_second`, `move_speed_multiplier`, `parry_window`, `parry_stun`, `parry_knockback_distance`, and an optional `reflect_projectiles` flag. The engine adds the front-of-character check, stamina hold drain/break, and melee/projectile results.
- `combo_momentum`: `max_stacks`, `stack_duration`, `move_speed_bonus_per_stack`, and `cooldown_rate_bonus_per_stack`. Blue's `wind_momentum` is the reference passive.
- `empowered_cast`: a timed charge triggered by a named event (`trigger`), affecting the next cast whose module id matches `applies_to`, with `duration`, `damage_multiplier`, and `stun_bonus`. Red's `moonlight_charge` is the reference passive.

The blade and staff modules also read an optional `on_hit: {"status": ..., "duration": ...}` object on a stage or projectile. Implemented status names are `stun` and `knockup`. The old global attack-root rule was removed in 0.10: normal movement and (for Blue) new jumps are allowed during attacks. The mage's Space input remains its cast-follow-up control. Dodge/stamina are generic engine mechanics; `stats.max_stamina`, `stats.stamina_regen`, and `stats.dodge_distance` feed them, while dodge duration 0.2 s, invulnerability for that duration, and stamina cost 3 are engine constants. The staff cast's orb hit rule is engine code tied to that attack kind rather than a per-character data parameter; unknown kinds are still accepted as data but are not executed. A new character using one of these implemented kinds can be added without game-code changes if its behavior fits the existing generic parameters, visual attachments, and early combat rules. Slot 2 is `Q`; slot 3 is the held `E` guard.

The two official packages now execute all three active slots plus one passive: Blue uses `blade_combo`, `boomerang_blade`, `guard`, and `combo_momentum`; Red uses `staff_cast`, `staff_sweep`, `guard`, and `empowered_cast`. The parameters above are the current engine shape. The validator still checks only the envelope and references, not these parameter types. The v2 models are displayed with a static base pose; formal skeletal animation clips are still pending. Intended timing, animation, and asset requirements are in [movesets.md](movesets.md).

## Skills

Each skill is an active slot that references exactly one module:

```json
{
  "id": "basic_slash",
  "slot": 1,
  "module": "slash",
  "cooldown": 0.45
}
```

- `id` is unique.
- `slot` is a unique positive integer.
- `module` must exist in `modules`.
- `cooldown` is a non-negative number; the server/host will own the real timer later.
- The first playable target is three active skills and one passive module per character.

## Hitboxes and hurtboxes

Named boxes use one of `box`, `sphere`, or `capsule`.

- `box`: `size` is `[x, y, z]`.
- `sphere`: `radius` is required.
- `capsule`: `radius` and `height` are required.
- `bone` is optional, but if present it must exist in the referenced rig.
- `offset` is optional and is `[x, y, z]`.

This version only validates the shape data. It does not simulate collision yet.

## Budget

- The sum of all module `cost` values in `modules.attack`, `modules.defense`, and `modules.passive` must be less than or equal to `budget.total`.
- Stats are not weighted into the budget in v0.1. Full weighted stat allocation is a later schema revision.
- The validator reports the used budget for each character.

## Versioning

Two different versions are intentional:

- `schema_version`: the contract between tools and the engine. Bump it when the shape changes.
- `version`: the character's content/balance revision. Bump it when the character changes.

Multiplayer will later compare both the game/protocol version and the character package version/hash. A mismatch should reject the room join with a clear message.

## Validation

Run the local validator (no third-party dependencies):

```text
python tools/validate_characters.py
```

It checks required fields, allowed fields, references, rig existence, hitbox shapes, skill/module wiring, VFX/SFX key coverage, and the module budget.

## What v0.1 deliberately excludes

- No custom scripts or executable code in character packages.
- No custom animation graph.
- No full stat-cost weighting.
- No character editor or submission pipeline.
- The v2 visual assets are wired through `visuals` with a static `base_pose`; no animation clips exist yet.

The acceptance test for this schema is not "the characters are balanced". It is:

> A third test character can be added by editing data/assets only, with no game-code changes.
