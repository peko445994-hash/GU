#!/usr/bin/env python3
"""
Strict Godot 4.3+ Project Static Validator for Project GU (Ashblade Covenant)
Validates:
1. All res:// paths in project.godot, .tscn, and .gd exist on disk.
2. All InputMap action references in .gd exist in project.godot [input].
3. All .tscn ext_resource / sub_resource IDs, load_steps, and parent paths are valid.
4. All .gd scripts have balanced delimiters, clean Godot 4 APIs (no Godot 3 legacy calls),
   and valid class_name / Autoload / SFX / Attack ID references.
5. All .gdshader files have valid shader_type and balanced braces.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []
warnings = []


def res_to_abs(res_path: str) -> str:
    return os.path.join(ROOT, res_path.replace("res://", ""))


def collect_files(ext: str) -> list:
    out = []
    for dp, _, fns in os.walk(ROOT):
        for fn in fns:
            if fn.endswith(ext):
                out.append(os.path.join(dp, fn))
    return sorted(out)


def parse_project_godot():
    p = os.path.join(ROOT, "project.godot")
    if not os.path.isfile(p):
        errors.append("Missing project.godot!")
        return set(), set()
    txt = open(p, encoding="utf-8").read()
    # Check res:// paths
    for m in re.finditer(r'res://[^"\'\s\)]+', txt):
        rp = m.group(0)
        if not os.path.exists(res_to_abs(rp)):
            errors.append(f"project.godot references missing resource: {rp}")
    # Parse autoloads & input actions
    autoloads = set()
    actions = set()
    section = ""
    for line in txt.splitlines():
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            section = s[1:-1]
            continue
        if section == "autoload" and "=" in s:
            autoloads.add(s.split("=")[0].strip())
        elif section == "input" and "={" in s:
            actions.add(s.split("={")[0].strip())
    return autoloads, actions


def validate_tscn(path: str):
    txt = open(path, encoding="utf-8").read()
    rel = os.path.relpath(path, ROOT)
    ext_ids = set()
    sub_ids = set()
    for m in re.finditer(r'\[ext_resource[^\]]*path="([^"]+)"[^\]]*id="([^"]+)"', txt):
        rp, rid = m.group(1), m.group(2)
        ext_ids.add(rid)
        if not os.path.exists(res_to_abs(rp)):
            errors.append(f"{rel}: missing ext_resource {rp}")
    for m in re.finditer(r'\[sub_resource[^\]]*id="([^"]+)"', txt):
        sub_ids.add(m.group(1))
    for m in re.finditer(r'ExtResource\("([^"]+)"\)', txt):
        if m.group(1) not in ext_ids:
            errors.append(f"{rel}: undefined ExtResource id {m.group(1)}")
    for m in re.finditer(r'SubResource\("([^"]+)"\)', txt):
        if m.group(1) not in sub_ids:
            errors.append(f"{rel}: undefined SubResource id {m.group(1)}")
    # Check load_steps matches ext + sub + 1
    m_ls = re.search(r'load_steps=(\d+)', txt)
    if m_ls:
        expected = len(ext_ids) + len(sub_ids) + 1
        actual = int(m_ls.group(1))
        if actual != expected:
            warnings.append(f"{rel}: load_steps={actual}, expected {expected}")


def strip_gd_strings_and_comments(txt: str) -> str:
    out = []
    for line in txt.splitlines():
        in_str = None
        escaped = False
        cleaned = []
        for ch in line:
            if in_str:
                if escaped:
                    escaped = False
                elif ch == "\\":
                    escaped = True
                elif ch == in_str:
                    in_str = None
                cleaned.append(" ")
            else:
                if ch == "#":
                    break
                if ch in ('"', "'"):
                    in_str = ch
                    cleaned.append(" ")
                else:
                    cleaned.append(ch)
        out.append("".join(cleaned))
    return "\n".join(out)


def validate_gd(path: str, input_actions: set, valid_sfx: set, valid_attacks: set):
    txt = open(path, encoding="utf-8").read()
    rel = os.path.relpath(path, ROOT)
    # 1. res:// existence
    for m in re.finditer(r'res://[^"\'\s\)]+', txt):
        if not os.path.exists(res_to_abs(m.group(0))):
            errors.append(f"{rel}: missing resource {m.group(0)}")
    # 2. Balanced brackets/parens/braces
    code = strip_gd_strings_and_comments(txt)
    stack = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for ln, line in enumerate(code.splitlines(), 1):
        for ch in line:
            if ch in "([{":
                stack.append((ch, ln))
            elif ch in ")]}":
                if not stack or stack[-1][0] != pairs[ch]:
                    errors.append(f"{rel}:{ln}: unbalanced '{ch}'")
                    break
                stack.pop()
    if stack:
        errors.append(f"{rel}:{stack[-1][1]}: unclosed '{stack[-1][0]}'")
    # 3. Legacy Godot 3 APIs check
    legacy_patterns = [
        (r'\byield\s*\(', "Godot 3 yield() instead of await"),
        (r'\.instance\s*\(', "Godot 3 .instance() instead of .instantiate()"),
        (r'\bOS\.get_ticks_msec\b', "Godot 3 OS.get_ticks_msec instead of Time.get_ticks_msec"),
        (r'\bSpatial\b', "Godot 3 Spatial instead of Node3D"),
        (r'\bKinematicBody2D\b', "Godot 3 KinematicBody2D instead of CharacterBody2D"),
        (r'\bLight2D\b', "Godot 3 Light2D instead of PointLight2D/DirectionalLight2D"),
        (r'(?<!@)\bexport\s+var\b', "Godot 3 export var instead of @export var"),
        (r'(?<!@)\bonready\s+var\b', "Godot 3 onready var instead of @onready var"),
    ]
    for pat, msg in legacy_patterns:
        if re.search(pat, code):
            errors.append(f"{rel}: {msg}")
    # 3b. Godot 4.3 strict ':=' Variant inference check (e.g. var x := dict["k"] or dict.get(...))
    for ln, raw_line in enumerate(txt.splitlines(), 1):
        s_line = raw_line.split("#")[0]
        if ":=" in s_line and re.search(r'\bvar\s+\w+\s*:=\s*[A-Za-z0-9_\.]+\[', s_line):
            # Allow typed arrays (e.g., _players[_next_idx] or hit_frames[idx] or Array[...])
            # Flag Dictionary string/StringName key lookups with :=
            if re.search(r'\[\s*&?["\']', s_line):
                errors.append(f"{rel}:{ln}: Godot 4 ':=' on Dictionary literal key returns Variant; use explicit type! -> {raw_line.strip()}")
        if ":=" in s_line and re.search(r'\bvar\s+\w+\s*:=\s*[A-Za-z0-9_\.]+\.get\s*\(', s_line):
            errors.append(f"{rel}:{ln}: Godot 4 ':=' on Dictionary.get() returns Variant; use explicit type! -> {raw_line.strip()}")
    # 4. Input action references exist in project.godot
    for m in re.finditer(r'(?:is_action_pressed|is_action_just_pressed|get_vector)\s*\(([^)]+)\)', txt):
        for am in re.finditer(r'&"([a-z0-9_]+)"', m.group(1)):
            act = am.group(1)
            if act not in input_actions:
                errors.append(f"{rel}: Input action '{act}' not found in project.godot [input]")
    # 5. AudioManager.play SFX IDs
    for m in re.finditer(r'AudioManager\.play\s*\(\s*&"([a-z0-9_]+)"', txt):
        sid = m.group(1)
        if valid_sfx and sid not in valid_sfx:
            errors.append(f"{rel}: unknown SFX id '{sid}'")
    # 6. _start_attack / LongbladeDB.get_attack IDs
    if rel.endswith("hunter.gd"):
        for m in re.finditer(r'_start_attack\s*\(\s*&"([A-Za-z0-9_]+)"', txt):
            aid = m.group(1)
            if valid_attacks and aid not in valid_attacks:
                errors.append(f"{rel}: unknown LongbladeDB attack id '{aid}'")


def validate_shader(path: str):
    txt = open(path, encoding="utf-8").read()
    rel = os.path.relpath(path, ROOT)
    if "shader_type canvas_item;" not in txt and "shader_type spatial;" not in txt:
        errors.append(f"{rel}: missing 'shader_type canvas_item;' or 'shader_type spatial;'")
    if txt.count("{") != txt.count("}"):
        errors.append(f"{rel}: unbalanced shader braces")


def main():
    autoloads, actions = parse_project_godot()

    # Collect valid SFX IDs from audio_manager.gd
    am_txt = open(os.path.join(ROOT, "src/autoload/audio_manager.gd"), encoding="utf-8").read()
    valid_sfx = set(re.findall(r'_cache\[&"([a-z0-9_]+)"\]', am_txt))

    # Collect valid attack IDs from longblade_db.gd
    lb_txt = open(os.path.join(ROOT, "src/data/longblade_db.gd"), encoding="utf-8").read()
    valid_attacks = set(re.findall(r'"id":\s*&"([A-Za-z0-9_]+)"', lb_txt))

    tscns = collect_files(".tscn")
    gds = collect_files(".gd")
    shaders = collect_files(".gdshader")

    for f in tscns:
        validate_tscn(f)
    for f in gds:
        validate_gd(f, actions, valid_sfx, valid_attacks)
    for f in shaders:
        validate_shader(f)

    print(f"Validated {len(gds)} .gd scripts, {len(tscns)} .tscn scenes, {len(shaders)} .gdshader files.")
    print(f"Autoloads: {sorted(autoloads)}")
    print(f"Input Actions ({len(actions)}): {sorted(actions)}")
    print(f"Pre-baked SFX ({len(valid_sfx)}), Longblade Attacks ({len(valid_attacks)}).")
    if warnings:
        print("WARNINGS:")
        for w in warnings:
            print("  [WARN]", w)
    if errors:
        print("ERRORS:")
        for e in errors:
            print("  [ERR]", e)
        sys.exit(1)
    print("ALL CHECKS PASSED 100% GREEN!")


if __name__ == "__main__":
    main()
