# Grey-box combat spike

Status: implemented with third-person camera, jump, toggle tuck/crouch, Blue Warrior's sword combo/air spin/returning short sword/cross-guard/Wind passive, Red Mage's staff cast/orb/air-cast/backstep/crescent sweep/moon-mirror guard/Moonlight charge, posture-based orb hit rules, dodge/stamina, and combat feedback. The old attack-root rule is gone: attacks no longer stop ordinary movement, and Blue can jump during attacks. Status effects (stun, knock-up), the blue 1 m first-stage lunge, the 3 m mage backstep, projectile reflection, vertical melee overlap checks, and hit feedback are in. Current build: game 0.12.0, protocol 11. Loopback tests pass; a two-machine LAN combat test with protocol `11` is still needed.

## What works

- Two character packages are loaded through [game/character_data.gd](../game/character_data.gd):
  - Host: `blue_warrior` (blue sword fighter; HP 100, move speed 5.5).
  - Client: `red_mage` (red staff mage; HP 130, move speed 4.5; stats inherited from the former red placeholder and still provisional).
- Both characters have stamina: max 6, regeneration 1/s; dodging costs 3. Dodge distance is now per-character data: Blue 1.0 m, Red 2.0 m. Blue's jump height is 1.5 m, Red's is 0.9 m. Red may cast while airborne; the orb's hit eligibility is posture-based (see below) rather than a 3D capsule overlap.
- Slot-1 attacks come from character data:
  - Blue: `warrior_sword`, kind `blade_combo` (three ground stages plus an air spin; strike damage 10 / 10 / 16, spin 14; timings in [blue-warrior.md](blue-warrior.md)).
  - Red: `mage_staff`, kind `staff_cast` (a cast that fires an orb, plus a jump-key backward dash follow-up; details in [red-mage.md](red-mage.md)).
- Slots 2-3 and passives are also wired from character data:
  - Blue: `boomerang_blade` (Q returning left-hand short sword; two-phase damage 14/8, 5 s cooldown, slots 1/3 locked while away), `guard` (hold E cross-guard; front damage x0.25, 1 stamina start, 0.6/s hold drain net, 0.8 s break, 0.18 s perfect parry), and `wind_momentum` (up to 3 stacks, 3 s, +5% move/cooldown recovery per stack).
  - Red: `staff_sweep` (Q 150° / 2.3 m crescent; 18 damage, 0.4 s stun, 1.5 m knockback, 4 s cooldown), `guard` (hold E moon-mirror; front damage x0.2, stamina drain 0.5/s net, 0.2 s parry, reflects staff orbs), and `moonlight_charge` (a completed backdash charges the next orb for 4 s: x1.3 damage, +0.2 s stun).
- Guard rules: only frontal attacks while facing the source are affected; guarding blocks stun/knock-up, reduces move speed (Blue x0.6 / Red x0.55), prevents attacks/skills/jumps, and cannot start in the air. Releasing E or dodging cancels it. A perfect parry negates damage and punishes melee attackers with stun and push; blue destroys a parried orb and punishes its caster, while red reflects the orb and preserves its damage/stun/launch posture. Full details are in [movesets.md](movesets.md).
- Host-authoritative attack timing. Blue uses phase timing with startup → active → hold/sheathe/recovery; the mage uses cast startup → active → hold/lower, plus a dash phase.
- Attack mobility: attacks no longer block ordinary movement or Blue's new jumps; the attack keeps running. Blue can jump during a ground combo. The mage's cast still owns Space as its backstep input until the whole sequence returns to idle, so he does not get a normal jump during that sequence. Forced attack movement (Blue's lunge and the mage's backstep) and dodge still own movement when active.
- Hit detection checks range, facing arc, and vertical body overlap on the host for melee; projectiles check horizontal reach and a posture table for the caster at launch and the target at contact. The melee vertical check lets crouched targets pass under the airborne spin while standing targets are still hit. Blue uses per-stage `damage`, `range`, and `hit_arc_degrees`; the spin uses a 360° arc.
- Health bars, stamina bars, scores, round number, and round result are in the HUD.
- First to two rounds wins. Health and positions reset between rounds.
- `R` requests a rematch after match end; the host performs the reset.
- Client movement and facing are interpolated from host snapshots. Attack phase state, stamina, status timers, projectile kind/empowered state, and projectiles ride in the main snapshot; a second 20 Hz `_apply_skill_state` packet carries slot-2 animation, guard state/timers, cooldown, off-hand lock, and passive state. Clients animate weapons locally and extrapolate projectile visuals between updates.
- Combat feedback: landed hits trigger a victim flash/recoil, impact VFX and a procedural SFX, a short hit-stop, and camera shake. Stun and knock-up targets show a colored countdown label above the head. Details are below.
- Third-person camera follows the controlled character. Mouse movement rotates yaw/pitch; character facing and attack direction follow camera yaw.
- `WASD` is camera-relative.
- `LMB` attacks. `SPACE` normally jumps (Blue 1.5 m, Red 0.9 m from data). For the mage, the whole cast sequence owns `SPACE` as its backstep input until it returns to idle.
- `Q` uses slot 2; hold `E` guards while eligible. Blue's Q locks slots 1/3 until the thrown short sword returns; Red's E guard reflects orbs only on a perfect parry.
- `RMB` dodges in the direction of the held WASD keys (backward if no direction is held). Blue dodges 1.0 m and Red dodges 2.0 m over 0.2 s; the dodge is invincible for the duration and consumes 3 stamina. It cancels the current attack; with less than 3 stamina nothing happens.
- `SHIFT` is a toggle, not a hold:
  - Grounded: toggles crouch. Upper bound drops by half (0.90); movement speed becomes 2/3.
  - Airborne: toggles leg tuck. Lower bound rises by one-third (0.60); the upper bound stays at 1.80. Press again in the air to cancel.
  - Jumping does not automatically tuck. If tuck is still active at landing it becomes crouch; otherwise landing returns to standing.
  - Jumping from a crouch clears crouch.
- Jump, crouch, and tuck state are host-authoritative and replicated in snapshots.
- `ESC` toggles mouse capture so the player can click **Leave**.

### Blue Warrior sword specifics

- While idle, the 0.7 m box sword hangs at the character's right side, angled slightly down.
- Ground LMB starts a three-stage combo:
  1. lower-right to upper-left, 120° around the character;
  2. snap to upper-right, then to lower-left, 120°;
  3. snap to a low forward position (30° below horizontal), then sweep up 100°.
- Stage 1 performs a forced 1.0 m forward lunge during its active window. Its direction is captured at active start and the end point is clamped to the arena. The sword animation remains the 120° Ground-1 swing; there is no player-vs-player collision, so the lunge can overlap or pass through a target.
- Ground stages 1 and 2 end at their final pose and wait 0.5 s. LMB in that window (or buffered during startup/active) chains the next stage; otherwise the sword holds its end pose for up to 0.5 s and sheathes over 0.15 s. Stage 3 sheathes immediately after its active window.
- Stage 3 applies a 0.5 s **knock-up** status on hit: the target's current action is cancelled, its stance is forced to standing, all modules and control (movement, facing, jump, stance, attack) are disabled, and it is launched airborne for 0.5 s. It lands standing. Re-hitting refreshes the arc.
- Normal ground attacks cannot start while airborne. A click while airborne and tucked starts the 360° air spin instead. Jumping is now allowed during a ground attack: the jump starts and the attack continues; the combo still cannot be jump-cancelled. Blue's jump height is 1.5 m.
- The air spin's active phase reflects any projectile it touches whose owner is not Blue Warrior. Velocity is reversed exactly, ownership switches to Blue Warrior, and its age is reset. This includes the Red Mage's orb; a reflected orb can stun the mage. The detection is a capture sphere around the spinning character (`reflect_radius` plus the projectile radius), not a blade ray trace.
- The air spin ends with Blue standing: when its recovery completes, crouch and tuck are cleared, so a landing after the spin is standing even if the jump touched down during the spin. Tucking and landing without a spin still becomes crouch.
- The air spin hit check compares vertical body bounds. At the 1.5 m jump apex Blue's tucked body is above a crouched mage's head, so a standing mage takes 14 damage while a crouched mage is missed. A longer jump keeps this true through the active window (verified 3/3 times).
- Practice swings are allowed while hosting alone; hit checks simply have no target. Attacks remain disabled after a round or match ends.
- Crouched attacks remain enabled; the swing plane stays at the standing midpoint so the sword does not clip through the ground. The melee hit arc is a flat facing sector, and vertical reach comes from the body-overlap check rather than the sword's exact vertical angle.
- Full data shape, tuning values, and test scenarios are in [blue-warrior.md](blue-warrior.md).

### Red Mage specifics

- The 1.0 m staff box is vertical at the right side, with its bottom resting on the ground while idle.
- Ground or airborne LMB starts a cast: the staff rises 0.7 m during startup; when active begins, an orb launches from the raised staff's midpoint (1.2 m above the character root, plus elevation if airborne) toward the facing direction. The staff stays raised through the follow-up window.
- After active, there is a 0.5 s follow-up window. Pressing jump in that window performs a 3.0 m backward dash over 0.15 s (20 m/s before arena clamping). Jump pressed during startup/active is buffered and starts the dash when active ends.
- If no backstep is taken, the staff lowers over 0.15 s and the cast ends. Ordinary movement is now allowed during startup/active/hold/lower. Space belongs to the backstep for the whole sequence: during startup/active it buffers, during the window it triggers the dash, and during lowering or the dash it is ignored. Only after the sequence returns to idle does Space perform a normal jump. LMB is ignored until the sequence returns to idle.
- Casting is allowed while airborne and while crouched. The mage's own leg tuck does not change the orb's posture rule. The dash clears crouch/tuck and locks movement/facing and jump/stance input for its duration.
- On hit, the orb deals damage and applies a 0.5 s **stun** status: the target's current action is cancelled, its stance is forced to standing, and all modules/control (movement, facing, jump, stance, attack) are disabled for the duration. It does not force an airborne target to the ground. A new stun refreshes the timer.
- Stun and knock-up timers can coexist; a target stays locked until both end.
- Details and data are in [red-mage.md](red-mage.md).

### Orb posture hit rule

The orb hit check is posture-gated, not a vertical capsule overlap. The caster's posture is sampled when the orb launches; the target's posture is sampled when the orb reaches it, so the target can change stance during flight.

| Caster at launch | Crouched target | Standing target | Airborne, not tucked | Airborne, tucked |
|---|---|---|---|---|
| Crouched | hit | hit | hit | miss |
| Standing | miss | hit | hit | miss |
| Airborne (own tuck ignored) | miss | hit | hit | hit |

- Caster posture: `crouched` means grounded and crouching; `standing` means grounded and not crouching; `airborne` means off the ground (the mage's own leg tuck is ignored).
- Target posture: grounded crouching, grounded standing, airborne without leg tuck, or airborne with leg tuck.
- Combinations not listed as hits are misses. In particular, a crouched target is only hit by a crouch-cast orb, and a tucked airborne target is only hit by an air-cast orb.
- The check still requires horizontal overlap with the target (body radius 0.4 m plus projectile radius). Target body-bottom/top vertical geometry is not used for orbs. This is why an airborne mage's high-launch orb can still hit a standing target.
- The standing/crouching origin height remains the raised staff midpoint (1.2 m above the character root); the visual launch position and the posture rule are separate. Crouched casts do not lower the staff pivot.
- A reflected orb keeps the launch posture of the original shot.
- Dodge invincibility still overrides the table: while the target is dodging, no orb hit is registered and the projectile passes through.
- The mage may cast while airborne; a cast started in the air continues normally after landing.

### Dodge and stamina

- Both characters have max stamina 6 and stamina regeneration 1/s, read from `stats.max_stamina` and `stats.stamina_regen`. Dodge distance comes from `stats.dodge_distance` (Blue 1.0 m, Red 2.0 m). Stamina starts full, regenerates continuously while alive, and resets every round.
- `RMB` starts a dodge if the character is alive, not stunned or knocked up, not already dodging, and has at least 3 stamina. The 3-point cost is charged immediately.
- The dodge direction is the held WASD world direction at input time; with no direction held it defaults to backward relative to current facing. The client sends that direction in a reliable dodge request.
- The dodge moves the character's configured distance (Blue 1.0 m, Red 2.0 m) over 0.2 s, linearly and clamped to the arena. It is a horizontal displacement; an airborne character keeps normal vertical physics. If less than 3 stamina remains, the dodge is rejected.
- Invincibility: while the dodge timer is active, incoming melee hits and projectiles are ignored and status application is blocked; projectiles pass through rather than being consumed. The host owns this timer.
- A dodge cancels the current attack or cast (including a dash follow-up), then locks normal movement, new jumps, stance toggles, attacks, and further dodges for its 0.2 s. Facing can keep following camera yaw. It can be started in the air.
- The client sends dodge requests over a reliable RPC; the host owns the cost, movement, and invulnerability, and clients receive position and stamina in snapshots.
- HUD: each character has a stamina label and bar below their health bar. No dedicated dodge animation or VFX exists yet.

### Combat feedback

- Every landed hit is presented independently on both machines. The host triggers feedback directly from its melee and projectile hit paths; the client infers hits from health decreases in consecutive snapshots. Hit feedback itself adds no field or RPC; protocol 10 added the stamina snapshot field and dodge request RPC, and protocol 11 adds the skill-state packet and the held guard input field.
- Victim feedback: the character flashes white for 0.14 s and recoils 0.16 m / tilts 6° away from the impact over 0.2 s. An additive expanding flash, emissive particle sparks, and a brief point light appear at body height. A short impact sound plays from a three-voice pool; the audio is synthesized at runtime and no audio file is shipped.
- Camera feedback: the local player's camera receives a light 0.20 s shake when that player lands a hit and a stronger shake when that player takes one.
- Hit-stop: the host freezes authoritative simulation for 0.06 s after a hit while continuing to broadcast snapshots. A client freezes position interpolation, attack animation, and projectile extrapolation for 0.06 s when its damage detection triggers. Both sides use a local timer, so start times can differ by snapshot latency.
- Status prompts: stun and knock-up display a colored billboard label above the target with the remaining time; both active statuses use separate lines. The same label also shows `GUARDING`, `GUARD HIT`, and `PARRY!` for guard state. The label hides when the timers end.
- Round changes, rematch, leave, and round resets clear transient hit effects, feedback timers, and status labels.

## Not in this spike

- Formal skeletal animations for the three slots, guards, or passives. The v2 character models are displayed with hand-mounted weapons and a static base pose; guard/projectile visuals remain procedural.
- A full HUD panel for status effects; only the in-world countdown label and control lock exist.
- A dodge animation, afterimage, or visible invulnerability indicator; the dodge currently shows only the fast displacement and stamina change.
- Weapon trails, attack-specific VFX/SFX beyond the generic hit feedback, or body/arm animation.
- Client prediction or rollback.
- Camera collision/occlusion or wall clipping prevention.
- Projectile-vs-projectile collision, terrain/wall collision, or projectile gravity.
- Player-vs-player body collision; Blue's 1 m first-stage lunge can overlap or pass through the opponent.
- Arena obstacle collision; jump is vertical physics only.
- Crouch-specific hurtboxes.
- Arena art or music.

## Controls

- `WASD` — move relative to the camera
- Mouse — rotate the third-person camera
- Left mouse button — attack (blue: ground combo; while tucked in the air: spin; red: raise staff / fire orb on the ground or in the air)
- `Q` — slot 2 (blue: returning short sword; red: crescent sweep)
- Hold `E` — guard (front-facing, stamina-gated; release or dodge cancels; blue parries/pushes, red reflects orbs)
- Right mouse button — dodge in the held WASD direction (Blue 1.0 m / Red 2.0 m, 0.2 s invincible, costs 3 stamina; cancels the current attack)
- Attacks no longer block normal movement; Blue can jump during an attack. The mage's Space is still its backstep input during a cast.
- `SPACE` — jump (Blue 1.5 m, Red 0.9 m); for the mage, the cast sequence owns Space as the backward dash follow-up until idle
- `SHIFT` — toggle crouch on the ground; toggle leg tuck while airborne
- `R` — rematch after a match ends
- `ESC` — release / recapture the mouse (LMB/RMB only act while captured)

## Manual test

Use two game instances; the host is Blue Warrior and the joining client is Red Mage.

```text
# Host
godot --path . -- --host --port=7780

# Client
godot --path . -- --join=127.0.0.1 --port=7780
```

Both sides use `WASD`; LMB attacks; RMB dodges. As the blue host, click once to start stage 1 (it lunges 1 m forward), click again during the swing or the hold window to chain, and let the hold expire after the first or second stage to see the sword sheathe. You can keep moving and jump during the combo; the attack continues after the jump. Jump, press `SHIFT` while airborne to tuck, then LMB to see the aerial spin. The spin ends with Blue standing, and a crouched mage can duck under it while a standing mage is hit. The third stage knocks the mage up; an active air spin can reflect an incoming orb. Press `Q` to throw the left short sword; it returns after hitting or reaching its maximum range, and slots 1/3 are locked while it is away. Hold `E` to cross-guard; a short press into an incoming attack can perfect-parry it, while holding drains stamina until it breaks. As the red client, click LMB to cast and aim the orb by facing the host with the mouse. The orb uses the posture table: try crouching while casting against a crouched Blue, standing while casting against a crouched Blue, and jumping then casting against standing and jumping Blue (tuck the target in the air to test the difference). Press `SPACE` during startup/active/hold to queue or trigger the 3 m backward dash follow-up, and let the window expire to see the staff lower. Ordinary movement is allowed during the cast; Space remains the backstep input during the cast. Press `Q` for the crescent sweep; hold `E` for the moon-mirror guard (a perfect parry reflects a staff orb). Completing the backdash charges the next orb. Right-click while holding `WASD` to dodge (Blue 1 m, Red 2 m), and watch the stamina bars.

## Automated duel test

Both processes run toward each other and attack automatically:

```text
# Host
godot --headless --path . -- --host --port=7780 --auto-duel --auto-quit=45 --net-log

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-duel --auto-rematch --auto-quit=44 --net-log
```

`--auto-rematch` makes the client request a rematch after the match ends. The host should reset round 1 and score 0-0. With the current mage and hit-stop, allow around 45 seconds; this run completed the match, the rematch reset, and a second full match. The winning side can vary.

### Full-kit showcase

`--auto-showcase` swaps the basic auto-attack loop for a demo controller. Both sides use Q, hold-E guards, projectile-timed parries, movement toward the opponent, and the red mage's backdash follow-up; the local camera rotates toward the opponent. Manual input is ignored and the mouse is not captured. A visible host window can be paired with a headless client:

```text
# Visible host window (blue)
godot --path . -- --host --port=7777 --auto-showcase --auto-quit=180

# Headless client (red)
godot --headless --path . -- --join=127.0.0.1 --port=7777 --auto-showcase --auto-rematch --auto-quit=185
```

The two AIs finish matches on their own; the client requests a rematch while `--auto-rematch` is set. The main snapshot omits false/zero defaults for optional fields so multi-projectile showcase frames stay below the ENet MTU.

## Blue sword scenarios

Host-only test flags; a client must join before the scenario starts. `--net-log` prints timestamped `BLADE`, `STAFF`, `PROJECTILE`, and `MATCH` lines.

```text
# Host
godot --headless --path . -- --host --port=7780 --test-blue=combo --net-log --auto-quit=5

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-quit=4.5
```

| Flag | Checks |
|---|---|
| `--test-blue=combo` | Three chained ground stages, then sheathe |
| `--test-blue=timeout` | One stage, 0.5 s hold, automatic sheathe |
| `--test-blue=air-block` | Airborne click without tuck is rejected |
| `--test-blue=air-spin` | Jump (1.5 m) + tuck + click starts the 360° spin; the final summary shows `crouch=false tuck=false ground=true` |
| `--test-blue=jump-attack` | Jump is allowed during a ground combo; the jump starts and the attack continues |
| `--test-blue=lunge` | One first-stage attack; final position is 1 m forward |
| `--test-blue=move-attack` | Hold movement input during the hold; movement delta is non-zero while the attack continues |
| `--test-blue=knockup` | Blue moves into range, lands the combo, and injects remote attack/jump/stance inputs during the knock-up (ignored) |
| `--test-blue=spin-range` | Blue moves into range, jumps, tucks and spins. With a standing client the hit lands for 14; with client `--test-crouch` the spin misses |
| `--test-blue=crouch-orb` | Blue crouches and waits; pair with client `--test-red=orb` to verify a standing-cast orb misses a crouched target |
| `--test-blue=jump-orb` | Blue jumps and waits (airborne, untucked); pair with `--test-red=orb` or `--test-red=orb-air` to test target posture |
| `--test-blue=tuck-orb` | Blue jumps and tucks, then waits; pair with `--test-red=orb` or `--test-red=orb-air` |
| `--test-blue=dodge` | Two dodges with a passive client; logs 1.0 m movement, stamina costs, 1/s regen, and a blocked third dodge below 3 stamina |
| `--test-blue=dodge-orb` | Blue dodges through a client orb; pair with `--test-red=orb`; health must remain 100 |
| `--test-blue=reflect` | Blue spins while a paired client fires an orb; pair with client `--test-red=reflect-shot` |
| `--test-blue=boomerang` | Q throw at an idle client: 14 + 8 damage, Wind stacks, and a rejected slot-1 request while the sword is away; pair with `--test-crouch` for the height dodge |
| `--test-blue=guard-orb` | Hold guard; pair with client `--test-red=orb` for a normal 3-damage block and no stun |
| `--test-blue=guard-parry` | Time guard to the incoming orb; pair with client `--test-red=orb` for no damage and a 0.5 s caster stun / 0.6 m push |
| `--test-blue=guard-back` | Hold guard while facing away from an incoming orb; pair with client `--test-red=orb` to check the front-only rule |
| `--test-blue=guard-break` | Start at 1.5 stamina, hold guard, and observe the 0.8 s break at zero |
| `--test-blue=reflect-guard` | Pair with client `--test-red=guard-late`; a synthetic blue-owned orb is parried and reflected by the red moon-mirror guard |
| `--test-blue=wind-speed` | Measure the Wind move-speed and cooldown tick bonus after a two-hit boomerang |
| `--test-blue=close` | Move into range and wait; pair with client `--test-red=sweep` for the sweep hit and knockback |

## Red mage scenarios

Client-only test flags. Host can be passive or running a paired test.

```text
# Host
godot --headless --path . -- --host --port=7780 --net-log --auto-quit=5

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --test-red=orb --net-log --auto-quit=4.5
```

| Flag | Checks |
|---|---|
| `--test-red=orb` | Standing caster: aim at the host and fire one orb. A standing host is hit and stunned; pair with host `--test-blue=crouch-orb` to verify a crouched target is missed |
| `--test-red=orb-air` | Airborne caster (use with `--test-jump` or `--test-tuck`): cast after 0.15 s so the orb launches while airborne |
| `--test-red=dash` | Jump during the 0.5 s window; 3 m backward dash |
| `--test-red=dash-buffer` | Jump during startup; dash starts at active end |
| `--test-red=late-jump` | Jump after the full sequence returns to idle; normal jump instead of a dash |
| `--test-red=air-cast` | Jump, then cast in the air; the orb is fired and the test checks a standing target |
| `--test-red=move-cast` | Hold movement input during the cast; client position changes while the cast continues |
| `--test-red=dodge` | Send a client dodge request; the host applies 2.0 m and the client sees stamina drop |
| `--test-red=reflect-shot` | Fire one orb for host `--test-blue=reflect` |
| `--test-red=guard` | Hold guard; pair with host `--test-blue=boomerang` for the frontal block and deflected sword |
| `--test-red=guard-late` | Delay guard by 0.5 s; pair with host `--test-blue=reflect-guard` for the reflection test |
| `--test-red=sweep` | Use Q against the approaching host; pair with host `--test-blue=close` |
| `--test-red=empowered` | Dash to charge Moon, then fire a second orb; host logs 15.6 damage and 0.7 s stun |

Existing stance flags remain available: `--test-crouch`, `--test-jump`, `--test-tuck`, `--test-tuck-cancel`, plus `--test-input=<x>,<z>`, `--test-protocol=<n>`, and `--test-version=<s>`. They can be combined with the red orb scenarios to choose the caster posture (`--test-crouch --test-red=orb`, `--test-jump --test-red=orb-air`, `--test-tuck --test-red=orb-air`). `--net-log` prints network, hit, stance, status, projectile, and weapon logs; orb logs include `caster=`, `target_stance=`, and `allowed=` at contact.

## Smoke-test evidence (2026-12-16, protocol 10 / game 0.11.0, earlier revision)

Two headless processes over loopback unless noted:

- `tools/validate_characters.py`: both packages pass (`blue_warrior` 80/100, `red_mage` 80/100).
- `--headless --editor --quit` loads the project without script errors.
- Orb posture: all 16 combinations of caster launch posture (standing, crouched, airborne untucked, airborne tucked) and target contact posture (standing, crouched, airborne untucked, airborne tucked) were run. Every contact log (`caster=`, `target_stance=`, `allowed=`) and every hit result matched the table above. For example, `caster=crouched target_stance=crouched allowed=true`, `caster=standing target_stance=air_tucked allowed=false`, and `caster=airborne target_stance=air_tucked allowed=true` with either caster tuck value.
- Air casting is allowed. `--test-red=orb-air` logged `caster=airborne` with world launch heights around 1.99 m and hit a standing host; the airborne caster with the off-hand test tuck (`--test-tuck`) also hit.
- Blue scenarios pass: `combo`, `timeout`, `air-block`, `air-spin`, `jump-attack`, `lunge`, `move-attack`, `knockup`, `spin-range` (standing hit, crouched miss), `crouch-orb`, `dodge`, `dodge-orb`, and `reflect` (paired).
  - `air-spin` still lands in `crouch=false tuck=false ground=true`; `spin-range` leaves a standing target at 116 HP and a crouched target at 130 HP.
  - `crouch-orb` paired with `--test-red=orb`: the standing-caster orb logs `caster=standing target_stance=crouched allowed=false`; the crouched Blue remains at 100 HP.
  - `dodge`: each Blue dodge moves 1.00 m in 0.20 s; stamina 6 -> 3, then 4.25 after 1 s, then 1.25 after the second dodge; the third attempt is blocked at 1.50 stamina.
  - `dodge-orb` paired with `--test-red=orb`: the orb would contact during the 0.2 s dodge window (spawn 1.655, dodge 1.834-2.034) but no contact/hit is logged and the host remains at 100 HP.
  - `reflect` still returns the orb and hits the mage for 12; the contact log retains the original `caster=standing`.
- Red scenarios pass: `orb` hits a standing host for 12 + 0.5 s stun; `dash` and `dash-buffer` end 3.00 m back; `late-jump`, `air-cast`, and `move-cast` pass; `move-cast` showed movement delta `(0.00, 0.00, 0.52)` while casting.
- Client dodge RPC: the host logs `MATCH dodge ... distance=2.00 duration=0.20 dir=(1.00,0.00)` for Red; the client ends at `pos=(4.00, 0.00, 0.00)`.
- The old attack-root scenarios were replaced by `jump-attack`, `move-attack`, and `move-cast`; all three show movement/jumps now occur during attacks.
- Combat feedback remains: the `knockup` run has three host feedback/hit-stop pairs and `KNOCKED UP` label transitions; `orb` has `STUNNED` show/hide prompts; stderr is empty.
- `--auto-duel` with a client: a complete match ended Host 2-0, auto-rematch reset round 1/score 0-0, and a second full match completed (Host 2-0). Both processes had empty stderr (no MTU, exit-leak, or script errors).
- Stance regression: Red jumps 0.90 m; `--test-crouch`, `--test-tuck`, and `--test-tuck-cancel` still locate the expected grounded/airborne states. Blue's jump is still 1.50 m.
- Version checks: clients advertising protocol `9` or game `0.10.0` were rejected with `host has protocol 10 / game 0.11.0`.

The user reported the 0.9 build played fine; the posture-rule and dodge-distance changes in 0.11 still need a manual playtest. No two-machine LAN combat test has been recorded yet for protocols 5 through 10.

### Action-module smoke evidence (protocol 11 / game 0.12.0)

- `tools/validate_characters.py`: both packages pass (`blue_warrior` 80/100, `red_mage` 80/100). The packages are now Blue 0.7.0 and Red 0.6.0.
- `--headless --editor --quit` loads the project with no script errors; the main scene starts headlessly without errors.
- Blue: `boomerang` hits for 14 + 8, logs a blocked slot-1 request with `reason=weapon_away`, and reaches 2 Wind stacks; with `--test-crouch` on the client the 1.15 m high projectile misses and the target stays at 130 HP. `guard-orb` + `orb` takes 3 damage with no stun; `guard-parry` + `orb` takes no damage, stuns the red caster for 0.5 s, pushes 0.6 m, and grants a Wind stack; `guard-back` + `orb` takes the full 12 and a stun; `guard-break` breaks at 0 stamina into a 0.8 s stun; `reflect-guard` + `guard-late` reflects the synthetic orb and returns 12 damage/stun to Blue; `wind-speed` confirms the two-stack move/cooldown bonus; `close` + `sweep` takes 18, stun 0.4 s, and 1.5 m knockback.
- Red: `guard` + `boomerang` blocks at 14 x 0.2 and the deflected sword returns without a second hit; `sweep` hits for 18 with stun and knockback; `empowered` grants the Moon timer and the next orb logs 15.6 damage and 0.7 s stun at the host.
- Regression: `combo`, `air-spin`, `knockup`, `reflect` + `reflect-shot`, and `dash-buffer` still run. `knockup` leaves 3 Wind stacks; `dash-buffer` also grants Moonlight. The 45 s auto-duel cross-check completed Host 2-0, auto-rematched, and started another match; both processes had empty stderr, no MTU warnings, and no script errors.
- Version checks: a client advertising protocol 10 and a client advertising game 0.11.0 were both rejected with `host has protocol 11 / game 0.12.0`. See the final validation record in [PROJECT_STATE.md](../PROJECT_STATE.md).

## Next step

Current focus is formal skeletal animation for the accepted v2 models. The two-machine LAN test and final balancing remain deferred; slots 2-3, guards, and passives are implemented in the prototype, and the v2 models are displayed with a static base pose.
