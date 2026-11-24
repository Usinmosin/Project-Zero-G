#!/usr/bin/env python3
"""把“按动画命名的 PNG 序列”打包成 Godot 4 的 SpriteFrames .tres。

用法：
  python tools/build_sprite_frames.py \
    --input sprites/weapons/my_rifle \
    --output data/weapons/frames/my_rifle_frames.tres \
    --fps idle=6,fire=12,reload=8

命名：
  idle_01.png idle_02.png ...   或   idle1.png idle2.png ...
  fire_01.png ...
  reload_01.png ...
  reload_empty_01.png ...
  reload_tactical_01.png ...
  reload_stage_1_01.png ...
  reload_stage_2_01.png ...
  aim_01.png ...
  单帧也可以直接 idle.png

规则：
  - 同一动画的帧必须同尺寸；
  - idle / reload* / aim 默认循环，fire 默认不循环；
  - 输出文件可以直接拖进 WeaponData.sprite_frames。
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

LOOP_DEFAULT = {"idle", "aim", "walk", "run", "reload", "reload_empty",
                "reload_tactical", "reload_stage_1", "reload_stage_2"}
ORDER = ["idle", "aim", "walk", "run", "fire", "melee", "reload",
         "reload_empty", "reload_tactical", "reload_stage_1", "reload_stage_2"]


def parse_fps(raw: str) -> dict[str, float]:
    out: dict[str, float] = {}
    if not raw:
        return out
    for part in raw.split(","):
        if "=" not in part:
            continue
        name, value = part.split("=", 1)
        try:
            out[name.strip()] = float(value)
        except ValueError:
            pass
    return out


def parse_alias(raw: str) -> dict[str, str]:
    out: dict[str, str] = {}
    if not raw:
        return out
    for part in raw.split(","):
        if "=" not in part:
            continue
        src, dst = part.split("=", 1)
        out[src.strip()] = dst.strip()
    return out


def animation_name(stem: str) -> str:
    # reload_stage_1_01 -> reload_stage_1 ; idle1 -> idle ; fire_02 -> fire
    m = re.match(r"^(.*?)(?:[_-]?\d+)?$", stem)
    return (m.group(1) if m else stem).rstrip("_-")


def collect(input_dir: Path, exclude: set[str]) -> dict[str, list[Path]]:
    groups: dict[str, list[Path]] = {}
    for path in sorted(input_dir.glob("*.png")):
        if path.name.endswith(".import") or path.stem in exclude:
            continue
        name = animation_name(path.stem)
        groups.setdefault(name, []).append(path)
    for files in groups.values():
        files.sort(key=lambda p: p.name)
    return groups


def build_tres(groups: dict[str, list[Path]], root: Path, fps_map: dict[str, float], alias: dict[str, str]) -> str:
    lines = ["[gd_resource type=\"SpriteFrames\" format=3]", ""]
    ids: dict[Path, str] = {}
    idx = 1
    for name in sorted(groups, key=lambda n: (ORDER.index(n) if n in ORDER else 99, n)):
        for path in groups[name]:
            if path in ids:
                continue
            rel = path.relative_to(root).as_posix()
            rid = f"{idx}_frame"
            ids[path] = rid
            idx += 1
            lines.append(f'[ext_resource type="Texture2D" path="res://{rel}" id="{rid}"]')
    lines.append("")
    lines.append("[resource]")
    lines.append("animations = [")
    names = sorted(groups, key=lambda n: (ORDER.index(n) if n in ORDER else 99, n))
    for ai, name in enumerate(names):
        files = groups[name]
        anim_name = alias.get(name, name)
        fps = fps_map.get(name, fps_map.get(anim_name, 8.0))
        duration = 1.0 / max(fps, 0.1)
        loop = "true" if anim_name in LOOP_DEFAULT else "false"
        lines.append("{")
        lines.append('"frames": [')
        for fi, path in enumerate(files):
            comma = "," if fi < len(files) - 1 else ""
            lines.append('{')
            lines.append(f'"duration": {duration:.6g},')
            lines.append(f'"texture": ExtResource("{ids[path]}")')
            lines.append('}' + comma)
        lines.append('],')
        lines.append(f'"loop": {loop},')
        lines.append(f'"name": &"{anim_name}",')
        lines.append(f'"speed": {fps:.6g}')
        lines.append('}' + ("," if ai < len(names) - 1 else ""))
    lines.append("]")
    lines.append("")
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True, help="帧目录，例如 sprites/weapons/my_rifle")
    ap.add_argument("--output", required=True, help="输出 .tres，例如 data/weapons/frames/my_rifle_frames.tres")
    ap.add_argument("--fps", default="", help="每动画帧率，如 idle=6,fire=12")
    ap.add_argument("--alias", default="", help="动画改名，如 attack=fire")
    ap.add_argument("--exclude", default="icon", help="跳过的文件名（逗号分隔），默认 icon")
    ap.add_argument("--root", default=".", help="项目根目录（默认当前目录）")
    args = ap.parse_args()

    root = Path(args.root).resolve()
    input_dir = (root / args.input).resolve() if not Path(args.input).is_absolute() else Path(args.input)
    output = (root / args.output).resolve() if not Path(args.output).is_absolute() else Path(args.output)

    if not input_dir.is_dir():
        print(f"输入目录不存在：{input_dir}", file=sys.stderr)
        return 1
    groups = collect(input_dir, {s.strip() for s in args.exclude.split(",") if s.strip()})
    if not groups:
        print(f"{input_dir} 里没有 PNG 帧", file=sys.stderr)
        return 1

    # 尺寸一致性检查
    from PIL import Image
    for name, files in groups.items():
        sizes = {Image.open(p).size for p in files}
        if len(sizes) > 1:
            print(f"[warn] 动画 {name} 帧尺寸不一致：{sizes}", file=sys.stderr)
        print(f"{name}: {len(files)} 帧  {sorted(sizes)}")

    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(build_tres(groups, root, parse_fps(args.fps), parse_alias(args.alias)), encoding="utf-8", newline="\n")
    print(f"已写入 {output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
