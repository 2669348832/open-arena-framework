# Grey-box combat spike

Status: implemented with third-person camera, jump, toggle tuck/crouch, Blue Warrior's sword combo/air spin, Red Mage's staff cast/orb/backstep, dodge/stamina, and combat feedback. The old attack-root rule is gone: attacks no longer stop ordinary movement, and Blue can jump during attacks. Status effects (stun, knock-up), the blue 1 m first-stage lunge, the 3 m mage backstep, projectile reflection, vertical melee overlap checks, and hit feedback are in. Loopback tests pass; a two-machine LAN combat test with protocol `10` is still needed.

## What works

- Two character packages are loaded through [game/character_data.gd](../game/character_data.gd):
  - Host: `blue_warrior` (blue sword fighter; HP 100, move speed 5.5).
  - Client: `red_mage` (red staff mage; HP 130, move speed 4.5; stats inherited from the former red placeholder and still provisional).
- Both characters have stamina: max 6, regeneration 1/s; dodging costs 3. The 0.10 data revision also changes Blue's jump height to 1.5 m and raises the mage's cast/orb height to 1.2 m so a crouched Blue (top 0.9 m) passes under it.
- Slot-1 attacks come from character data:
  - Blue: `warrior_sword`, kind `blade_combo` (three ground stages plus an air spin; strike damage 10 / 10 / 16, spin 14; timings in [blue-warrior.md](blue-warrior.md)).
  - Red: `mage_staff`, kind `staff_cast` (a cast that fires an orb, plus a jump-key backward dash follow-up; details in [red-mage.md](red-mage.md)).
- Host-authoritative attack timing. Blue uses phase timing with startup → active → hold/sheathe/recovery; the mage uses cast startup → active → hold/lower, plus a dash phase.
- Attack mobility: attacks no longer block ordinary movement or Blue's new jumps; the attack keeps running. Blue can jump during a ground combo. The mage's cast still owns Space as its backstep input until the whole sequence returns to idle, so he does not get a normal jump during that sequence. Forced attack movement (Blue's lunge and the mage's backstep) and dodge still own movement when active.
- Hit detection checks range, facing arc, and vertical body overlap on the host for melee; projectiles use sphere-versus-capsule checks. The vertical check lets crouched targets pass under the airborne spin while standing targets are still hit. Blue uses per-stage `damage`, `range`, and `hit_arc_degrees`; the spin uses a 360° arc.
- Health bars, stamina bars, scores, round number, and round result are in the HUD.
- First to two rounds wins. Health and positions reset between rounds.
- `R` requests a rematch after match end; the host performs the reset.
- Client movement and facing are interpolated from host snapshots. Attack phase state, stamina, status timers, and projectiles also ride in snapshots; clients animate weapons locally and extrapolate projectile visuals between 20 Hz updates.
- Combat feedback: landed hits trigger a victim flash/recoil, impact VFX and a procedural SFX, a short hit-stop, and camera shake. Stun and knock-up targets show a colored countdown label above the head. Details are below.
- Third-person camera follows the controlled character. Mouse movement rotates yaw/pitch; character facing and attack direction follow camera yaw.
- `WASD` is camera-relative.
- `LMB` attacks. `SPACE` normally jumps (Blue 1.5 m, Red 0.9 m from data). For the mage, the whole cast sequence owns `SPACE` as its backstep input until it returns to idle.
- `RMB` dodges in the direction of the held WASD keys (backward if no direction is held). A dodge moves 0.5 m over 0.2 s, is invincible for the duration, and consumes 3 stamina. It cancels the current attack; with less than 3 stamina nothing happens.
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
- Ground LMB starts a cast: the staff rises 0.7 m during startup; when active begins, an orb launches from the raised staff's midpoint (1.2 m high) toward the facing direction. The staff stays raised through the follow-up window. The higher orb still hits a standing Blue but passes over a crouched Blue (crouch top 0.9 m).
- After active, there is a 0.5 s follow-up window. Pressing jump in that window performs a 3.0 m backward dash over 0.15 s (20 m/s before arena clamping). Jump pressed during startup/active is buffered and starts the dash when active ends.
- If no backstep is taken, the staff lowers over 0.15 s and the cast ends. Ordinary movement is now allowed during startup/active/hold/lower. Space belongs to the backstep for the whole sequence: during startup/active it buffers, during the window it triggers the dash, and during lowering or the dash it is ignored. Only after the sequence returns to idle does Space perform a normal jump. LMB is ignored until the sequence returns to idle.
- Casting is blocked while airborne. Crouched casting is allowed. The dash clears crouch/tuck and locks movement/facing and jump/stance input for its duration.
- On hit, the orb deals damage and applies a 0.5 s **stun** status: the target's current action is cancelled, its stance is forced to standing, and all modules/control (movement, facing, jump, stance, attack) are disabled for the duration. It does not force an airborne target to the ground. A new stun refreshes the timer.
- Stun and knock-up timers can coexist; a target stays locked until both end.
- Details and data are in [red-mage.md](red-mage.md).

### Dodge and stamina

- Both characters have max stamina 6 and stamina regeneration 1/s, read from `stats.max_stamina` and `stats.stamina_regen`. Stamina starts full, regenerates continuously while alive, and resets every round.
- `RMB` starts a dodge if the character is alive, not stunned or knocked up, not already dodging, and has at least 3 stamina. The 3-point cost is charged immediately.
- The dodge direction is the held WASD world direction at input time; with no direction held it defaults to backward relative to current facing. The client sends that direction in a reliable dodge request.
- The dodge moves 0.5 m over 0.2 s, linearly and clamped to the arena. It is a horizontal displacement; an airborne character keeps normal vertical physics. If less than 3 stamina remains, the dodge is rejected.
- Invincibility: while the dodge timer is active, incoming melee hits and projectiles are ignored and status application is blocked; projectiles pass through rather than being consumed. The host owns this timer.
- A dodge cancels the current attack or cast (including a dash follow-up), then locks normal movement, new jumps, stance toggles, attacks, and further dodges for its 0.2 s. Facing can keep following camera yaw. It can be started in the air.
- The client sends dodge requests over a reliable RPC; the host owns the cost, movement, and invulnerability, and clients receive position and stamina in snapshots.
- HUD: each character has a stamina label and bar below their health bar. No dedicated dodge animation or VFX exists yet.

### Combat feedback

- Every landed hit is presented independently on both machines. The host triggers feedback directly from its melee and projectile hit paths; the client infers hits from health decreases in consecutive snapshots. Hit feedback itself adds no field or RPC; protocol 10 adds the stamina snapshot field and dodge request RPC for the new dodge system.
- Victim feedback: the capsule flashes white for 0.14 s and recoils 0.16 m / tilts 6° away from the impact over 0.2 s. An additive expanding flash, emissive particle sparks, and a brief point light appear at body height. A short impact sound plays from a three-voice pool; the audio is synthesized at runtime and no audio file is shipped.
- Camera feedback: the local player's camera receives a light 0.20 s shake when that player lands a hit and a stronger shake when that player takes one.
- Hit-stop: the host freezes authoritative simulation for 0.06 s after a hit while continuing to broadcast snapshots. A client freezes position interpolation, attack animation, and projectile extrapolation for 0.06 s when its damage detection triggers. Both sides use a local timer, so start times can differ by snapshot latency.
- Status prompts: stun and knock-up display a colored billboard label above the target with the remaining time; both active statuses use separate lines. The label hides when the timers end.
- Round changes, rematch, leave, and round resets clear transient hit effects, feedback timers, and status labels.

## Not in this spike

- Guard / defense modules.
- Skill slots 2 and 3 and passive effects.
- A full HUD panel for status effects; only the in-world countdown label and control lock exist.
- A dodge animation, afterimage, or visible invulnerability indicator; the dodge currently shows only the fast displacement and stamina change.
- Weapon trails, attack-specific VFX/SFX beyond the generic hit feedback, or body/arm animation.
- Client prediction or rollback.
- Camera collision/occlusion or wall clipping prevention.
- Projectile-vs-projectile collision, terrain/wall collision, or projectile gravity.
- Player-vs-player body collision; Blue's 1 m first-stage lunge can overlap or pass through the opponent.
- Arena obstacle collision; jump is vertical physics only.
- Crouch-specific hurtboxes.
- Final character models, arena art, or music.

## Controls

- `WASD` — move relative to the camera
- Mouse — rotate the third-person camera
- Left mouse button — attack (blue: ground combo; while tucked in the air: spin; red: raise staff / fire orb)
- Right mouse button — dodge in the held WASD direction (0.5 m, 0.2 s invincible, costs 3 stamina; cancels the current attack)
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

Both sides use `WASD`; LMB attacks; RMB dodges. As the blue host, click once to start stage 1 (it lunges 1 m forward), click again during the swing or the hold window to chain, and let the hold expire after the first or second stage to see the sword sheathe. You can keep moving and jump during the combo; the attack continues after the jump. Jump, press `SHIFT` while airborne to tuck, then LMB to see the aerial spin. The spin ends with Blue standing, and a crouched mage can duck under it while a standing mage is hit. The third stage knocks the mage up; an active air spin can reflect an incoming orb. As the red client, click LMB to cast and aim the orb by facing the host with the mouse; the 1.2 m orb hits standing Blue but passes over a crouched Blue. Press `SPACE` during startup/active/hold to queue or trigger the 3 m backward dash follow-up, and let the window expire to see the staff lower. Ordinary movement is allowed during the cast; Space remains the backstep input during the cast. Right-click while holding `WASD` to dodge, and watch the stamina bars.

## Automated duel test

Both processes run toward each other and attack automatically:

```text
# Host
godot --headless --path . -- --host --port=7780 --auto-duel --auto-quit=45 --net-log

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-duel --auto-rematch --auto-quit=44 --net-log
```

`--auto-rematch` makes the client request a rematch after the match ends. The host should reset round 1 and score 0-0. With the current mage and hit-stop, allow around 45 seconds; this run completed the match, the rematch reset, and a second full match. The winning side can vary.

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
| `--test-blue=crouch-orb` | Blue crouches and waits; pair with client `--test-red=orb` to verify the 1.2 m orb passes over |
| `--test-blue=dodge` | Two dodges with a passive client; logs 0.5 m movement, stamina costs, 1/s regen, and a blocked third dodge below 3 stamina |
| `--test-blue=dodge-orb` | Blue dodges through a client orb; pair with `--test-red=orb`; health must remain 100 |
| `--test-blue=reflect` | Blue spins while a paired client fires an orb; pair with client `--test-red=reflect-shot` |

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
| `--test-red=orb` | Aim at the host, fire one orb; a standing host is hit and stunned. Pair with host `--test-blue=crouch-orb` to verify the 1.2 m orb clears a crouch |
| `--test-red=dash` | Jump during the 0.5 s window; 3 m backward dash |
| `--test-red=dash-buffer` | Jump during startup; dash starts at active end |
| `--test-red=late-jump` | Jump after the full sequence returns to idle; normal jump instead of a dash |
| `--test-red=air-cast` | Jump and try to cast in the air; cast rejected |
| `--test-red=move-cast` | Hold movement input during the cast; client position changes while the cast continues |
| `--test-red=dodge` | Send a client dodge request; the host applies 0.5 m and the client sees stamina drop |
| `--test-red=reflect-shot` | Fire one orb for host `--test-blue=reflect` |

Existing stance flags remain available: `--test-crouch`, `--test-jump`, `--test-tuck`, `--test-tuck-cancel`, plus `--test-input=<x>,<z>`, `--test-protocol=<n>`, and `--test-version=<s>`. `--net-log` prints network, hit, stance, status, projectile, and weapon logs.

## Smoke-test evidence (2026-12-16, protocol 10 / game 0.10.0)

Two headless processes over loopback unless noted:

- `tools/validate_characters.py`: both packages pass (`blue_warrior` 80/100, `red_mage` 80/100).
- `--headless --editor --quit` loads the project without script errors.
- Blue scenarios pass: `combo`, `timeout`, `air-block`, `air-spin`, `jump-attack`, `lunge`, `move-attack`, `knockup`, `spin-range`, `crouch-orb`, `dodge`, `dodge-orb`, and `reflect` (paired).
  - `jump-attack`: the host logs `MATCH jump peer=1 height=1.50`; the same combo then reaches `hold_expired` and `sheathe_done`.
  - `move-attack`: movement delta `(0.00, 0.00, -1.10)` while the attack is still running.
  - `air-spin`: final summary is `crouch=false tuck=false ground=true`; the jump log reports height `1.50`.
  - `spin-range`: a standing client takes the 14-damage spin (`target_hp=116`). Three runs with client `--test-crouch` leave the crouched target at `hp=130` (no hit).
  - `crouch-orb` paired with `--test-red=orb`: the orb spawns at height `1.20` and passes over crouched Blue; the host remains at 100 HP.
  - `dodge`: each dodge moves 0.50 m in 0.20 s. Stamina goes 6 -> 3, rises to 4.25 after 1 s, falls to 1.25 on the second dodge, and the third attempt is blocked at 1.50 stamina.
  - `dodge-orb` paired with `--test-red=orb`: the orb travels through the 0.2 s dodge and the host remains at 100 HP.
  - `knockup` still lands 10/10/16 and applies 0.5 s of knock-up; `reflect` still reverses and returns the orb.
- Red scenarios pass: `orb` at 1.20 m hits a standing host for 12 + 0.5 s stun; `dash` and `dash-buffer` end 3.00 m back; `late-jump`, `air-cast`, and `move-cast` pass; `move-cast` shows movement delta `(0.00, 0.00, 0.47)` during the cast.
- Client dodge RPC: the host logs `MATCH dodge ... distance=0.50 duration=0.20 dir=(1.00,0.00)` for the client; the client summary ends at `pos=(2.50, 0.00, 0.00)` with stamina `4.28`.
- The old attack-root scenarios were replaced by `jump-attack`, `move-attack`, and `move-cast`; all three show movement/jumps now occur during attacks.
- Combat feedback remains: the final `knockup` run has three host feedback/hit-stop pairs and three `KNOCKED UP` label transitions; `orb` has `STUNNED` show/hide prompts; stderr is empty.
- `--auto-duel` with a client: a complete match ended Host 2-0, auto-rematch reset round 1/score 0-0, and a second full match completed (Host 2-0). Both processes had empty stderr (no MTU, exit-leak, or script errors). The winning side can vary.
- Stance regression: Red still jumps 0.90 m, does not auto-tuck; tuck bounds remain `0.60..1.80`; landing while tucked still becomes crouch. Blue's jump is 1.50 m.
- Version checks: clients advertising protocol `9` or game `0.9.0` were rejected with `host has protocol 10 / game 0.10.0`.

The user reported the 0.9 build played fine; these 0.10 changes still need a manual 0.10 playtest. No two-machine LAN combat test has been recorded yet for protocols 5 through 10.

## Next step

Run a two-machine LAN test and a manual local playtest with protocol `10`, check the dodge/stamina feel and the updated heights, then continue with the remaining skill slots.
