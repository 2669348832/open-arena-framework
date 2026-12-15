# Red Mage staff prototype

Status: implemented on 2026-12-16 in game version `0.11.0` (protocol `10`). The client plays the red `red_mage` package. The host is [Blue Warrior](blue-warrior.md). Package version: `0.4.0`.

## Weapon and cast

- The staff is a 1.0 m box held vertically at the character's right side, with its bottom on the ground. Its pivot is at the staff center, so the package's idle position `[0.44, 0.5, 0.0]` puts the bottom at `y = 0`.
- LMB on the ground or in the air starts a staff cast. During startup the staff rises by 0.7 m. When active begins, one orb is launched from the raised staff's midpoint at 1.2 m above the character root (plus elevation if airborne). The staff stays raised through the follow-up window.
- The orb spawns at the staff's local position plus a small forward offset, uses the caster's facing direction, and keeps a constant height. It does not use gravity.
- If no follow-up is taken, the cast holds for 0.5 s after active, then lowers the staff for 0.15 s and returns to idle.
- The 0.5 s follow-up window starts when the active phase ends. Space pressed during startup or active is buffered and starts the dash when active ends. Space during the window starts it immediately.
- Normal movement is allowed during the cast (the attack-root rule was removed), but the cast still owns Space as its backstep input: during startup/active/hold Space buffers/triggers the dash, and during lowering/dash it is ignored. Once the whole attack sequence has returned to idle, Space is a normal jump again. The dash phase itself still owns movement and facing.

## Timing and projectile

All values below are provisional unless the user specified them (0.5 s follow-up window, 3 m backward move, per-character dodge distances, 3 stamina per dodge, 6 max stamina, 1/s regeneration). The 0.70 m raise / 1.20 m orb height dates from the 0.10 height requirement; in 0.11 the orb hit rule is posture-based instead of vertical capsule overlap.

| Item | Value |
|---|---|
| Cast startup / active | 0.20 s / 0.10 s |
| Follow-up window | 0.50 s after active |
| Staff lower | 0.15 s |
| Staff raise / orb height | 0.70 m / 1.20 m |
| Backward dash | 3.00 m in 0.15 s (20 m/s before arena clamping) |
| Orb speed / radius / lifetime | 14 m/s / 0.12 m / 2.0 s |
| Orb damage / stun | 12 / 0.5 s |
| Character health / move speed / jump | 130 / 4.5 / 0.9 (health and speed inherited from the former red placeholder, provisional) |

### Backward dash (stage 2)

- Space is the stage-2 input, not LMB. If pressed during the follow-up window, the mage moves backward 3.0 m relative to the facing direction at that moment. The motion is host-authoritative and clamped to the arena bounds, so a dash against the boundary may move less than 3.0 m.
- The dash ignores movement input and locks facing for its 0.15 s. It clears crouch/leg-tuck. Jump and Shift inputs during the dash are ignored.
- Space during lowering or dash is ignored (the cast still owns it), and after the sequence returns to idle Space performs a normal jump. Normal movement is otherwise allowed during the cast.
- LMB is ignored while the cast, follow-up, lowering, or dash is in progress. A new cast can start after the sequence returns to idle.
- Casting is allowed while airborne and while crouched. An airborne cast uses the `airborne` caster posture regardless of the mage's own leg tuck. Normal movement, facing, and vertical jump physics continue during the cast.

### Orb hit and stun

- The orb is owned by its caster and can hit only the owner's opponent. The hit check requires horizontal overlap (target body radius 0.4 m plus projectile radius); it does not use the target's vertical capsule bounds.
- The caster posture is sampled when the orb launches; the target posture is sampled when the orb contacts the target. Target posture: crouched (grounded crouching), standing (grounded not crouching), airborne not tucked, airborne tucked. Caster posture: crouched (grounded crouching), standing (grounded not crouching), airborne (either own leg-tuck state).
- Posture hit table:

| Caster at launch | Crouched target | Standing target | Airborne, not tucked | Airborne, tucked |
|---|---|---|---|---|
| Crouched | hit | hit | hit | miss |
| Standing | miss | hit | hit | miss |
| Airborne (own tuck ignored) | miss | hit | hit | hit |

- A target can change posture while the orb is in flight; for example, a target crouching before impact makes a standing-cast orb miss. The standing/crouched launch origin remains 1.2 m; the posture rule is independent of that vertical geometry, so an airborne caster's high-launch orb can still hit a standing target.
- On hit the orb deals damage and applies its configured `on_hit` status. For the mage orb this is `stun` for 0.5 s.
- Stun cancels the target's current action (including a sword combo, staff cast, or dash), forces its stance to standing, and discards its jump/stance/attack/movement/facing input for the duration. All skill modules are unavailable. It does not itself move an airborne target to the ground; normal gravity continues.
- If the target is already stunned, a new stun refreshes the timer rather than extending it by stacking. Stun and knock-up timers can coexist; the target stays locked until both end.

### Reflection by Blue Warrior

- Blue Warrior's active air spin can return any projectile whose owner is not Blue Warrior when it enters the spin's reflection radius (see [blue-warrior.md](blue-warrior.md)).
- The orb keeps its damage, stun, launch posture, reverses velocity exactly, changes owner, and resets its lifetime. It can therefore hit and stun the mage; the target-posture row then applies to the mage using the original launch posture.

## Data

The package is [content/characters/red_mage/character.json](../content/characters/red_mage/character.json). Slot 1 points at module `mage_staff` with `"kind": "staff_cast"`.

Relevant `stats`: `max_health` 130, `height` 1.8, `move_speed` 4.5, `jump_height` 0.9, `max_stamina` 6, `stamina_regen` 1.0, `dodge_distance` 2.0. Dodge duration, invulnerability, and stamina cost are global mechanics.

Free-form `params` keys read by the combat code:

- `weapon`: box descriptor for the staff. `"pivot": "center"` centers the mesh on the pivot. `idle.position` is a local `[x, y, z]` staff-center position; for this package it is `[0.44, 0.5, 0.0]`. `idle.azimuth_degrees` / `elevation_degrees` give the vertical resting orientation (`90` elevation).
- `cast`: `startup`, `active`, `raise`, `lower_duration`, and `projectile`.
  - `projectile`: `speed`, `radius`, `damage`, `lifetime`, `color`, `emission_energy`, and `on_hit: {status, duration}`.
- `followup`: `window`, `dash_distance`, and `dash_duration`.

The orb's current height is derived from the staff's raised center (idle center y + `raise`) plus the player's world y (so an airborne cast launches higher in world space), so changing the weapon or raise height changes the launch height. The launch horizontal position is the staff's local x/z plus a 0.2 m forward offset, transformed by the caster's facing. The posture rule, not this height, decides hits.

Validation uses the v0.1 package envelope; the validator does not inspect these free-form `staff_cast` parameters.

## Test scenarios

The red tests run on the joining client. `--net-log` prints timestamped `STAFF ...`, `PROJECTILE ...`, and status lines.

```text
# Host
godot --headless --path . -- --host --port=7780 --net-log --auto-quit=5

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --test-red=orb --net-log --auto-quit=4.5
```

| Flag | What it drives |
|---|---|
| `--test-red=orb` | Standing caster: aims at the passive host and fires one orb. A standing host is hit and stunned; pair with host `--test-blue=crouch-orb` to verify a crouched target is missed. |
| `--test-red=orb-air` | Airborne caster (run with `--test-jump` or `--test-tuck`): casts after 0.15 s so the orb launches while airborne. |
| `--test-red=dash` | Casts, then presses jump during the 0.5 s window; the mage moves 3 m backward. |
| `--test-red=dash-buffer` | Presses jump during startup; the dash starts when active ends. |
| `--test-red=late-jump` | Presses jump after the full cast sequence has returned to idle; the mage performs a normal jump instead of a dash. |
| `--test-red=move-cast` | Holds movement input during the cast; the client position changes while the cast continues. |
| `--test-red=dodge` | Sends a dodge request over the RPC path; the host applies 2.0 m and the client's stamina updates. |
| `--test-red=air-cast` | Jumps, then casts in the air; the orb is fired and the test checks a standing target. |
| `--test-red=reflect-shot` | Aims and fires once for use with host `--test-blue=reflect`. |

Blue-side tests are listed in [blue-warrior.md](blue-warrior.md). Existing stance flags (`--test-crouch`, `--test-jump`, `--test-tuck`, `--test-tuck-cancel`) remain valid and can be combined with `--test-red=orb` / `orb-air` to select the caster posture. Host target-posture tests are `--test-blue=crouch-orb`, `jump-orb`, and `tuck-orb`.

## Current limits

- Capsule body with a box staff; no arm/hand animation, cast pose for the body, orb trail, or cast-specific SFX (generic hit VFX and a procedural hit sound exist).
- Stun/knock-up show an overhead countdown label, forced posture, and inaction; there is no further status HUD or unique status VFX yet.
- No local prediction for the client's own cast; animation comes from host snapshots.
- Orbs do not collide with other projectiles, walls, or terrain. They respect arena bounds, lifetime, horizontal target overlap, and the posture hit table; vertical height is not part of the hit check, so a high-launch orb can still hit a standing target. Crouched casts keep the 1.2 m raised-staff visual origin.
- Only one attack skill is wired; the guard module in the package is data only and its `stamina_cost` still uses the old 100-point scale.
- Dodge distance is per-character `stats.dodge_distance`; duration, invulnerability, and stamina cost are globals. There is no dedicated dodge or invulnerability VFX yet; stamina bars are in the HUD.
- Two-machine LAN testing with protocol `10` is still pending.
