# Week 1 — Foundation

Goal: a bootable project skeleton, a character data shape, and a LAN host/join network spike.

Assumption: 2-3 people working at high intensity. The due dates in GitHub issues are for the first attempt, not a hard promise.

## Checklist

- [x] Repository initialized (README, LICENSE, contributing guide, issue templates)
- [x] Godot 4.8 project shell and boot scene
- [x] Character data schema v0.1 (one rig, two placeholder characters)
  - [docs/character-schema.md](character-schema.md)
  - `tools/validate_characters.py`
- [x] Grey-box 1v1 network spike: LAN host/join, host-authoritative movement
  - [docs/network-spike.md](network-spike.md)
  - two-process loopback and LAN-interface tests passed on one machine; real two-machine LAN test pending
- [ ] Version check and direct-connect test plan
- [ ] Base humanoid rig and grey-box map blockout
- [ ] First devlog draft

## Gate 1 (end of Week 2)

Two clients on separate machines complete three rounds of 1v1. Do not start final art before this gate passes.

## Notes

- The schema does not need to be perfect. It needs to be data-driven, versioned, and validated.
- The network spike may use capsules/boxes and placeholder input. It does not need art.
- Do not add accounts, automatic matchmaking, official ranked, a website, or a character editor to this milestone.
