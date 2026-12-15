# Grey-box combat spike

Status: implemented and auto-duel tested with two headless processes on loopback. A two-machine LAN combat test is still needed.

## What works

- Two character packages are loaded through [game/character_data.gd](../game/character_data.gd):
  - Host: `placeholder_striker`
  - Client: `placeholder_warden`
- Move speed and max health come from the character data.
- Slot-1 basic attack comes from the character data:
  - Striker: `slash` (melee sweep, 12 damage, 2.2 range, 90° arc)
  - Warden: `heavy_sweep` (18 damage, 2.4 range, 110° arc)
- Host-authoritative attack timing uses `startup`, `active`, and `recovery` from the data.
- Hit detection checks range and facing arc on the host.
- Health bars, scores, round number, and round result are in the HUD.
- First to two rounds wins. Health and positions reset between rounds.
- `R` requests a rematch after match end; the host performs the reset.
- Client movement and facing are interpolated from host snapshots.

## Not in this spike

- Guard / defense modules.
- Skill slots 2 and 3.
- Passive effects.
- Knockback, stun, hitstop, camera shake, hit VFX/SFX, or hit reactions.
- Client prediction or rollback.
- Physics collision with arena obstacles.
- Final character models, animations, arena art, or music.

## Controls

- `WASD` — move
- `SPACE` — basic attack
- `R` — rematch after a match ends

## Manual test

In the Godot editor, run the project and use the Host / Join panel. The host and client each spawn a capsule.

For two instances from a terminal:

```text
# Host
godot --path . -- --host --port=7780

# Client
godot --path . -- --join=127.0.0.1 --port=7780
```

Both sides use `WASD`; press `SPACE` to attack. The host's HUD and the client's HUD should show the same health, round, and score.

## Automated duel test

Both processes run toward each other and attack automatically:

```text
# Host
godot --path . -- --host --port=7780 --auto-duel --auto-quit=40 --net-log

# Client
godot --path . -- --join=127.0.0.1 --port=7780 --auto-duel --auto-quit=38 --net-log
```

To test the client's rematch request after a match ends, add `--auto-rematch` to the client. The host should reset round 1 and score 0-0.

## Smoke-test evidence (2026-12-15)

Two headless processes over loopback:

- Host loaded `placeholder_striker`; client loaded `placeholder_warden`.
- Host observed hits of 12 and 18 damage.
- Health dropped to zero and rounds ended.
- Round 2 reset health and positions.
- The match ended at `Host 0 - 2 Client`.
- Client snapshots showed the same health, round, and score transitions as the host.
- With `--auto-rematch` on the client, the host reset to round 1 and score 0-0 after the match ended.
- No script or RPC errors were printed.

## Next step

Run the same flow between two physical machines on a LAN, then add hit feedback and the remaining skills.
