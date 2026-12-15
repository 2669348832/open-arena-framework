# Red Mage staff prototype

Status: implemented on 2026-12-16 in game version `0.10.0` (protocol `10`). The client plays the red `red_mage` package. The host is [Blue Warrior](blue-warrior.md). Package version: `0.3.0`.

## Weapon and cast

- The staff is a 1.0 m box held vertically at the character's right side, with its bottom on the ground. Its pivot is at the staff center, so the package's idle position `[0.44, 0.5, 0.0]` puts the bottom at `y = 0`.
- LMB on the ground starts a staff cast. During startup the staff rises by 0.7 m. When active begins, one orb is launched from the raised staff's midpoint at 1.2 m. The staff stays raised through the follow-up window. The 1.2 m orb still hits a standing Blue but passes over a crouched Blue (crouch top 0.9 m).
- The orb spawns at the staff's local position plus a small forward offset, uses the caster's facing direction, and keeps a constant height. It does not use gravity.
- If no follow-up is taken, the cast holds for 0.5 s after active, then lowers the staff for 0.15 s and returns to idle.
- The 0.5 s follow-up window starts when the active phase ends. Space pressed during startup or active is buffered and starts the dash when active ends. Space during the window starts it immediately.
- Normal movement is allowed during the cast (the attack-root rule was removed), but the cast still owns Space as its backstep input: during startup/active/hold Space buffers/triggers the dash, and during lowering/dash it is ignored. Once the whole attack sequence has returned to idle, Space is a normal jump again. The dash phase itself still owns movement and facing.

## Timing and projectile

All values below are provisional unless the user specified them (0.5 s follow-up window, 3 m backward move, 0.5 m dodge, 3 stamina per dodge, 6 max stamina, 1/s regeneration). The 0.70 m raise / 1.20 m orb height was chosen for the 0.10 crouch-dodge requirement.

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
- Casting is blocked while airborne, matching the default normal-attack rule. Crouched casts are allowed.

### Orb hit and stun

- The orb is owned by its caster. It collides with the owner's opponent only. Projectile-vs-body collision uses a sphere against the target's current capsule bounds (radius 0.4 m).
- The 1.20 m origin clears a crouched Blue's vertical capsule (top 0.9 m) but still intersects a standing Blue; crouching is therefore a real dodge for this projectile.
- On hit the orb deals damage and applies its configured `on_hit` status. For the mage orb this is `stun` for 0.5 s.
- Stun cancels the target's current action (including a sword combo, staff cast, or dash), forces its stance to standing, and discards its jump/stance/attack/movement/facing input for the duration. All skill modules are unavailable. It does not itself move an airborne target to the ground; normal gravity continues.
- If the target is already stunned, a new stun refreshes the timer rather than extending it by stacking. Stun and knock-up timers can coexist; the target stays locked until both end.

### Reflection by Blue Warrior

- Blue Warrior's active air spin can return any projectile whose owner is not Blue Warrior when it enters the spin's reflection radius (see [blue-warrior.md](blue-warrior.md)).
- The orb keeps its damage and stun, reverses velocity exactly, changes owner, and resets its lifetime. It can therefore hit and stun the mage.

## Data

The package is [content/characters/red_mage/character.json](../content/characters/red_mage/character.json). Slot 1 points at module `mage_staff` with `"kind": "staff_cast"`.

Relevant `stats`: `max_health` 130, `height` 1.8, `move_speed` 4.5, `jump_height` 0.9, `max_stamina` 6, `stamina_regen` 1.0. Dodge distance, duration, and stamina cost are global mechanics.

Free-form `params` keys read by the combat code:

- `weapon`: box descriptor for the staff. `"pivot": "center"` centers the mesh on the pivot. `idle.position` is a local `[x, y, z]` staff-center position; for this package it is `[0.44, 0.5, 0.0]`. `idle.azimuth_degrees` / `elevation_degrees` give the vertical resting orientation (`90` elevation).
- `cast`: `startup`, `active`, `raise`, `lower_duration`, and `projectile`.
  - `projectile`: `speed`, `radius`, `damage`, `lifetime`, `color`, `emission_energy`, and `on_hit: {status, duration}`.
- `followup`: `window`, `dash_distance`, and `dash_duration`.

The orb's current height is derived from the staff's raised center (idle center y + `raise`), so changing the weapon or raise height changes the launch height. The launch horizontal position is the staff's local x/z plus a 0.2 m forward offset, transformed by the caster's facing.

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
| `--test-red=orb` | Aims at the passive host and fires one orb; a standing host is hit and stunned. Pair with host `--test-blue=crouch-orb` to verify the 1.2 m orb passes over a crouched host. |
| `--test-red=dash` | Casts, then presses jump during the 0.5 s window; the mage moves 3 m backward. |
| `--test-red=dash-buffer` | Presses jump during startup; the dash starts when active ends. |
| `--test-red=late-jump` | Presses jump after the full cast sequence has returned to idle; the mage performs a normal jump instead of a dash. |
| `--test-red=move-cast` | Holds movement input during the cast; the client position changes while the cast continues. |
| `--test-red=dodge` | Sends a dodge request over the RPC path; the host applies 0.5 m and the client's stamina updates. |
| `--test-red=air-cast` | Jumps and tries to cast in the air; the cast is rejected. |
| `--test-red=reflect-shot` | Aims and fires once for use with host `--test-blue=reflect`. |

Blue-side tests are listed in [blue-warrior.md](blue-warrior.md). Existing stance flags remain valid.

## Current limits

- Capsule body with a box staff; no arm/hand animation, cast pose for the body, orb trail, or cast-specific SFX (generic hit VFX and a procedural hit sound exist).
- Stun/knock-up show an overhead countdown label, forced posture, and inaction; there is no further status HUD or unique status VFX yet.
- No local prediction for the client's own cast; animation comes from host snapshots.
- Orbs do not collide with other projectiles, walls, or terrain. They only respect arena bounds, lifetime, and opponent capsules.
- Only one attack skill is wired; the guard module in the package is data only and its `stamina_cost` still uses the old 100-point scale.
- Dodge/stamina are global mechanics with no dedicated dodge or invulnerability VFX yet; stamina bars are in the HUD.
- Two-machine LAN testing with protocol `10` is still pending.
