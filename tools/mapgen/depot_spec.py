"""仓库区（锚点坞）平面规格：生成 JSON + 平面预览图。

用法：
    python tools/mapgen/depot_spec.py
产物：
    tools/mapgen/depot_1.json
    docs/设计图/depot_1_plan.png
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT_JSON = ROOT / "tools" / "mapgen" / "depot_1.json"
OUT_PNG = ROOT / "docs" / "设计图" / "depot_1_plan.png"
FOOT = (-40, 40, -28, 28)


def room(name, x1, x2, z1, z2, h, floor):
    return {"name": name, "x1": x1, "x2": x2, "z1": z1, "z2": z2, "height": h, "floor": floor}


ROOMS = [
    room("装卸月台", -40, -16, 12, 28, 7.0, "dock"),
    room("保税仓西区", -40, -16, -14, 12, 6.0, "industrial"),
    room("海关", -40, -16, -28, -14, 4.0, "clinic"),
    room("保税仓北区", -16, 40, -28, -8, 6.0, "industrial"),
    room("集装箱场", -16, 16, -8, 20, 9.0, "warm"),
    room("冷库", 16, 40, -8, 16, 5.5, "cold"),
    room("维修 / 发电", 16, 40, 16, 28, 4.5, "dock"),
    room("南装卸廊", -16, 16, 20, 28, 5.0, "dock"),
]


def op(axis, fixed, start, end, kind="open", name=""):
    return {"axis": axis, "fixed": fixed, "start": start, "end": end,
            "kind": kind, "name": name, "height": 2.4 if kind == "door" else 2.6}


OPENINGS = [
    op("z", 12, -34, -32, "door", "月台内门"),
    op("x", -16, 15, 19),
    op("x", -16, 23, 27),
    op("x", -16, 6, 10),
    op("z", -14, -30, -28, "door", "海关门"),
    op("x", -16, -12, -8),
    op("x", -16, -24, -20),
    op("z", -8, -6, -2),
    op("z", -8, 6, 10),
    op("z", -8, 24, 26, "door", "冷库门"),
    op("x", 16, 8, 12),
    op("z", 20, -6, -2),
    op("z", 16, 28, 30, "door", "冷库后门"),
    op("x", 16, 22, 26),
]

BULKHEADS = []

MEZZANINES = [
    {"id": "YardCatwalk", "x1": -16, "x2": 16, "z1": -8, "z2": -6, "y": 2.8, "thickness": 0.2,
     "stairs": [
         {"x1": -16, "x2": -14, "z1": -6, "z2": 3},
         {"x1": 14, "x2": 16, "z1": -6, "z2": 3},
     ]},
    {"id": "Office", "x1": -12, "x2": -4, "z1": -26, "z2": -20, "y": 2.8, "thickness": 0.2,
     "stair": {"x1": -10, "x2": -8, "z1": -20, "z2": -13}},
]


def prop(name, x, z, w, d, h, mat="cover", y=0.0, rot=0, collision=True):
    return {"name": name, "x": x, "z": z, "w": w, "d": d, "h": h,
            "mat": mat, "y": y, "rot": rot, "collision": collision}


PROPS = [
    # 月台
    prop("泊位 1", -36, 26, 3, 2, 1.2),
    prop("泊位 2", -28, 26, 3, 2, 1.2),
    prop("泊位 3", -20, 26, 3, 2, 1.2),
    prop("叉车", -30, 22, 2, 3, 2.0, "metal"),
    prop("货箱 D1", -38, 14, 2, 2, 2.0, "container"),
    prop("货箱 D2", -18, 26, 2, 2, 1.5, "container"),
    # 保税仓西区
    prop("货架 W1", -34, -10, 8, 1, 3.0, "metal"),
    prop("货架 W2", -34, -6, 8, 1, 3.0, "metal"),
    prop("货架 W3", -34, -2, 8, 1, 3.0, "metal"),
    prop("货架 W4", -34, 2, 8, 1, 3.0, "metal"),
    prop("办公桌 W", -20, -10, 2, 1, 1.0),
    # 海关
    prop("查验台", -24, -16, 4, 1, 1.1),
    prop("扫描门", -30, -18, 1, 0.5, 2.2, "metal"),
    prop("武器柜 C", -38, -26, 1, 2, 2.0, "metal"),
    prop("海关货箱", -18, -26, 2, 2, 1.5, "container"),
    # 保税仓北区
    prop("货架 N1", -8, -24, 10, 1, 3.0, "metal"),
    prop("货架 N2", -8, -20, 10, 1, 3.0, "metal"),
    prop("货架 N3", 8, -24, 10, 1, 3.0, "metal"),
    prop("货架 N4", 8, -20, 10, 1, 3.0, "metal"),
    prop("货架 N5", 0, -12, 10, 1, 3.0, "metal"),
    prop("保税笼北", 29, -26, 10, 0.15, 3.0, "metal"),
    prop("保税笼西", 24, -23, 0.15, 6, 3.0, "metal"),
    prop("保税笼东", 34, -23, 0.15, 6, 3.0, "metal"),
    prop("冷柜 N", 14, -26, 3, 1.5, 2.0, "cold"),
    # 集装箱场：两排 6m 货柜，形成 3.6m 宽货柜巷
    prop("货柜 1", -10.5, -2.8, 6, 2.4, 2.6, "container"),
    prop("货柜 3", 3.5, -2.8, 6, 2.4, 2.6, "container"),
    prop("货柜 4", 10.5, -2.8, 6, 2.4, 5.2, "container"),
    prop("货柜 5", -10.5, 3.2, 6, 2.4, 5.2, "container"),
    prop("货柜 7", 3.5, 3.2, 6, 2.4, 5.2, "container"),
    prop("货柜 8", 10.5, 3.2, 6, 2.4, 2.6, "container"),
    prop("货柜 9", -7, 9.2, 6, 2.4, 2.6, "container"),
    prop("货柜 10", 0, 9.2, 6, 2.4, 5.2, "container"),
    prop("货柜 11", 7, 9.2, 6, 2.4, 2.6, "container"),
    prop("货柜 12", -10.5, 15.2, 6, 2.4, 2.6, "container"),
    prop("货柜 13", -3.5, 15.2, 6, 2.4, 5.2, "container"),
    prop("货柜 14", 3.5, 15.2, 6, 2.4, 2.6, "container"),
    prop("货柜 15", 10.5, 15.2, 6, 2.4, 5.2, "container"),
    prop("场中货箱", 0, 6.4, 2, 1.5, 1.2, "container"),
    # 冷库
    prop("冷库架 1", 20, 0, 1, 6, 2.5, "metal"),
    prop("冷库架 2", 24, 0, 1, 6, 2.5, "metal"),
    prop("冷库架 3", 28, 0, 1, 6, 2.5, "metal"),
    prop("冷库架 4", 32, 0, 1, 6, 2.5, "metal"),
    prop("冷冻托盘", 34, 10, 2, 2, 1.2, "cold"),
    prop("冷库货箱", 18, -4, 2, 2, 1.5, "cold"),
    # 维修 / 发电
    prop("发电机", 20, 20, 4, 3, 2.0, "metal"),
    prop("工作台 M", 24, 26, 4, 1, 1.0),
    prop("工具架 M", 30, 18, 1, 3, 2.0, "metal"),
    # 南装卸廊
    prop("传送带", 0, 24, 16, 1.5, 1.2, "metal"),
    prop("南廊货箱", -12, 22, 2, 2, 1.5, "container"),
]

LOOT = []


def loot(name, x, z, pool="basic", y=0.0, valuable=-1.0):
    LOOT.append({"type": "container", "name": name, "x": x, "z": z, "y": y,
                 "pool": pool, "valuable": valuable})


loot("月台货箱", -38, 16)
loot("月台工具箱", -20, 14)
loot("月台行李", -18, 24)
loot("货架 W1", -38, -8, "weapon")
loot("货架 W2", -38, 4, "weapon")
loot("办公柜 W", -20, -12)
loot("零件箱 W", -24, 8)
loot("海关武器柜", -38, -20, "weapon")
loot("海关弹药箱", -34, -16, "weapon")
loot("海关文件柜", -20, -24)
loot("货架 N1", -12, -24, "weapon")
loot("货架 N2", -4, -24, "weapon")
loot("货架 N3", 16, -12)
loot("保税笼", 29, -23, "highvalue")
loot("冷柜 N", 14, -24, "medical")
loot("货柜巷 1", -8, 0, "weapon")
loot("货柜巷 2", 0, 6.4)
loot("货柜巷 3", 12, 18)
loot("冷冻柜 1", 18, -2, "highvalue")
loot("冷冻柜 2", 26, 2, "highvalue")
loot("冷库药箱", 34, 10, "medical")
loot("工具柜 M", 20, 24)
loot("电源柜 M", 26, 26)
loot("南廊货箱", 6, 26)

GROUND_SPAWNS = [
    {"x": -30, "z": 20, "pool": "basic"},
    {"x": -36, "z": 0, "pool": "basic"},
    {"x": -26, "z": -22, "pool": "basic"},
    {"x": -8, "z": -14, "pool": "basic"},
    {"x": 12, "z": -22, "pool": "basic"},
    {"x": -6, "z": 4, "pool": "weapon"},
    {"x": 8, "z": 14, "pool": "basic"},
    {"x": 30, "z": 8, "pool": "medical"},
    {"x": 24, "z": 22, "pool": "basic"},
    {"x": -4, "z": 22, "pool": "basic"},
]

SPAWNS = [
    {"x": -6, "z": 6}, {"x": 8, "z": 12}, {"x": -12, "z": 18}, {"x": 4, "z": -6},
    {"x": -30, "z": -8}, {"x": -30, "z": 8},
    {"x": -6, "z": -16}, {"x": 20, "z": -14},
    {"x": 22, "z": 6}, {"x": 34, "z": 12},
    {"x": 24, "z": 22}, {"x": -24, "z": -22},
]

PATROLS = [
    {"x": -6, "z": 6}, {"x": 10, "z": 0}, {"x": -30, "z": 0}, {"x": -4, "z": -16},
    {"x": 24, "z": -12}, {"x": 26, "z": 8}, {"x": 28, "z": 22}, {"x": -12, "z": 24},
]

COVERS = [
    {"x": -10.5, "z": 0.2}, {"x": 3.5, "z": 6.6}, {"x": 0, "z": 12.8},
    {"x": -34, "z": 4.6}, {"x": -8, "z": -22.6}, {"x": 14, "z": -22.6},
    {"x": 20, "z": 4}, {"x": 34, "z": 6}, {"x": 20, "z": 22.8}, {"x": 0, "z": 24.9},
]

EXTRACTS = [
    {"name": "海关货梯", "x": -36, "z": -24, "y": 0.0},
    {"name": "维修转运口", "x": 34, "z": 24, "y": 0.0},
]

FIXED_ENEMIES = [
    {"name": "海关炮塔", "enemy": "res://data/enemies/turret_scav.tres", "x": -28, "z": -20},
]

SIGNS = [
    {"text": "装卸月台", "x": -34, "y": 3.2, "z": 14, "size": 48, "color": "#ffe6c0"},
    {"text": "集装箱场", "x": 0, "y": 4.2, "z": 18, "size": 56, "color": "#ffe8c2"},
    {"text": "保税仓西区", "x": -34, "y": 3.4, "z": 10, "size": 40, "color": "#dfe9ff"},
    {"text": "保税仓北区", "x": 0, "y": 3.4, "z": -26.5, "size": 44, "color": "#dfe9ff"},
    {"text": "海关", "x": -28, "y": 2.8, "z": -16.5, "size": 40, "color": "#cfe6ff"},
    {"text": "冷库", "x": 30, "y": 3.0, "z": 14.5, "size": 44, "color": "#bfe6ff"},
    {"text": "维修 / 发电", "x": 28, "y": 2.8, "z": 17.5, "size": 36, "color": "#ffe6c0"},
    {"text": "南装卸廊", "x": 0, "y": 2.8, "z": 21, "size": 36, "color": "#dfe9ff"},
    {"text": "撤离 A · 海关货梯", "x": -34, "y": 3.0, "z": -22, "size": 34, "color": "#7dffb0"},
    {"text": "撤离 B · 维修转运口", "x": 32, "y": 3.0, "z": 26, "size": 34, "color": "#7dffb0"},
    {"text": "保税笼", "x": 29, "y": 3.4, "z": -19.5, "size": 32, "color": "#ffd966"},
    {"text": "猫道 ↑", "x": 0, "y": 3.6, "z": -6, "size": 30, "color": "#ffd966"},
]

LIGHTS = [
    {"x": -30, "y": 5.5, "z": 18, "range": 16, "energy": 1.0, "color": "#ffd9a0"},
    {"x": -20, "y": 5.0, "z": 24, "range": 12, "energy": 0.9, "color": "#ffd9a0"},
    {"x": -34, "y": 4.5, "z": -2, "range": 14, "energy": 0.9, "color": "#dfe9ff"},
    {"x": -34, "y": 4.5, "z": -10, "range": 12, "energy": 0.8, "color": "#dfe9ff"},
    {"x": -28, "y": 3.0, "z": -22, "range": 12, "energy": 1.0, "color": "#cfe6ff"},
    {"x": -20, "y": 3.0, "z": -18, "range": 10, "energy": 0.9, "color": "#cfe6ff"},
    {"x": -8, "y": 4.5, "z": -20, "range": 14, "energy": 0.9, "color": "#dfe9ff"},
    {"x": 8, "y": 4.5, "z": -20, "range": 14, "energy": 0.9, "color": "#dfe9ff"},
    {"x": 28, "y": 4.0, "z": -14, "range": 14, "energy": 1.0, "color": "#dfe9ff"},
    {"x": -8, "y": 6.5, "z": 2, "range": 16, "energy": 1.1, "color": "#ffd9a0"},
    {"x": 8, "y": 6.5, "z": 10, "range": 16, "energy": 1.1, "color": "#ffd9a0"},
    {"x": 0, "y": 6.5, "z": 18, "range": 12, "energy": 1.0, "color": "#ffd9a0"},
    {"x": 22, "y": 4.5, "z": 0, "range": 14, "energy": 0.9, "color": "#bfe6ff"},
    {"x": 30, "y": 4.5, "z": 8, "range": 14, "energy": 0.9, "color": "#bfe6ff"},
    {"x": 30, "y": 4.5, "z": -4, "range": 12, "energy": 0.8, "color": "#bfe6ff"},
    {"x": 24, "y": 3.5, "z": 22, "range": 12, "energy": 1.0, "color": "#ffb86a"},
    {"x": 34, "y": 3.5, "z": 18, "range": 10, "energy": 0.9, "color": "#ffb86a"},
    {"x": -8, "y": 4.0, "z": 24, "range": 12, "energy": 0.9, "color": "#ffd9a0"},
    {"x": 8, "y": 4.0, "z": 24, "range": 12, "energy": 0.9, "color": "#ffd9a0"},
]


PROPS += [
    prop("灯带 场 北", 0, -7.75, 14, 0.1, 0.12, "strip_orange", y=8.4, collision=False),
    prop("灯带 场 南", 0, 19.8, 12, 0.1, 0.12, "strip_orange", y=8.4, collision=False),
    prop("灯带 冷库", 16.2, 4, 0.08, 8, 0.15, "strip_teal", y=5.0, collision=False),
    prop("灯带 海关", -16.2, -20, 0.08, 6, 0.12, "strip_orange", y=3.2, collision=False),
    prop("灯带 维修", 16.2, 24, 0.08, 6, 0.12, "strip_red", y=3.8, collision=False),
    prop("灯带 保税仓", 20, -8.1, 10, 0.08, 0.12, "strip_teal", y=5.2, collision=False),
    prop("灯带 南廊", 0, 20.1, 12, 0.08, 0.1, "strip_orange", y=4.6, collision=False),
]
LIGHTS += [
    {"x": 12, "y": 5.8, "z": 8, "range": 10, "energy": 1.5, "color": "#4fc8ff"},
    {"x": -10, "y": 7.0, "z": -4, "range": 12, "energy": 1.4, "color": "#ff9a40"},
    {"x": 28, "y": 4.5, "z": -4, "range": 10, "energy": 1.2, "color": "#57c8ff"},
    {"x": 24, "y": 3.8, "z": 22, "range": 10, "energy": 1.4, "color": "#ff7a3a"},
]

LIGHTS += [
    {"x": -6, "y": 3.2, "z": 5, "range": 7, "energy": 1.5, "color": "#ffb070"},
    {"x": 8, "y": 3.2, "z": 5, "range": 7, "energy": 1.5, "color": "#8fd0ff"},
    {"x": -6, "y": 3.2, "z": 13, "range": 7, "energy": 1.3, "color": "#ffb070"},
    {"x": 8, "y": 3.2, "z": 13, "range": 7, "energy": 1.3, "color": "#8fd0ff"},
    {"x": -8, "y": 3.0, "z": -16, "range": 9, "energy": 1.3, "color": "#dfe9ff"},
    {"x": 8, "y": 3.0, "z": -16, "range": 9, "energy": 1.3, "color": "#dfe9ff"},
]

LIGHTS += [
    {"x": -6, "y": 3.2, "z": -6, "range": 7, "energy": 1.4, "color": "#ffb070"},
    {"x": 8, "y": 3.2, "z": -6, "range": 7, "energy": 1.4, "color": "#8fd0ff"},
]

LIGHTS += [
    {"x": -6, "y": 3.2, "z": 0, "range": 6, "energy": 1.4, "color": "#ffb070"},
    {"x": 8, "y": 3.2, "z": 0, "range": 6, "energy": 1.4, "color": "#8fd0ff"},
    {"x": -6, "y": 3.2, "z": 7, "range": 6, "energy": 1.4, "color": "#ffb070"},
    {"x": 8, "y": 3.2, "z": 7, "range": 6, "energy": 1.4, "color": "#8fd0ff"},
]

SPEC = {
    "id": "depot_1",
    "display_name": "仓库区·锚点坞",
    "raid_time_limit": 600.0,
    "root_name": "DepotMap",
    "footprint": {"x1": FOOT[0], "x2": FOOT[1], "z1": FOOT[2], "z2": FOOT[3]},
    "player": {"x": -34, "y": 1.0, "z": 18, "yaw": -90},
    "rooms": ROOMS,
    "openings": OPENINGS,
    "bulkheads": BULKHEADS,
    "mezzanines": MEZZANINES,
    "props": PROPS,
    "loot": LOOT,
    "ground_spawns": GROUND_SPAWNS,
    "spawns": SPAWNS,
    "patrols": PATROLS,
    "covers": COVERS,
    "extracts": EXTRACTS,
    "signs": SIGNS,
    "lights": LIGHTS,
    "fixed_enemies": FIXED_ENEMIES,
}


SPEC["theme"] = {
    "floor_by_zone": {
        "dock": "floor_metal", "industrial": "floor_tile", "warm": "floor_tile",
        "clinic": "floor_tile_cool", "cold": "floor_tile_cool", "extract": "floor_metal",
    },
    "floor_by_room": {
        "维修 / 发电": "floor_metal", "冷库": "floor_tile_cool", "海关": "floor_tile_cool",
        "南装卸廊": "floor_metal", "集装箱场": "floor_tile",
    },
    "floor": "floor_tile",
    "wall": "wall_rib64",
    "lintel": "wall_rib64",
    "ceiling": "ceil_metal",
    "trim": "trim_metal",
    "prop_cover": "metal_dark",
    "containers": ["container_blue", "container_green", "container_rust"],
    "wood": "wood_dark",
    "fabric": "fabric_blue",
    "metal": "metal_grey",
    "hazard": "wall_hazard",
    "cold": "metal_white",
    "glass": "glass",
    "catwalk": "metal_deck",
    "door": "door_metal",
    "light_scale": 3.2,
    "ambient": 1.15,
    "fog_density": 0.003,
}

COLORS = {
    "dock": (74, 84, 96),
    "warm": (100, 88, 70),
    "clinic": (76, 92, 108),
    "green": (66, 94, 78),
    "hazard": (110, 62, 58),
    "extract": (54, 92, 72),
    "industrial": (86, 82, 74),
    "cold": (66, 88, 104),
}


def validate():
    for i, a in enumerate(ROOMS):
        for b in ROOMS[i + 1:]:
            if a["x1"] < b["x2"] and a["x2"] > b["x1"] and a["z1"] < b["z2"] and a["z2"] > b["z1"]:
                raise SystemExit(f"房间重叠: {a['name']} / {b['name']}")
    for o in OPENINGS:
        if o["axis"] == "z":
            near = [r for r in ROOMS if (abs(r["z1"] - o["fixed"]) < 1e-6 or abs(r["z2"] - o["fixed"]) < 1e-6)
                    and r["x1"] <= o["start"] and r["x2"] >= o["end"]]
        else:
            near = [r for r in ROOMS if (abs(r["x1"] - o["fixed"]) < 1e-6 or abs(r["x2"] - o["fixed"]) < 1e-6)
                    and r["z1"] <= o["start"] and r["z2"] >= o["end"]]
        if len(near) < 2:
            print("警告：门洞可能只挨着一个房间", o, [r["name"] for r in near])


def render():
    s = 9
    pad = 70
    w = int((FOOT[1] - FOOT[0]) * s) + pad * 2
    h = int((FOOT[3] - FOOT[2]) * s) + pad * 2 + 60
    img = Image.new("RGB", (w, h), (22, 24, 28))
    d = ImageDraw.Draw(img, "RGBA")
    X = lambda x: pad + (x - FOOT[0]) * s
    Z = lambda z: pad + (z - FOOT[2]) * s
    fp = "C:/Windows/Fonts/msyh.ttc"
    try:
        f_big = ImageFont.truetype(fp, 18)
        f_mid = ImageFont.truetype(fp, 12)
        f_small = ImageFont.truetype(fp, 10)
    except OSError:
        f_big = f_mid = f_small = ImageFont.load_default()

    d.text((pad, 16), "仓库区 · 锚点坞  (80 × 56 m)", font=f_big, fill=(235, 240, 250))
    d.text((pad, 40), "蓝=出生 / 绿=撤离 / 红=敌人点 / 橙=巡逻 / 紫=掩体 / 黄=容器", font=f_small, fill=(160, 168, 180))

    for r in ROOMS:
        c = COLORS.get(r["floor"], (80, 80, 80))
        d.rectangle([X(r["x1"]), Z(r["z1"]), X(r["x2"]), Z(r["z2"])], fill=c + (110,),
                    outline=(190, 196, 206, 200), width=2)
        cx = (X(r["x1"]) + X(r["x2"])) / 2
        cz = (Z(r["z1"]) + Z(r["z2"])) / 2
        bb = d.textbbox((0, 0), r["name"], font=f_mid)
        d.text((cx - (bb[2] - bb[0]) / 2, cz - 8), r["name"], font=f_mid, fill=(245, 245, 240))
        sz = f'{abs(r["x2"]-r["x1"]):.0f}×{abs(r["z2"]-r["z1"]):.0f}'
        bb2 = d.textbbox((0, 0), sz, font=f_small)
        d.text((cx - (bb2[2] - bb2[0]) / 2, cz + 8), sz, font=f_small, fill=(180, 184, 190))

    for p in PROPS:
        x1, x2 = p["x"] - p["w"] / 2, p["x"] + p["w"] / 2
        z1, z2 = p["z"] - p["d"] / 2, p["z"] + p["d"] / 2
        fill = (120, 150, 170, 80) if p["mat"] == "container" else (160, 164, 170, 70)
        d.rectangle([X(x1), Z(z1), X(x2), Z(z2)], fill=fill, outline=(200, 204, 210, 110), width=1)

    for o in OPENINGS:
        if o["axis"] == "z":
            x1, x2, z = X(o["start"]), X(o["end"]), Z(o["fixed"])
            d.line([x1, z, x2, z], fill=(20, 20, 20, 255), width=4)
            d.line([x1, z, x2, z], fill=(255, 90, 60, 255) if o["kind"] == "gate" else ((240, 160, 70, 255) if o["kind"] == "door" else (120, 200, 255, 200)), width=3)
        else:
            z1, z2, x = Z(o["start"]), Z(o["end"]), X(o["fixed"])
            d.line([x, z1, x, z2], fill=(20, 20, 20, 255), width=4)
            d.line([x, z1, x, z2], fill=(255, 90, 60, 255) if o["kind"] == "gate" else ((240, 160, 70, 255) if o["kind"] == "door" else (120, 200, 255, 200)), width=3)

    for l in LOOT:
        cx, cz = X(l["x"]), Z(l["z"])
        col = (245, 205, 80) if l["pool"] != "highvalue" else (255, 140, 70)
        d.ellipse([cx - 4, cz - 4, cx + 4, cz + 4], fill=col, outline=(30, 30, 30))
    for g in GROUND_SPAWNS:
        cx, cz = X(g["x"]), Z(g["z"])
        d.ellipse([cx - 3, cz - 3, cx + 3, cz + 3], fill=(120, 200, 255), outline=(30, 30, 30))

    for e in SPAWNS:
        cx, cz = X(e["x"]), Z(e["z"])
        d.line([cx - 4, cz - 4, cx + 4, cz + 4], fill=(255, 80, 70), width=3)
        d.line([cx - 4, cz + 4, cx + 4, cz - 4], fill=(255, 80, 70), width=3)
    for p in PATROLS:
        cx, cz = X(p["x"]), Z(p["z"])
        d.polygon([(cx, cz - 5), (cx + 5, cz), (cx, cz + 5), (cx - 5, cz)], outline=(255, 160, 70), width=2)
    for c in COVERS:
        cx, cz = X(c["x"]), Z(c["z"])
        d.rectangle([cx - 3, cz - 3, cx + 3, cz + 3], outline=(190, 130, 230), width=2)

    for e in EXTRACTS:
        cx, cz = X(e["x"]), Z(e["z"])
        d.rectangle([cx - 9, cz - 9, cx + 9, cz + 9], fill=(70, 220, 120, 110), outline=(120, 255, 160), width=3)
        d.text((cx - 4, cz - 6), "撤", font=f_mid, fill=(10, 30, 15))

    px, pz = X(SPEC["player"]["x"]), Z(SPEC["player"]["z"])
    d.polygon([(px, pz - 11), (px + 8, pz + 7), (px - 8, pz + 7)], fill=(90, 160, 255), outline=(230, 240, 255))
    d.text((px - 20, pz + 11), "出生", font=f_small, fill=(180, 215, 255))

    bx, by = pad, h - 32
    d.line([bx, by, bx + 10 * s, by], fill=(220, 220, 220), width=3)
    d.text((bx, by + 4), "10 m", font=f_small, fill=(220, 220, 220))
    d.text((w - pad - 36, pad - 26), "N ↑", font=f_mid, fill=(230, 230, 230))
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_PNG)
    print("wrote", OUT_PNG)


if __name__ == "__main__":
    validate()
    OUT_JSON.write_text(json.dumps(SPEC, ensure_ascii=False, indent=2), encoding="utf-8")
    print("wrote", OUT_JSON)
    render()
