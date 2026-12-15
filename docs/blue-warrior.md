# Blue Warrior sword prototype

Status: implemented on 2026-12-16 in game version `0.11.0` (protocol `10`). The host plays the blue `blue_warrior` package; the client plays the red [Red Mage](red-mage.md) package. Package version: `0.5.0`.

## Moveset

Conventions used by the data:

- Azimuth `0` points forward; positive azimuth is the character's right; elevation `0` is horizontal and positive elevation is up.
- Ground stages rotate around the standing character midpoint (`0.9` m for a `1.8` m character). The grip sits `attack_grip_radius` (`0.42` m) from that center and the `0.7` m blade extends outward.
- The blade is a single procedural box. There is no arm, hand, or body animation yet.

The table shows elevations in degrees with the azimuth in parentheses where it changes.

| Move | Swing | Startup | Active | Damage | Range | Hit arc | After the swing |
|---|---|---|---|---|---|---|---|
| Ground 1 | right-low (`-35`, `+60`) → left-high (`+35`, `-60`) | 0.06 s | 0.16 s | 10 | 2.00 m | 120° | 0.5 s hold, then sheathe |
| Ground 2 | right-high (`+35`, `+60`) → left-low (`-35`, `-60`) | 0.06 s | 0.16 s | 10 | 2.00 m | 120° | 0.5 s hold, then sheathe |
| Ground 3 | forward-low (`-30`, `0`) → up (`+70`, `0`) | 0.07 s | 0.20 s | 16 | 2.05 m | 100° | sheathe |
| Aerial spin | 360° around the character at `+10` elevation | 0.06 s | 0.36 s | 14 | 2.10 m | 360° | 0.16 s recovery |

Ground 1 blends from the idle pose into its start pose during startup and performs a 1.0 m forward lunge during its active window. Ground 2 and Ground 3 snap ("teleport") to their start pose. The sheathe animation takes `0.15` s and blends back to the right-hand idle pose.

Ground 3 applies a 0.5 s knock-up status on hit. The air spin reflects projectiles it touches, including the Red Mage's orb. Both are described below.

### Combo and air rules

- Grounded LMB starts Ground 1. LMB during startup or active buffers the next stage; that stage starts immediately when the current active window ends.
- If there is no buffered input, Ground 1 and Ground 2 enter a `0.5` s hold at the end pose. LMB during the hold advances immediately. If the hold expires, the sword sheathes.
- Ground 3 has no hold: it sheathes as soon as its active window ends.
- LMB while airborne is rejected unless the character is tucked. With a tucked airborne character it starts the air spin instead.
- For Blue, attacks no longer block normal movement or new jumps; the attack continues while moving or jumping. Blue can therefore jump during a ground combo. Facing and Shift stance input remain available, except during dash/status locks. The combo still cannot be jump-cancelled.
- The first stage's `forward_lunge` value drives the lunge. Its direction is captured when active begins and the movement is clamped to arena bounds. It is forced movement during the attack, separate from normal movement input.
- An in-progress jump is not interrupted: vertical jump physics continues for the airborne spin, and ordinary horizontal movement is now allowed during the spin. Crouched ground attacks are still allowed. The swing plane remains at the standing midpoint so the sword does not clip into the ground.
- Practice swings work while hosting alone; a target is not required to start the animation.
- The air spin continues to completion even if the character lands during it. When its recovery completes, crouch and tuck are cleared, so Blue is standing after the spin. Tucking and landing without a spin still switches to crouch.

Each stage/action can hit once per opponent. Hit detection is the host-authoritative range + facing-arc check plus a vertical overlap check between the two characters' current body bounds; it still does not trace the sword mesh. The vertical check lets a crouched target pass under the airborne spin. Hit arc, range, damage, and timings above are provisional balance values.

### Status and projectile reflection

- A successful Ground 3 hit applies the stage's `on_hit` entry: `knockup` for 0.5 s. The target's current attack or dash is cancelled and its weapon returns to idle. Its stance is forced to standing and it cannot jump, toggle stance, attack, cast, dash, spin, move, or turn until the state ends; its inputs are discarded. The launch is an airborne arc lasting 0.5 s, and it lands standing. A repeated knock-up restarts the arc from the target's current height.
- During the air spin's active phase, any projectile whose owner is not Blue Warrior and whose center is within `aerial.reflect_radius` plus the projectile radius of Blue Warrior's standing midpoint is reflected. All such projectiles are reflected in that frame. Velocity is reversed exactly, ownership switches to Blue Warrior, and projectile age is reset. The reflected projectile keeps its damage and on-hit effect, so a reflected mage orb can stun the mage.
- Reflection is a capture radius around the spinning character rather than a ray trace of the blade mesh. The launch direction is reversed 180° ("back where it came from").
- A character can still be damaged while stunned or knocked up. The stun and knock-up timers coexist, and the target stays locked until both end.

## Data

The package is [content/characters/blue_warrior/character.json](../content/characters/blue_warrior/character.json). Slot 1 points at module `warrior_sword` with `"kind": "blade_combo"`.

Relevant `stats`: `max_health` 100, `height` 1.8, `move_speed` 5.5, `jump_height` 1.5, `max_stamina` 6, `stamina_regen` 1.0, `dodge_distance` 1.0. Dodge duration, invulnerability, and stamina cost are global mechanics.

The combat code reads these free-form `params` keys:

- `weapon`: procedural box descriptor (`shape`, `length`, `width`, `thickness`, `color`, `metallic`, `roughness`, `grip`).
  - `attack_grip_radius`: distance of the grip from the rotation center while swinging.
  - `idle.azimuth_degrees`, `idle.elevation_degrees`: resting pose at the right side.
- `combo_window`: seconds the end pose is held while waiting for input (the user-facing 0.5 s window).
- `sheathe_duration`: seconds used to return from the end pose to idle.
- `stages`: array of ground stages. Each stage has `startup`, `active`, `damage`, `range`, `hit_arc_degrees`, `start`, and `end`. An optional `on_hit: {status, duration}` applies a status to a living target (Ground 3 uses `knockup`, `0.5`). An optional `forward_lunge` number moves the attacker forward during that stage's active window (Ground 1 uses `1.0` m).
- `aerial`: air-spin parameters (`startup`, `active`, `recovery`, `damage`, `range`, `hit_arc_degrees`, `start`, `spin_degrees`, and `reflect_radius`).

`start` and `end` objects contain `azimuth_degrees` and `elevation_degrees`. Another character using the same `blade_combo` kind can be added with different numbers or a different box sword without changing game code.

Character package validation still uses the v0.1 envelope:

```text
python tools/validate_characters.py
```

The validator checks the package envelope, not the free-form blade parameters.

## Network behavior

Snapshots include an `attack_anim` object for each player: `action`, `stage`, `phase`, `elapsed`, and `duration`. The client knows the module kind from its local character data and plays the blade animation locally from that state, so phase changes are not tied to the 20 Hz packet rate for smoothness. Snapshots also carry per-player `stamina`, `stun_timer` / `knockup_timer` values, and the active projectile list. Dodge requests travel over a reliable RPC with the held direction. The current handshake protocol is `10` (game `0.11.0`); hit feedback adds no fields of its own, and clients infer damage from health decreases in consecutive snapshots. The current snapshot layout dates from protocol `7`, with stamina added in protocol `10`.

## Test scenarios

These flags are for the host. A client must join before a `--test-blue` scenario starts. `--net-log` prints `BLADE ...` transition logs with timestamps.

```text
# Host
godot --headless --path . -- --host --port=7780 --test-blue=combo --net-log --auto-quit=5

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-quit=4.5
```

| Scenario | What it drives |
|---|---|
| `--test-blue=combo` | Three chained ground stages, then sheathe. |
| `--test-blue=timeout` | One stage, a 0.5 s hold, then automatic sheathe. |
| `--test-blue=air-block` | Jump and click without tucking; no attack may start. |
| `--test-blue=air-spin` | Jump, tuck, click; one air spin. The final summary should show `crouch=false tuck=false ground=true`. |
| `--test-blue=jump-attack` | Jump during a held ground combo; the jump starts and the attack continues. |
| `--test-blue=lunge` | One first-stage attack; check the final position (1 m forward). |
| `--test-blue=move-attack` | Hold movement input during the hold; movement delta is non-zero while the attack continues. |
| `--test-blue=knockup` | Blue moves into range, lands the three-hit combo on the mage, and injects remote attack/jump/stance inputs during the knock-up to show they are ignored. |
| `--test-blue=spin-range` | Move into range, jump, tuck, and spin. A standing client takes 14; a client run with `--test-crouch` avoids the spin. |
| `--test-blue=crouch-orb` | Crouch and wait; pair with client `--test-red=orb` to verify a standing-cast orb misses a crouched target. |
| `--test-blue=jump-orb` | Jump and wait airborne untucked; pair with `--test-red=orb` / `orb-air` for target-posture tests. |
| `--test-blue=tuck-orb` | Jump and tuck, then wait; pair with `--test-red=orb` / `orb-air`. |
| `--test-blue=dodge` | Two host dodges plus a blocked third; Blue's distance is 1.0 m; logs movement, stamina, and regeneration. |
| `--test-blue=dodge-orb` | Dodge through a client orb; pair with `--test-red=orb` and check health stays 100. |
| `--test-blue=reflect` | Blue jumps, tucks, and spins while a paired client fires an orb. Run the client with `--test-red=reflect-shot`. |

`--auto-duel` also drives the blue combo through actual hits, rounds, and rematch. The earlier stance tests (`--test-jump`, `--test-tuck`, `--test-tuck-cancel`, `--test-crouch`) remain valid.

## Current limits

- Capsule body, floating box sword, no arm/hand/body animation, no sword trail or weapon-specific VFX/SFX (generic hit VFX and a procedural hit sound exist).
- Only slot 1 is wired. The guard module in the package is data only; its `stamina_cost` still uses the old 100-point scale and must be retuned when guard is implemented.
- No vertical sword-mesh trace; melee uses a flat sector plus vertical body-overlap. The air spin can therefore pass over a crouched target. Statuses show a countdown label above the target and the control lock; there is no further status HUD or unique status VFX yet.
- Knock-up and stun are full control locks (including movement and facing), matching "stop the current action and disable all modules".
- There is no player-vs-player collision; the 1 m first-stage lunge can overlap or pass through the opponent.
- Dodge distance is the per-character `stats.dodge_distance` (Blue 1.0 m); duration, invulnerability, and stamina cost are globals. There is no dedicated dodge animation or invulnerability VFX yet. Stamina bars are in the HUD.
- Two-machine LAN testing with protocol `10` is still pending.
