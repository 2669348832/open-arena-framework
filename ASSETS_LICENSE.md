# Asset License Ledger

The v2 character model packages are imported under `content/characters/<id>/models/`. The final GLBs and the Godot-generated textures extracted from them are covered below. The grey-box hit effects and the impact sound are generated procedurally at runtime.

Every third-party or contributed asset must be listed here before it is merged.

| Path | Author | Source / URL | License | Commercial use | Notes |
|---|---|---|---|---|---|
| Runtime hit sound (`game/main.gd::_build_hit_sound`) | Open Arena Framework contributors | Synthesized in code; no external sample | CC BY-SA 4.0 (original project content) | Yes | Short 150 Hz thump plus noise crack, generated in memory at startup; no audio file is shipped. |
| `content/characters/blue_warrior/models/blue_warrior.glb` | Open Arena Framework contributors (user-provided assets) | Jimeng AI character reference supplied by the user; Tripo H3.5 model snapshot `v3.5-20261108`; Blender 5.3.1 rig/export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | Blue Warrior v2 character; 50-bone rig (30 finger bones); repaired five-fingered right hand; 50,318 tri; embedded 2048 PBR textures. |
| `content/characters/blue_warrior/models/long_sword.glb` | Open Arena Framework contributors (user-provided assets) | Jimeng AI weapon reference supplied by the user; Tripo H3.5 model snapshot `v3.5-20261108`; Blender 5.3.1 cleanup/export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | 9,000 tri; independent long sword; embedded 2048 PBR textures; unchanged in v2. |
| `content/characters/blue_warrior/models/long_scabbard.glb` | Open Arena Framework contributors (user-provided assets) | Jimeng AI weapon reference supplied by the user; Tripo H3.5 model snapshot `v3.5-20261108`; Blender 5.3.1 cleanup/export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | 9,000 tri; independent long scabbard; scaled to 0.8× (0.76036 m); embedded 2048 PBR textures. |
| `content/characters/blue_warrior/models/short_sword.glb` | Open Arena Framework contributors (user-provided assets) | Jimeng AI weapon reference supplied by the user; Tripo H3.5 model snapshot `v3.5-20261108`; Blender 5.3.1 cleanup/export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | 7,000 tri; independent short sword; embedded 2048 PBR textures; unchanged in v2. |
| `content/characters/blue_warrior/models/short_scabbard.glb` | Open Arena Framework contributors (user-provided assets) | Jimeng AI weapon reference supplied by the user; Tripo H3.5 model snapshot `v3.5-20261108`; Blender 5.3.1 cleanup/export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | 7,000 tri; independent short scabbard; scaled to 0.8× (0.4002 m); embedded 2048 PBR textures. |
| `content/characters/red_mage/models/red_mage.glb` | Open Arena Framework contributors (user-provided assets) | Jimeng AI character reference supplied by the user; Tripo H3.5 model snapshot `v3.5-20261108`; Blender 5.3.1 rig/export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | Red Mage v2 character; 50-bone rig (30 finger bones); finger weights; static staff-grip test; 50,000 tri; embedded 2048 PBR textures. |
| `content/characters/red_mage/models/staff.glb` | Open Arena Framework contributors (user-provided assets) | Jimeng AI staff reference supplied by the user; Tripo H3.5 model snapshot `v3.5-20261108`; Blender 5.3.1 cleanup/export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | 9,000 tri; independent staff; 1.8055 m; grip-center pivot; unchanged in v2; embedded 2048 PBR textures. |

The Blue Warrior v2 and Red Mage v2 packages were accepted by the user on 2026-12-16. The user confirmed that the Jimeng AI reference images and Tripo outputs are their personal assets and authorized their use and watermark removal. The final GLBs, previews, and imported textures contain no visible watermark; the watermarked source reference sheets remain outside the repository. Godot 4.8 imports each GLB into a `PackedScene`, extracts embedded textures to sibling files (`*_BaseColor.jpg`, `*_Normal.png`, `*_ORM.jpg`), and writes `.glb.import` / `.import` sidecars. Those extracted texture files and import sidecars are derived from the listed GLBs and inherit the same author, license, and attribution; the GLBs are the canonical source assets. Detailed build reports and the v1 archive remain in the external packages under `../tripo-work/`.

## Rules

- If the license is not clear, do not add the asset.
- AI-generated assets must record the tool, model/version, and applicable terms.
- Procedural assets should record where the generation code lives.
- Third-party assets keep their original licenses and attribution requirements.
- Original content assets are intended to be CC BY-SA 4.0 unless a specific entry says otherwise.

## Current licenses

- **Code:** MIT (root `LICENSE`).
- **Original content assets:** CC BY-SA 4.0 unless otherwise recorded above.
- **Third-party assets:** as recorded per asset.
