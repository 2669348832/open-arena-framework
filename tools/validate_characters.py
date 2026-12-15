#!/usr/bin/env python3
"""Validate CharacterData v0.1 packages without third-party dependencies.

Usage:
    python tools/validate_characters.py
    python tools/validate_characters.py path/to/character.json
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
SCHEMA_VERSION = "0.1.0"
ID_RE = re.compile(r"^[a-z][a-z0-9_]*$")
SEMVER_RE = re.compile(r"^\d+\.\d+\.\d+$")

TOP_LEVEL_REQUIRED = {
    "schema_version", "id", "version", "display_name", "description",
    "status", "tags", "rig", "visuals", "stats", "budget", "modules",
    "skills", "hitboxes", "hurtboxes", "vfx", "sfx", "license",
}
TOP_LEVEL_ALLOWED = TOP_LEVEL_REQUIRED

MODULE_ALLOWED = {"id", "kind", "cost", "params", "hitbox"}
MODULE_REQUIRED = {"id", "kind", "cost", "params"}

SKILL_ALLOWED = {"id", "slot", "module", "cooldown"}
SKILL_REQUIRED = SKILL_ALLOWED

BOX_ALLOWED = {"shape", "bone", "size", "radius", "height", "offset"}

VISUALS_REQUIRED = {"model", "materials", "animation_set"}
VISUALS_ALLOWED = VISUALS_REQUIRED | {"attachments", "base_pose"}
ATTACHMENT_REQUIRED = {"model", "bone", "position", "rotation_degrees"}
ATTACHMENT_ALLOWED = ATTACHMENT_REQUIRED
BASE_POSE_REQUIRED = {"bone", "axis", "degrees"}
BASE_POSE_ALLOWED = BASE_POSE_REQUIRED

RIG_REQUIRED = {
    "schema_version", "id", "version", "display_name", "description",
    "status", "model", "skeleton", "anchors", "license",
}
RIG_ALLOWED = RIG_REQUIRED


def is_number(value: Any) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def check_vector3(value: Any, label: str, errors: list[str]) -> bool:
    if (
        not isinstance(value, list)
        or len(value) != 3
        or not all(is_number(component) for component in value)
    ):
        errors.append(f"{label} must be an array of three numbers")
        return False
    return True


def check_resource_path(
    value: Any,
    label: str,
    root: Path,
    errors: list[str],
) -> None:
    if not isinstance(value, str) or not value.startswith("res://"):
        errors.append(f"{label} must be a res:// path")
        return
    if not (root / value.removeprefix("res://")).exists():
        errors.append(f"{label} references missing file '{value}'")


def load_json(path: Path, errors: list[str]) -> Any:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        errors.append(f"{path}: file not found")
    except json.JSONDecodeError as exc:
        errors.append(f"{path}: invalid JSON: {exc}")
    except OSError as exc:
        errors.append(f"{path}: cannot read file: {exc}")
    return None


def check_object(
    data: Any,
    required: set[str],
    allowed: set[str],
    label: str,
    errors: list[str],
) -> bool:
    if not isinstance(data, dict):
        errors.append(f"{label}: expected an object")
        return False
    for key in sorted(required - data.keys()):
        errors.append(f"{label}: missing required field '{key}'")
    for key in sorted(data.keys() - allowed):
        errors.append(f"{label}: unknown field '{key}'")
    return True


def validate_rig(path: Path, errors: list[str]) -> set[str] | None:
    data = load_json(path, errors)
    if data is None:
        return None
    if not check_object(data, RIG_REQUIRED, RIG_ALLOWED, str(path), errors):
        return None

    if data.get("schema_version") != SCHEMA_VERSION:
        errors.append(f"{path}: schema_version must be {SCHEMA_VERSION}")
    if not isinstance(data.get("id"), str) or data.get("id") != path.stem:
        errors.append(f"{path}: rig id must match file name '{path.stem}'")
    if not isinstance(data.get("version"), str) or not SEMVER_RE.match(str(data.get("version"))):
        errors.append(f"{path}: version must be semantic version x.y.z")

    skeleton = data.get("skeleton")
    bones: set[str] = set()
    if not isinstance(skeleton, dict):
        errors.append(f"{path}: skeleton must be an object")
    else:
        root = skeleton.get("root")
        bone_list = skeleton.get("bones")
        if not isinstance(root, str) or not root:
            errors.append(f"{path}: skeleton.root must be a non-empty string")
        if not isinstance(bone_list, list) or not bone_list:
            errors.append(f"{path}: skeleton.bones must be a non-empty list")
        else:
            for bone in bone_list:
                if not isinstance(bone, str) or not bone:
                    errors.append(f"{path}: skeleton.bones must contain only strings")
                elif bone in bones:
                    errors.append(f"{path}: duplicate bone '{bone}'")
                else:
                    bones.add(bone)
            if isinstance(root, str) and root not in bones:
                errors.append(f"{path}: skeleton.root '{root}' is not in skeleton.bones")

    anchors = data.get("anchors")
    if not isinstance(anchors, dict):
        errors.append(f"{path}: anchors must be an object")
    else:
        for name, bone in anchors.items():
            if not isinstance(bone, str) or bone not in bones:
                errors.append(f"{path}: anchor '{name}' references unknown bone '{bone}'")

    license_data = data.get("license")
    if not isinstance(license_data, dict):
        errors.append(f"{path}: license must be an object")
    else:
        for key in ("content_license", "author", "source"):
            if not isinstance(license_data.get(key), str) or not license_data[key].strip():
                errors.append(f"{path}: license.{key} must be a non-empty string")

    return bones


def validate_box_map(
    data: Any,
    label: str,
    bones: set[str],
    errors: list[str],
) -> set[str]:
    if not isinstance(data, dict) or not data:
        errors.append(f"{label} must be a non-empty object")
        return set()

    ids: set[str] = set()
    for box_id, box in data.items():
        prefix = f"{label}.{box_id}"
        if not isinstance(box_id, str) or not ID_RE.match(box_id):
            errors.append(f"{label}: invalid box id '{box_id}'")
            continue
        if box_id in ids:
            errors.append(f"{label}: duplicate box id '{box_id}'")
        ids.add(box_id)

        if not check_object(box, {"shape"}, BOX_ALLOWED, prefix, errors):
            continue

        shape = box.get("shape")
        if shape not in {"box", "sphere", "capsule"}:
            errors.append(f"{prefix}: shape must be box, sphere, or capsule")
            continue

        bone = box.get("bone")
        if bone is not None:
            if not isinstance(bone, str) or bone not in bones:
                errors.append(f"{prefix}: unknown bone '{bone}'")

        offset = box.get("offset")
        if offset is not None:
            if not (isinstance(offset, list) and len(offset) == 3 and all(is_number(v) for v in offset)):
                errors.append(f"{prefix}: offset must be [x, y, z] numbers")

        if shape == "box":
            size = box.get("size")
            if not (isinstance(size, list) and len(size) == 3 and all(is_number(v) and v > 0 for v in size)):
                errors.append(f"{prefix}: box size must be three positive numbers")
        elif shape == "sphere":
            radius = box.get("radius")
            if not is_number(radius) or radius <= 0:
                errors.append(f"{prefix}: sphere radius must be a positive number")
        elif shape == "capsule":
            radius = box.get("radius")
            height = box.get("height")
            if not is_number(radius) or radius <= 0:
                errors.append(f"{prefix}: capsule radius must be a positive number")
            if not is_number(height) or height <= 0:
                errors.append(f"{prefix}: capsule height must be a positive number")

    return ids


def validate_character(
    path: Path,
    root: Path,
    expected_dir_name: str | None,
    errors: list[str],
) -> dict[str, Any] | None:
    data = load_json(path, errors)
    if data is None:
        return None
    if not check_object(data, TOP_LEVEL_REQUIRED, TOP_LEVEL_ALLOWED, str(path), errors):
        return None

    if data.get("schema_version") != SCHEMA_VERSION:
        errors.append(f"{path}: schema_version must be {SCHEMA_VERSION}")

    char_id = data.get("id")
    if not isinstance(char_id, str) or not ID_RE.match(char_id):
        errors.append(f"{path}: id must be lowercase snake_case")
    elif expected_dir_name is not None and char_id != expected_dir_name:
        errors.append(f"{path}: id '{char_id}' must match directory name '{expected_dir_name}'")

    version = data.get("version")
    if not isinstance(version, str) or not SEMVER_RE.match(version):
        errors.append(f"{path}: version must be semantic version x.y.z")

    for field in ("display_name", "description", "status"):
        if not isinstance(data.get(field), str) or not data[field].strip():
            errors.append(f"{path}: {field} must be a non-empty string")

    tags = data.get("tags")
    if not (isinstance(tags, list) and all(isinstance(tag, str) for tag in tags)):
        errors.append(f"{path}: tags must be a list of strings")

    rig_id = data.get("rig")
    rig_path = root / "content" / "rigs" / f"{rig_id}.json" if isinstance(rig_id, str) else None
    bones: set[str] | None = None
    if rig_path is None:
        errors.append(f"{path}: rig must be a string")
    elif not rig_path.exists():
        errors.append(f"{path}: rig '{rig_id}' does not exist at {rig_path}")
    else:
        bones = validate_rig(rig_path, errors)
    if bones is None:
        bones = set()

    visuals = data.get("visuals")
    if not isinstance(visuals, dict):
        errors.append(f"{path}: visuals must be an object")
    else:
        check_object(
            visuals, VISUALS_REQUIRED, VISUALS_ALLOWED, f"{path}: visuals", errors
        )
        for key in VISUALS_REQUIRED:
            if key in visuals and visuals[key] is not None and not isinstance(visuals[key], str):
                errors.append(f"{path}: visuals.{key} must be a string or null")
        for key in ("model", "materials", "animation_set"):
            if isinstance(visuals.get(key), str) and visuals[key]:
                check_resource_path(visuals[key], f"{path}: visuals.{key}", root, errors)

        attachments = visuals.get("attachments")
        if attachments is not None:
            if not isinstance(attachments, dict):
                errors.append(f"{path}: visuals.attachments must be an object")
            else:
                for attachment_id, attachment in attachments.items():
                    prefix = f"{path}: visuals.attachments.{attachment_id}"
                    if not isinstance(attachment_id, str) or not ID_RE.match(attachment_id):
                        errors.append(f"{prefix}: attachment id must be lowercase snake_case")
                    if not check_object(
                        attachment,
                        ATTACHMENT_REQUIRED,
                        ATTACHMENT_ALLOWED,
                        prefix,
                        errors,
                    ):
                        continue
                    check_resource_path(
                        attachment.get("model"), f"{prefix}.model", root, errors
                    )
                    bone = attachment.get("bone")
                    if not isinstance(bone, str) or bone not in bones:
                        errors.append(f"{prefix}.bone must reference a rig bone")
                    check_vector3(
                        attachment.get("position"), f"{prefix}.position", errors
                    )
                    check_vector3(
                        attachment.get("rotation_degrees"),
                        f"{prefix}.rotation_degrees",
                        errors,
                    )

        base_pose = visuals.get("base_pose")
        if base_pose is not None:
            if not isinstance(base_pose, list):
                errors.append(f"{path}: visuals.base_pose must be an array")
            else:
                for index, entry in enumerate(base_pose):
                    prefix = f"{path}: visuals.base_pose[{index}]"
                    if not check_object(
                        entry, BASE_POSE_REQUIRED, BASE_POSE_ALLOWED, prefix, errors
                    ):
                        continue
                    bone = entry.get("bone")
                    if not isinstance(bone, str) or bone not in bones:
                        errors.append(f"{prefix}.bone must reference a rig bone")
                    if check_vector3(entry.get("axis"), f"{prefix}.axis", errors):
                        if all(abs(float(component)) < 0.000001 for component in entry["axis"]):
                            errors.append(f"{prefix}.axis must not be zero")
                    if not is_number(entry.get("degrees")):
                        errors.append(f"{prefix}.degrees must be a number")

    stats = data.get("stats")
    if not isinstance(stats, dict) or not stats:
        errors.append(f"{path}: stats must be a non-empty object")
    else:
        for name, value in stats.items():
            if not is_number(value):
                errors.append(f"{path}: stats.{name} must be a number")

    budget = data.get("budget")
    budget_total: float | None = None
    if not isinstance(budget, dict):
        errors.append(f"{path}: budget must be an object")
    else:
        check_object(budget, {"total"}, {"total"}, f"{path}: budget", errors)
        total = budget.get("total")
        if not is_number(total) or total <= 0:
            errors.append(f"{path}: budget.total must be a positive number")
        else:
            budget_total = float(total)

    boxes_raw = data.get("hitboxes")
    hitbox_ids = validate_box_map(boxes_raw, f"{path}: hitboxes", bones, errors)
    hurtbox_ids = validate_box_map(
        data.get("hurtboxes"), f"{path}: hurtboxes", bones, errors
    )
    if not hitbox_ids:
        errors.append(f"{path}: at least one hitbox is required")
    if not hurtbox_ids:
        errors.append(f"{path}: at least one hurtbox is required")

    modules = data.get("modules")
    module_ids: set[str] = set()
    active_module_ids: set[str] = set()
    module_costs: dict[str, float] = {}
    module_categories: dict[str, str] = {}
    if not isinstance(modules, dict):
        errors.append(f"{path}: modules must be an object")
    else:
        check_object(
            modules, {"attack", "defense", "passive"},
            {"attack", "defense", "passive"}, f"{path}: modules", errors
        )
        for category in ("attack", "defense", "passive"):
            entries = modules.get(category)
            if not isinstance(entries, list):
                errors.append(f"{path}: modules.{category} must be a list")
                continue
            if category in ("attack", "defense") and not entries:
                errors.append(f"{path}: modules.{category} must not be empty")
            for index, module in enumerate(entries):
                prefix = f"{path}: modules.{category}[{index}]"
                if not check_object(module, MODULE_REQUIRED, MODULE_ALLOWED, prefix, errors):
                    continue
                module_id = module.get("id")
                if not isinstance(module_id, str) or not ID_RE.match(module_id):
                    errors.append(f"{prefix}: id must be lowercase snake_case")
                elif module_id in module_ids:
                    errors.append(f"{prefix}: duplicate module id '{module_id}'")
                else:
                    module_ids.add(module_id)
                    module_categories[module_id] = category
                    if category in ("attack", "defense"):
                        active_module_ids.add(module_id)

                if not isinstance(module.get("kind"), str) or not module["kind"].strip():
                    errors.append(f"{prefix}: kind must be a non-empty string")
                cost = module.get("cost")
                if not is_number(cost) or cost < 0:
                    errors.append(f"{prefix}: cost must be a non-negative number")
                elif isinstance(module_id, str) and module_id not in module_costs:
                    module_costs[module_id] = float(cost)
                if not isinstance(module.get("params"), dict):
                    errors.append(f"{prefix}: params must be an object")
                hitbox_ref = module.get("hitbox")
                if hitbox_ref is not None and hitbox_ref not in hitbox_ids:
                    errors.append(f"{prefix}: hitbox '{hitbox_ref}' is not defined")

    skills = data.get("skills")
    skill_ids: set[str] = set()
    used_slots: set[int] = set()
    referenced_modules: set[str] = set()
    if not isinstance(skills, list) or not skills:
        errors.append(f"{path}: skills must be a non-empty list")
    else:
        for index, skill in enumerate(skills):
            prefix = f"{path}: skills[{index}]"
            if not check_object(skill, SKILL_REQUIRED, SKILL_ALLOWED, prefix, errors):
                continue
            skill_id = skill.get("id")
            if not isinstance(skill_id, str) or not ID_RE.match(skill_id):
                errors.append(f"{prefix}: id must be lowercase snake_case")
            elif skill_id in skill_ids:
                errors.append(f"{prefix}: duplicate skill id '{skill_id}'")
            else:
                skill_ids.add(skill_id)

            slot = skill.get("slot")
            if not isinstance(slot, int) or isinstance(slot, bool) or slot <= 0:
                errors.append(f"{prefix}: slot must be a positive integer")
            elif slot in used_slots:
                errors.append(f"{prefix}: duplicate slot {slot}")
            else:
                used_slots.add(slot)

            module_ref = skill.get("module")
            if not isinstance(module_ref, str) or module_ref not in module_ids:
                errors.append(f"{prefix}: module '{module_ref}' is not defined")
            else:
                if module_categories.get(module_ref) == "passive":
                    errors.append(f"{prefix}: passive module '{module_ref}' cannot be an active skill")
                referenced_modules.add(module_ref)

            cooldown = skill.get("cooldown")
            if not is_number(cooldown) or cooldown < 0:
                errors.append(f"{prefix}: cooldown must be a non-negative number")

    for module_id in sorted(active_module_ids - referenced_modules):
        errors.append(f"{path}: active module '{module_id}' is not referenced by any skill")

    for field in ("vfx", "sfx"):
        mapping = data.get(field)
        if not isinstance(mapping, dict):
            errors.append(f"{path}: {field} must be an object")
            continue
        for skill_id in sorted(skill_ids - mapping.keys()):
            errors.append(f"{path}: {field} is missing an entry for skill '{skill_id}'")
        for key in sorted(mapping.keys() - skill_ids):
            errors.append(f"{path}: {field} has an entry for unknown skill '{key}'")
        for key, value in mapping.items():
            if value is not None and not isinstance(value, str):
                errors.append(f"{path}: {field}.{key} must be a string or null")

    license_data = data.get("license")
    if not isinstance(license_data, dict):
        errors.append(f"{path}: license must be an object")
    else:
        for key in ("content_license", "author", "source"):
            if not isinstance(license_data.get(key), str) or not license_data[key].strip():
                errors.append(f"{path}: license.{key} must be a non-empty string")

    used = sum(module_costs.values())
    if budget_total is not None and used > budget_total:
        errors.append(f"{path}: module cost {used:g} exceeds budget {budget_total:g}")

    return {
        "id": char_id if isinstance(char_id, str) else path.parent.name,
        "cost": used,
        "budget": budget_total,
        "modules": len(module_ids),
        "skills": len(skill_ids),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Validate CharacterData v0.1 packages.")
    parser.add_argument(
        "files",
        nargs="*",
        help="Specific character.json files. Defaults to content/characters/*/character.json.",
    )
    args = parser.parse_args(argv)

    if args.files:
        paths = [Path(item).resolve() for item in args.files]
        explicit = True
    else:
        paths = sorted((REPO_ROOT / "content" / "characters").glob("*/character.json"))
        explicit = False

    if not paths:
        print("No character packages found.", file=sys.stderr)
        return 1

    total_errors = 0
    for path in paths:
        errors: list[str] = []
        expected = None if explicit else path.parent.name
        info = validate_character(path, REPO_ROOT, expected, errors)
        if errors:
            total_errors += len(errors)
            print(f"FAIL {path}")
            for error in errors:
                print(f"  - {error}")
        elif info is not None:
            budget = info["budget"]
            budget_text = f"{budget:g}" if budget is not None else "?"
            print(
                f"OK   {info['id']}: modules={info['modules']} "
                f"skills={info['skills']} budget={info['cost']:g}/{budget_text}"
            )

    print(
        f"\nChecked {len(paths)} character package(s): "
        f"{'PASS' if total_errors == 0 else 'FAIL'} ({total_errors} error(s))"
    )
    return 1 if total_errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
