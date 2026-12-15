# Blue Warrior sword prototype

Status: implemented on 2026-12-16 in game version `0.12.0` (protocol `11`). The host plays the blue `blue_warrior` package; the client plays the red [Red Mage](red-mage.md) package. Package version: `0.7.0`. Slots 1-3, the cross-guard, and the Wind passive are implemented on the grey-box player; the v2 model is integrated in a static base pose and formal skeletal animation is still pending.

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

## Slot 2 — returning short sword (Q)

- Pressing Q starts a 0.12 s throw, 5 s cooldown. At release the left-hand short sword is hidden and replaced by a flying projectile; the left hand stays empty until the sword returns.
- The projectile flies straight along the facing direction at 16 m/s for up to 8.5 m, spinning at 720 degrees/s. On an outgoing hit, at 8.5 m, or at the arena boundary it turns and homes back to Blue's current left-hand position at 20 m/s. Catching the sword starts a 0.15 s recovery and shows the short sword again.
- Hit checks use the projectile's 0.28 m radius and its 1.15 m height relative to Blue's feet, together with the target's current body bottom/top. Crouching or being high in the air can therefore avoid it. Each target can be hit at most once on the way out and once on the way back.
- To make both phases usable, an outgoing hit immediately performs the return-phase contact check before the blade travels home; a stationary target normally takes 14 + 8 damage with refreshed stun. The outgoing hit applies 0.35 s stun, the return hit 0.2 s.
- While the short sword is away, slots 1 and 3 are locked (the grey-box implementation enforces this through the single active action and the permanent off-hand lock). Movement, jumping, and dodge remain available; dodging does not recall the sword.
- A stun or knock-up on Blue immediately recalls the short sword, cancels the throw action, and prevents further hits. A normal guard deflects the blade and cancels the remaining return hit; a perfect guard also stuns/pushes Blue and sends the sword home.
- The off-hand sword is drawn as a separate procedural box (0.655 m) from the slot-2 `weapon_length`; the flight projectile is a spinning short-sword mesh.

## Slot 3 — cross guard (hold E)

- Hold E on the ground with no active slot action to enter the cross-guard. Starting costs 1 stamina. While held, the guard drains 0.6 stamina/s and normal stamina regeneration is suppressed (net drain is 0.6/s). At 0 stamina the guard breaks into 0.8 s stun. Holding E through a forced cancellation does not automatically re-enter until E is released.
- Front attacks are reduced to x0.25 and cannot apply stun or knock-up; back attacks are unaffected. Front is a 180-degree half-plane around Blue's facing direction. Guarding multiplies move speed by 0.6, allows turning, and prevents attacking, using slots 2/3, or jumping. It is ground-only. Releasing E or dodging cancels it.
- During the first 0.18 s after entering, a frontal hit is a perfect parry: no damage, no extra stamina cost, and the attacker is stunned for 0.5 s and pushed up to 0.6 m. Against projectiles the projectile is destroyed and its caster receives the same stun/push; Blue does not reflect it.
- The geometric guard indicator is a pair of translucent crossed bars in front of the character. The player status label shows `GUARDING`, `GUARD HIT`, or `PARRY!`.

## Passive — Wind momentum

- Landing a hit with a distinct source, or landing a perfect parry, grants one stack: ground stages 1-3, the aerial spin, the boomerang outgoing/return hits, and perfect parry each count separately. Each source can add only one stack per active window; repeat triggers refresh the 3 s duration. Maximum 3 stacks.
- Each stack gives +5% move speed and +5% skill-cooldown recovery (up to +15%). Slot 2's 5 s cooldown ticks faster; the grey-box test measures the bonus.
- Perfect parry works against melee and projectiles. Guard-blocked hits that still dealt damage count as hits for the source; fully parried attacks do not.

## Data

The package is [content/characters/blue_warrior/character.json](../content/characters/blue_warrior/character.json) (0.7.0). Slot 1 points at `warrior_sword` (`blade_combo`), slot 2 at `boomerang_blade` (`boomerang_blade`), slot 3 at `guard` (`guard`), and the passive is `wind_momentum` (`combo_momentum`).

Relevant `stats`: `max_health` 100, `height` 1.8, `move_speed` 5.5, `jump_height` 1.5, `max_stamina` 6, `stamina_regen` 1.0, `dodge_distance` 1.0. Dodge duration, invulnerability, and stamina cost are global mechanics.

The combat code reads these free-form `params` keys:

- `weapon`: procedural box descriptor (`shape`, `length`, `width`, `thickness`, `color`, `metallic`, `roughness`, `grip`).
  - `attack_grip_radius`: distance of the grip from the rotation center while swinging.
  - `idle.azimuth_degrees`, `idle.elevation_degrees`: resting pose at the right side.
- `combo_window`: seconds the end pose is held while waiting for input (the user-facing 0.5 s window).
- `sheathe_duration`: seconds used to return from the end pose to idle.
- `stages`: array of ground stages. Each stage has `startup`, `active`, `damage`, `range`, `hit_arc_degrees`, `start`, and `end`. An optional `on_hit: {status, duration}` applies a status to a living target (Ground 3 uses `knockup`, `0.5`). An optional `forward_lunge` number moves the attacker forward during that stage's active window (Ground 1 uses `1.0` m).
- `aerial`: air-spin parameters (`startup`, `active`, `recovery`, `damage`, `range`, `hit_arc_degrees`, `start`, `spin_degrees`, and `reflect_radius`).
- Slot 2: `weapon_length` (visual short-sword length), `startup`, `recovery`, and `projectile` (`speed`, `return_speed`, `max_distance`, `height`, `radius`, `spin_degrees_per_second`, `damage`, `on_hit`, `return_damage`, `return_on_hit`), plus `lock_slots_while_away`. The current grey-box throw is left-handed; the unused `hand` field documents the intended hand for future rigs.
- Guard: `damage_multiplier`, `stamina_cost`, `hold_drain_per_second`, `move_speed_multiplier`, `parry_window`, `parry_stun`, and `parry_knockback_distance`. The engine enforces the front check, stamina drain/break, and the off-hand lock.
- Passive: `max_stacks`, `stack_duration`, `move_speed_bonus_per_stack`, and `cooldown_rate_bonus_per_stack`.

`start` and `end` objects contain `azimuth_degrees` and `elevation_degrees`. Another character using the same implemented kinds can be added with different numbers or box descriptors without changing game code.

Character package validation still uses the v0.1 envelope:

```text
python tools/validate_characters.py
```

The validator checks the package envelope, not the free-form blade parameters.

## Network behavior

Snapshots include per-player position/facing, health, stamina, score, stance, `attack_anim` (`action`, `stage`, `phase`, `elapsed`, `duration`), status timers, and the active projectile list. Each projectile now carries a `kind` (`orb` / `boomerang`) and an `empowered` flag. A second 20 Hz packet (`_apply_skill_state`) carries per-player `skill_anim` for slot 2, `cooldown2`, `weapon_away`, guard state/timers, and passive stacks/timer. The client knows the module kinds from its own character data and derives the grey-box poses locally. Q requests are reliable RPCs; the guard's held state rides in each input packet. Dodge direction is a reliable RPC. The current handshake protocol is `11` (game `0.12.0`). Hit feedback adds no fields of its own; clients infer damage from health decreases, and the guard timers drive the shield/status feedback. The base snapshot layout dates from protocol `7` (stamina in protocol `10`; slots 2-3 state in protocol `11`).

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
| `--test-blue=boomerang` | Q throw at the idle client: outgoing 14 + return 8, two Wind stacks, a rejected slot-1 request while the sword is away. Run the client with `--test-crouch` to verify the height check dodges both hits. |
| `--test-blue=guard-orb` | Hold guard early; pair with client `--test-red=orb` for a normal 3-damage block with no stun. |
| `--test-blue=guard-parry` | Detects the incoming orb and enters guard at the last moment; pair with client `--test-red=orb` for no damage, a 0.5 s caster stun, 0.6 m push, and a Wind stack. |
| `--test-blue=guard-back` | Faces away from the incoming orb and holds guard; pair with client `--test-red=orb` to verify back hits are not guarded. |
| `--test-blue=guard-break` | Sets stamina to 1.5, holds guard, and waits for the 0.8 s break at zero stamina. |
| `--test-blue=reflect-guard` | Waits for the client's delayed guard, then spawns a test orb owned by Blue aimed at the moon-mirror guard. Pair with `--test-red=guard-late`; the red guard reflects it and Blue takes the orb back. |
| `--test-blue=wind-speed` | After a two-hit boomerang, measures the Wind move-speed and cooldown tick bonus. |
| `--test-blue=close` | Walks into close range and waits; pair with client `--test-red=sweep` for the 18-damage sweep, stun, and 1.5 m knockback. |

`--auto-duel` also drives the blue combo through actual hits, rounds, and rematch. The earlier stance tests (`--test-jump`, `--test-tuck`, `--test-tuck-cancel`, `--test-crouch`) remain valid.

## Current limits

- The v2 rigged model is displayed with hand-mounted long/short swords, hip-mounted scaled scabbards, curled-finger grip pose, and separate guard bars. It uses a static base pose for now; there is no arm/hand/body skeletal animation clip yet. There is no sword trail and no character-specific audio yet (generic hit VFX and a procedural hit sound exist).
- Slots 1-3, the guard, and the Wind passive are wired on the grey-box player. The v2 formal model is wired through `visuals` and displayed in game; skeletal animations are still pending. The two-machine LAN test also remains pending. Guarding suppresses normal stamina regeneration and applies the data hold drain as a net drain; the startup costs 1 stamina.
- No vertical sword-mesh trace; melee uses a flat sector plus vertical body-overlap. The air spin can therefore pass over a crouched target. Statuses show a countdown label above the target and the control lock; there is no further status HUD or unique status VFX yet.
- Knock-up and stun are full control locks (including movement and facing), matching "stop the current action and disable all modules".
- There is no player-vs-player collision; the 1 m first-stage lunge can overlap or pass through the opponent.
- Dodge distance is the per-character `stats.dodge_distance` (Blue 1.0 m); duration, invulnerability, and stamina cost are globals. There is no dedicated dodge animation or invulnerability VFX yet. Stamina bars are in the HUD.
- Two-machine LAN testing with protocol `11` / game `0.12.0` is still pending.
