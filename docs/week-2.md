# Week 2 — Grey-box combat loop

Goal: two players can fight a 1v1 with basic attacks, health, rounds, and rematch.

Assumption: Week 1 network spike is accepted. Details of the implementation are in [combat-spike.md](combat-spike.md).

## Checklist

- [x] Load host and client character packages from CharacterData v0.1
- [x] Basic attack from each character's slot-1 skill
- [x] Host-authoritative attack timing: startup, active, recovery
- [x] Hit detection with range and facing arc
- [x] Health, HUD health bars, score, round display
- [x] First-to-two round loop with reset
- [x] Match-over state and R-to-rematch request
- [x] Automated auto-duel smoke test on loopback, including a remote rematch reset
- [x] Grey-box hit feedback: hit flash, hit-stop, camera shake, procedural hit VFX/SFX, and overhead status labels
- [x] 0.12.0 grey-box action modules: slots 2-3, guard/parry, knockback, passives, and their loopback tests
- [ ] Two-machine LAN combat test
- [ ] Human playtest: is the basic loop readable and fair

## Gate 1 (end of Week 2)

Two clients on separate machines complete a full first-to-two match.

The automated loopback test already produced a complete match (2-0; the winning side can vary with tuning). The remaining gate item is the two-machine test.

## Do not cut

- Host authoritative health and round state.
- Rematch path.
- Version check (protocol and game version must match).

## Deliberately deferred

- Formal skeletal replacements for the guard and remaining skills (the grey-box rule set is implemented in 0.12.0; current focus is character modeling for the skeletal versions).
- Weapon trails and character-specific hit animations.
- Client prediction and rollback.
- Arena collision, final art, and music.
