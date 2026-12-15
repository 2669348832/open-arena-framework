# Architecture (Draft)

Status: pre-code draft. This document describes the minimum architecture needed to prove the project's thesis.

## The thesis

> A third character can be added by editing data and assets, without changing game code.

The first two official characters exist to prove that path. If adding a character requires one-off code, the framework is not yet proven.

## Scope for the first 1v1

- One compact arena map.
- One shared humanoid rig.
- Two characters as data packages.
- Three active skills and one passive per character.
- Host-authoritative 1v1 rooms.
- Direct connect (IP:port), with a version check.
- Windows build.

Not in scope: accounts, automatic matchmaking, official ranked, character editor, website, relay infrastructure.

## Layers

```text
core/       Character-agnostic combat simulation: movement, hit detection, damage, rounds
content/    Character packages, map packages, skill modules, stats
net/        Session lifecycle, host authority, input transport, version checks
tools/      Schema validation, character package checks
game/       Godot scenes: training mode, 1v1 room, UI
```

### core

- No character-specific branches.
- Simulation receives player input and character data.
- Hit detection is evaluated on the authority side.
- Modules define effects; they do not contain per-character special cases.

### content

A character package should be able to declare:

- `id`, `display_name`, `version`;
- rig and visual references;
- defense and attack modules;
- base stats and a budget total;
- skill references and parameters;
- hitbox/hurtbox references;
- VFX/SFX references;
- license/source metadata.

The v0.1 contract is documented in [character-schema.md](character-schema.md). The important constraint is that it is data, validated by a tool, and versioned.

### net

The first version uses a listen server: one player hosts, the other joins.

1. Host creates a room and chooses a character/map.
2. Guest joins by IP:port.
3. Both sides compare game version, protocol version, and character package hashes.
4. Host runs the simulation. Guest sends input. Host broadcasts state and events.
5. Hit results are host-authoritative. VFX/SFX are client-side reactions to host events.
6. When the host leaves, the match ends. There is no host migration in the first version.

A relay or dedicated server is deliberately deferred. Direct connect is acceptable for the first technical cohort, with port-forwarding/VPN instructions documented. If most external testers cannot connect, a minimal relay becomes the priority after the first playable.

### tools

- A validator must reject missing fields, invalid module IDs, unknown references, and malformed asset manifests.
- It should be possible to run the validator locally before a room is opened.
- The validator is the future foundation for community character submission.

## Acceptance criteria

- Two players on separate machines complete three rounds over a direct connection.
- Version mismatch is rejected with a clear message.
- No crash in ten consecutive matches.
- A third test character can be added by editing data/assets only, with no code changes.
- Deleting or replacing the second official character does not require core code changes.

## Open decisions

- Exact direct-connect UI: IP/port only, or a minimal room-code exchange service.
- Whether the first 1v1 uses a dedicated server process or a listen server for automated tests.
- Character package schema versioning.
- How much of the character builder to expose in the first public build. The first answer is: none; data-driven characters are enough.
