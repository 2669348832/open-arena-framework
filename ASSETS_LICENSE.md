# Asset License Ledger

No external asset files are committed yet. The formal v2 character packages described under “Approved, pending repository import” exist outside the repository and have been accepted and licensed; their final GLBs will be added in the next step. The grey-box hit effects and the impact sound are generated procedurally at runtime.

Every third-party or contributed asset must be listed here before it is merged.

| Path | Author | Source / URL | License | Commercial use | Notes |
|---|---|---|---|---|---|
| Runtime hit sound (`game/main.gd::_build_hit_sound`) | Open Arena Framework contributors | Synthesized in code; no external sample | CC BY-SA 4.0 (original project content) | Yes | Short 150 Hz thump plus noise crack, generated in memory at startup; no audio file is shipped. |

## Approved, pending repository import

These packages were accepted by the user on 2026-12-16 and are licensed for the project, but their final files are not in the game repository yet. The next import step will add the GLBs under `content/` and convert these records into per-file rows in the table above.

| Package | Author | Source / tool | License | Commercial use | Notes |
|---|---|---|---|---|---|
| Blue Warrior v2 (`../tripo-work/blue_warrior_formal/`) | Open Arena Framework contributors (user-provided assets) | Jimeng AI references supplied by the user; Tripo H3.5, model snapshot `v3.5-20261108`; Blender 5.3.1 cleanup, rig and export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | Character, long/short swords and scabbards; 50-bone rig, repaired five-fingered right hand, scabbards 0.8×. No visible watermark in the final GLB/previews; watermarked reference sources stay outside the deliverable. |
| Red Mage v2 (`../tripo-work/red_mage_formal/`) | Open Arena Framework contributors (user-provided assets) | Jimeng AI references supplied by the user; Tripo H3.5, model snapshot `v3.5-20261108`; Blender 5.3.1 cleanup, rig and export | CC BY-SA 4.0 (original project content) | Yes, per user confirmation | Character and staff; 50-bone rig, finger weights, static grip test; staff unchanged. No visible watermark in the final GLB/previews; watermarked reference sources stay outside the deliverable. |

The license and attribution above follow the project default and the user’s 2026-12-16 confirmation that the reference images and Tripo outputs are their personal assets. If the user specifies a different license or attribution, update these records and the final per-file rows before import.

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
