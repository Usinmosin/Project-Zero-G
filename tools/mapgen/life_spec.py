"""生活区（栖木环）平面规格：生成 JSON 供 Godot 白模生成器读取，并渲染平面预览图。

用法：
    python tools/mapgen/life_spec.py
产物：
    tools/mapgen/life_1.json
    docs/设计图/life_1_plan.png
"""

from __future__ import annotations

import json
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT_JSON = ROOT / "tools" / "mapgen" / "life_1.json"
OUT_PNG = ROOT / "docs" / "设计图" / "life_1_plan.png"

# ---------------------------------------------------------------- 数据

FOOT = (-28, 28, -22, 22)  # x1, x2, z1, z2


def room(name, x1, x2, z1, z2, h, floor, skylight=None):
    d = {"name": name, "x1": x1, "x2": x2, "z1": z1, "z2": z2, "height": h, "floor": floor}
    if skylight:
        d["skylight"] = list(skylight)
    return d


ROOMS = [
    room("接驳口", -28, -8, 10, 22, 4.2, "dock"),
    room("洗衣 / 维修", -8, 4, 12, 22, 3.2, "dock"),
    room("温室", 4, 16, 10, 22, 3.8, "green"),
    room("东侧渡口", 16, 28, 10, 22, 4.2, "extract"),
    room("生活广场", -12, 12, -10, 10, 5.5, "warm", skylight=(-4, 4, -5, 3)),
    room("宿舍走廊", -16, -12, -10, 10, 3.0, "warm"),
    room("宿舍 A", -28, -16, -10, -3, 3.0, "warm"),
    room("宿舍 B", -28, -16, -3, 3, 3.0, "warm"),
    room("宿舍 C", -28, -16, 3, 10, 3.0, "warm"),
    room("食堂 / 厨房", -16, 0, -22, -10, 4.8, "warm"),
    room("诊所", 0, 12, -22, -10, 3.4, "clinic"),
    room("D 区·三号居住舱", 12, 28, -22, -10, 3.2, "hazard"),
    room("健身室", 12, 24, -10, -2, 3.6, "warm"),
    room("休息室", 12, 24, -2, 10, 3.2, "warm"),
    room("东服务走廊", 24, 28, -10, 10, 3.2, "dock"),
    room("西北气闸", -28, -16, -22, -10, 3.8, "extract"),
]


def op(axis, fixed, start, end, kind="open", name="", height=2.4):
    return {"axis": axis, "fixed": fixed, "start": start, "end": end,
            "kind": kind, "name": name, "height": height}


OPENINGS = [
    op("z", 10, -10.5, -8.5, "door", "接驳口内门"),
    op("z", 10, -16, -12),
    op("z", 10, 6, 9),
    op("z", 10, 25, 27, "door", "渡口闸门"),
    op("z", -10, -16, -12),
    op("z", -10, -9, -7, "door", "食堂门"),
    op("z", -10, 3, 5, "door", "诊所门"),
    op("x", 0, -18, -14),
    op("x", -16, -17.5, -15.5, "door", "气闸门"),
    op("x", -12, 0, 4),
    op("x", -16, -8, -5),
    op("x", -16, -1, 2),
    op("x", -16, 5, 8),
    op("x", 12, -8, -4),
    op("x", 12, 2, 6),
    op("z", -2, 16, 20),
    op("x", 24, -8, -4),
    op("x", 24, 2, 6),
    op("x", -8, 15, 19),
    op("x", 4, 14, 18),
]

BULKHEADS = [
    {"axis": "x", "fixed": 12, "start": -18, "end": -14, "name": "D 区封条门"},
]


def prop(name, x, z, w, d, h, mat="cover", y=0.0, rot=0, collision=True, shape="box"):
    return {"name": name, "x": x, "z": z, "w": w, "d": d, "h": h,
            "mat": mat, "y": y, "rot": rot, "collision": collision, "shape": shape}


PROPS = [
    # 接驳口
    prop("行李转盘", -22, 20.5, 8, 2, 1.0),
    prop("长椅 1", -26, 14, 2, 0.6, 0.5),
    prop("长椅 2", -18, 14, 2, 0.6, 0.5),
    prop("安保台", -13, 20, 2.5, 1.0, 1.1),
    # 洗衣 / 维修
    prop("洗衣机 1", -6, 20, 0.9, 0.9, 0.9),
    prop("洗衣机 2", -4, 20, 0.9, 0.9, 0.9),
    prop("洗衣机 3", -2, 20, 0.9, 0.9, 0.9),
    prop("工作台", 1, 14, 3, 1, 1.0),
    prop("工具架", -6, 14, 1, 2, 2.0),
    # 温室
    prop("水培架 1", 7, 14, 1, 6, 0.8),
    prop("水培架 2", 10, 14, 1, 6, 0.8),
    prop("水培架 3", 13, 14, 1, 6, 0.8),
    prop("水箱", 14.5, 20, 2, 2, 1.6),
    prop("育苗台", 6, 20, 2, 1, 0.8),
    # 渡口 A
    prop("货箱 A1", 19, 13, 2, 2, 1.5),
    prop("货箱 A2", 19, 17, 2, 2, 1.5),
    prop("货箱 A3", 21, 14, 2, 2, 2.0),
    # 气闸 B
    prop("货箱 B1", -26, -12, 2, 2, 1.5),
    prop("货箱 B2", -20, -20, 2, 2, 1.5),
    # 广场 —— hero room：中央树池 + 餐饮档口 + 休息/储物 + 可见灯具
    prop("广场石台", 0, 0, 6.6, 6.6, 0.55, "plaza_stone"),
    prop("广场土槽", 0, 0, 5.6, 5.6, 0.28, "soil", y=0.55, collision=False),
    prop("广场草坪", 0, 0, 5.2, 5.2, 0.08, "plant_green", y=0.83, collision=False),
    prop("广场灌木 1", -1.8, -1.8, 1.2, 1.2, 0.75, "plant_green", y=0.9, collision=False, shape="sphere"),
    prop("广场灌木 2", 1.8, 1.8, 1.2, 1.2, 0.75, "plant_green", y=0.9, collision=False, shape="sphere"),
    prop("广场灌木 3", 1.8, -1.8, 1.0, 1.0, 0.65, "plant_green", y=0.9, collision=False, shape="sphere"),
    prop("广场树干", 0, 0, 0.55, 0.55, 2.9, "wood_dark", y=0.83, collision=False, shape="cylinder"),
    prop("广场树冠 中", 0, 0, 3.8, 3.8, 2.0, "plant_green", y=3.55, collision=False, shape="sphere"),
    prop("广场树冠 西", -1.4, 0, 2.6, 2.6, 1.7, "plant_green", y=3.25, collision=False, shape="sphere"),
    prop("广场树冠 东", 1.4, 0, 2.6, 2.6, 1.7, "plant_dark", y=3.25, collision=False, shape="sphere"),
    prop("广场树冠 北", 0, -1.4, 2.6, 2.6, 1.7, "plant_dark", y=3.4, collision=False, shape="sphere"),
    prop("广场树冠 南", 0, 1.4, 2.6, 2.6, 1.7, "plant_green", y=3.4, collision=False, shape="sphere"),
    prop("广场树冠 顶", 0, 0, 2.1, 2.1, 1.3, "plant_dark", y=4.15, collision=False, shape="sphere"),
    prop("广场石台围边 1", 0, -3.55, 7.0, 0.22, 0.32, "plaza_stone", y=0.02, collision=False),
    prop("广场石台围边 2", 0, 3.55, 7.0, 0.22, 0.32, "plaza_stone", y=0.02, collision=False),
    prop("广场石台围边 3", -3.55, 0, 0.22, 7.0, 0.32, "plaza_stone", y=0.02, collision=False),
    prop("广场石台围边 4", 3.55, 0, 0.22, 7.0, 0.32, "plaza_stone", y=0.02, collision=False),
    prop("导向带 北", 0, -4.2, 9.0, 0.14, 0.035, "trim_metal", y=0.012, collision=False),
    prop("导向带 南", 0, 4.2, 9.0, 0.14, 0.035, "trim_metal", y=0.012, collision=False),
    prop("导向带 西", -4.5, 0, 0.14, 8.0, 0.035, "trim_metal", y=0.012, collision=False),
    prop("导向带 东", 4.5, 0, 0.14, 8.0, 0.035, "trim_metal", y=0.012, collision=False),
    prop("长椅 3", -5, -3, 2, 0.6, 0.5, "fabric"),
    prop("长椅 4", 5, -3, 2, 0.6, 0.5, "fabric"),
    prop("长椅 5", -5, 3, 2, 0.6, 0.5, "fabric"),
    prop("长椅 6", 5, 3, 2, 0.6, 0.5, "fabric"),
    prop("长椅 3 坐垫", -5, -3, 1.8, 0.52, 0.08, "rug_red", y=0.5, collision=False),
    prop("长椅 4 坐垫", 5, -3, 1.8, 0.52, 0.08, "rug_red", y=0.5, collision=False),
    prop("长椅 5 坐垫", -5, 3, 1.8, 0.52, 0.08, "rug_red", y=0.5, collision=False),
    prop("长椅 6 坐垫", 5, 3, 1.8, 0.52, 0.08, "rug_red", y=0.5, collision=False),
    prop("西侧地毯", -8, 5, 4.6, 3.4, 0.04, "rug_red", y=0.015, collision=False),
    prop("广场长桌", -8, 5, 3.2, 1.0, 0.75, "wood"),
    prop("广场长桌台面", -8, 5, 3.4, 1.1, 0.08, "metal", y=0.75, collision=False),
    prop("餐饮柜台", -9.8, -6.6, 3.2, 1.1, 1.1, "wood"),
    prop("餐饮台面", -9.8, -6.6, 3.4, 1.25, 0.1, "metal", y=1.1, collision=False),
    prop("餐饮后架", -9.8, -7.7, 3.2, 0.3, 2.2, "metal", collision=False),
    prop("餐饮菜单", -9.8, -7.65, 2.9, 0.08, 0.95, "screen", y=2.25, collision=False),
    prop("餐饮遮棚", -9.8, -6.6, 3.8, 2.2, 0.12, "awning_orange", y=3.1, collision=False),
    prop("遮棚柱 1", -11.4, -7.4, 0.12, 0.12, 3.1, "metal", collision=False),
    prop("遮棚柱 2", -8.2, -7.4, 0.12, 0.12, 3.1, "metal", collision=False),
    prop("吧凳 1", -10.6, -4.8, 0.45, 0.45, 0.55, "wood", shape="cylinder"),
    prop("吧凳 2", -9.2, -4.8, 0.45, 0.45, 0.55, "wood", shape="cylinder"),
    prop("吧凳 3", -7.8, -4.8, 0.45, 0.45, 0.55, "wood", shape="cylinder"),
    prop("售货机 1", -11.35, -2.6, 0.75, 1.9, 0.65, "metal"),
    prop("售货机 1 屏", -10.94, -2.6, 0.04, 1.4, 0.55, "screen", y=0.55, collision=False),
    prop("售货机 2", -11.35, -4.4, 0.75, 1.9, 0.65, "metal"),
    prop("售货机 2 屏", -10.94, -4.4, 0.04, 1.4, 0.55, "screen", y=0.55, collision=False),
    prop("公告台", -9, 7, 2, 1, 1.1, "wood"),
    prop("公告屏", -9, 7, 1.6, 0.06, 0.65, "screen", y=1.1, collision=False),
    prop("信息板 北", -2, -9.7, 3.2, 0.12, 1.6, "screen", y=1.9, collision=False),
    prop("信息板 北框", -2, -9.78, 3.5, 0.06, 1.9, "metal", y=1.8, collision=False),
    prop("前场灯管 1", 0, 6.8, 7.0, 0.12, 0.1, "strip_orange", y=4.65, collision=False),
    prop("前场灯管 2", 0, -7.8, 7.0, 0.12, 0.1, "strip_teal", y=4.65, collision=False),
    prop("东墙储物柜 1", 11.35, -2.4, 0.7, 0.55, 1.9, "metal"),
    prop("东墙储物柜 2", 11.35, -1.2, 0.7, 0.55, 1.9, "metal"),
    prop("东墙储物柜 3", 11.35, 0.0, 0.7, 0.55, 1.9, "metal"),
    prop("东墙长椅", 10.0, -2.0, 3.0, 0.55, 0.5, "fabric"),
    prop("东墙长椅坐垫", 10.0, -2.0, 2.8, 0.48, 0.08, "rug_red", y=0.5, collision=False),
    prop("东墙售货机", 11.35, -8.8, 0.75, 1.9, 0.65, "metal"),
    prop("东墙售货机屏", 10.94, -8.8, 0.04, 1.4, 0.55, "screen", y=0.55, collision=False),
    prop("东墙海报 1", 11.78, -2.0, 0.06, 1.4, 1.0, "awning_teal", y=1.8, collision=False),
    prop("东墙海报 2", 11.78, 0.0, 0.06, 1.0, 0.7, "screen", y=1.9, collision=False),
    prop("西墙海报 1", -11.78, -1.0, 0.06, 1.4, 1.0, "awning_orange", y=1.8, collision=False),
    prop("西墙海报 2", -11.78, -8.5, 0.06, 1.0, 0.7, "screen", y=1.9, collision=False),
    prop("餐饮灯带", -9.8, -7.55, 3.0, 0.14, 0.07, "strip_orange", y=2.72, collision=False),
    prop("餐饮吊杆", -9.8, -6.0, 0.06, 0.06, 1.2, "metal", y=3.7, collision=False),
    prop("餐饮灯罩", -9.8, -6.0, 0.9, 0.9, 0.18, "strip_orange", y=3.35, collision=False),
    prop("西墙灯箱", -11.68, -1.5, 0.1, 2.4, 0.42, "strip_orange", y=2.9, collision=False),
    prop("东墙灯箱", 11.68, -1.0, 0.1, 2.4, 0.42, "strip_teal", y=2.9, collision=False),
    prop("北墙灯箱", 7.0, -9.68, 2.0, 0.1, 0.38, "strip_teal", y=3.0, collision=False),
    prop("东侧吊杆", 7.0, 6.0, 0.06, 0.06, 1.2, "metal", y=3.7, collision=False),
    prop("东侧灯罩", 7.0, 6.0, 0.9, 0.9, 0.18, "strip_orange", y=3.35, collision=False),
    prop("东侧沙发", 9.0, 6.8, 1.8, 0.9, 0.7, "fabric"),
    prop("东侧沙发靠背", 9.0, 7.2, 1.8, 0.22, 0.45, "fabric", y=0.7, collision=False),
    prop("东侧茶几", 9.0, 4.8, 1.4, 0.8, 0.45, "wood"),
    prop("东侧地毯", 9.0, 5.8, 3.2, 2.8, 0.04, "rug_red", y=0.015, collision=False),
    prop("东侧落地灯", 10.9, 4.0, 0.3, 0.3, 1.6, "metal"),
    prop("东侧灯罩", 10.9, 4.0, 0.75, 0.75, 0.18, "strip_orange", y=1.6, collision=False),
    prop("西侧海报", -11.78, -5.5, 0.06, 1.2, 1.0, "awning_orange", y=1.8, collision=False),
    prop("东侧海报", 11.78, 7.0, 0.06, 1.2, 1.0, "awning_teal", y=1.8, collision=False),
    prop("北墙海报", -5.5, -9.78, 1.2, 0.06, 0.9, "screen", y=1.9, collision=False),
    prop("南墙海报", 0, 9.78, 1.2, 0.06, 0.9, "screen", y=1.9, collision=False),
    prop("西墙立柱 1", -11.78, -8.0, 0.16, 0.16, 4.8, "metal", collision=False),
    prop("西墙立柱 2", -11.78, 6.0, 0.16, 0.16, 4.8, "metal", collision=False),
    prop("东墙立柱 1", 11.78, -9.0, 0.16, 0.16, 4.8, "metal", collision=False),
    prop("东墙立柱 2", 11.78, 8.0, 0.16, 0.16, 4.8, "metal", collision=False),
    prop("南墙立柱 1", -5.0, 9.78, 0.16, 0.16, 4.8, "metal", collision=False),
    prop("南墙立柱 2", 2.0, 9.78, 0.16, 0.16, 4.8, "metal", collision=False),
    prop("餐饮吊灯", -9.8, -6.0, 0.8, 0.8, 0.14, "strip_orange", y=2.9, collision=False),
    prop("东侧吊灯", 7.0, 6.0, 0.8, 0.8, 0.14, "strip_orange", y=2.9, collision=False),
    prop("南侧储物柜 1", -6.0, 9.35, 0.7, 0.55, 1.9, "metal"),
    prop("南侧储物柜 2", -4.8, 9.35, 0.7, 0.55, 1.9, "metal"),
    prop("南侧储物柜 3", -3.6, 9.35, 0.7, 0.55, 1.9, "metal"),
    prop("南侧储物柜 4", -2.4, 9.35, 0.7, 0.55, 1.9, "metal"),
    prop("南侧储物柜 5", -1.2, 9.35, 0.7, 0.55, 1.9, "metal"),
    prop("南侧长椅", 2.0, 9.2, 3.0, 0.55, 0.5, "fabric"),
    prop("南侧长椅坐垫", 2.0, 9.2, 2.8, 0.48, 0.08, "rug_red", y=0.5, collision=False),
    prop("西侧盆栽", -10.2, 8.4, 1.2, 1.2, 0.7, "plaza_stone"),
    prop("西侧盆栽绿植", -10.2, 8.4, 1.0, 1.0, 0.8, "plant_green", y=0.7, collision=False),
    prop("东侧盆栽", 10.2, 8.4, 1.2, 1.2, 0.7, "plaza_stone"),
    prop("东侧盆栽绿植", 10.2, 8.4, 1.0, 1.0, 0.8, "plant_green", y=0.7, collision=False),
    prop("纸箱 1", -10.8, -8.3, 0.8, 0.8, 0.65, "cardboard", collision=False),
    prop("纸箱 2", -10.0, -8.6, 0.7, 0.6, 0.5, "cardboard", collision=False),
    prop("垃圾桶 1", -11.0, 8.8, 0.55, 0.55, 0.95, "metal", collision=False),
    prop("垃圾桶 2", 11.0, -8.8, 0.55, 0.55, 0.95, "metal", collision=False),
    prop("天花横梁 1", 0, -6, 23.2, 0.18, 0.18, "metal", y=5.2, collision=False),
    prop("天花横梁 2", 0, 0, 23.2, 0.18, 0.18, "metal", y=5.2, collision=False),
    prop("天花横梁 3", 0, 6, 23.2, 0.18, 0.18, "metal", y=5.2, collision=False),
    prop("天花纵梁 1", -6, 0, 0.18, 19.6, 0.18, "metal", y=5.23, collision=False),
    prop("天花纵梁 2", 6, 0, 0.18, 19.6, 0.18, "metal", y=5.23, collision=False),
    prop("西墙管线", -11.72, 0, 0.16, 19.2, 0.16, "metal", y=4.65, collision=False),
    prop("北墙管线", 0, -9.72, 23.2, 0.16, 0.16, "metal", y=4.55, collision=False),
    prop("西墙电缆", -11.58, -4, 0.1, 8.5, 0.1, "cable_black", y=4.3, collision=False),
    prop("通风口 北", -5, -9.6, 1.4, 0.1, 0.7, "metal", y=3.5, collision=False),
    prop("通风口 北 1", -5, -9.65, 1.2, 0.04, 0.08, "cable_black", y=3.6, collision=False),
    prop("通风口 北 2", -5, -9.65, 1.2, 0.04, 0.08, "cable_black", y=3.85, collision=False),
    prop("通风口 北 3", -5, -9.65, 1.2, 0.04, 0.08, "cable_black", y=4.1, collision=False),
    prop("灯槽 1", -6, -4, 1.8, 0.5, 0.08, "strip_orange", y=5.15, collision=False),
    prop("灯槽 2", 6, -4, 1.8, 0.5, 0.08, "strip_orange", y=5.15, collision=False),
    prop("灯槽 3", -6, 4, 1.8, 0.5, 0.08, "strip_orange", y=5.15, collision=False),
    prop("灯槽 4", 6, 4, 1.8, 0.5, 0.08, "strip_orange", y=5.15, collision=False),
    prop("灯槽 5", 0, -8.8, 2.2, 0.12, 0.1, "strip_teal", y=4.7, collision=False),
    prop("西墙灯带", -11.8, 0, 0.08, 7.0, 0.12, "strip_teal", y=4.2, collision=False),
    prop("东墙灯带", 11.8, 0, 0.08, 7.0, 0.12, "strip_orange", y=4.2, collision=False),
    prop("横幅", 0, -8.7, 7.0, 0.1, 0.8, "awning_orange", y=3.7, collision=False),
    prop("横幅 2", 0, -8.7, 6.0, 0.06, 0.5, "awning_teal", y=3.0, collision=False),
    # 宿舍走廊
    prop("走廊储物柜 1", -15.4, 3.5, 0.8, 2, 1.9),
    prop("走廊储物柜 2", -15.4, 9, 0.8, 2, 1.9),
    # 宿舍 A/B/C
    prop("床 A", -25, -8, 2, 1, 0.5),
    prop("柜 A", -27, -5, 0.8, 0.6, 1.9),
    prop("桌 A", -18, -8, 1.4, 0.7, 0.75),
    prop("床 B", -25, 0, 2, 1, 0.5),
    prop("柜 B", -27, 2, 0.8, 0.6, 1.9),
    prop("桌 B", -18, 1, 1.4, 0.7, 0.75),
    prop("床 C", -25, 7, 2, 1, 0.5),
    prop("柜 C", -27, 5, 0.8, 0.6, 1.9),
    prop("桌 C", -18, 7, 1.4, 0.7, 0.75),
    # 食堂
    prop("餐桌 1", -12, -13, 2, 1, 0.75),
    prop("餐桌 2", -7, -13, 2, 1, 0.75),
    prop("餐桌 3", -5, -17, 2, 1, 0.75),
    prop("厨房台面", -14, -20.5, 5, 1, 1.1),
    prop("食材架", -15, -18, 1, 2, 2.0),
    # 诊所
    prop("病床 1", 2, -19, 2, 1, 0.6),
    prop("病床 2", 8, -19, 2, 1, 0.6),
    prop("药柜", 10.5, -12, 1, 2, 2.0),
    prop("诊桌", 1.5, -12, 1.6, 0.8, 0.75),
    # D 区
    prop("翻倒病床", 15, -20, 2, 1, 0.6, "hazard"),
    prop("D 区储物柜", 26, -20, 0.8, 2, 1.9, "hazard"),
    prop("塑料帘", 20, -14, 0.1, 4, 2.4, "glass", collision=False),
    prop("保险箱", 24, -14, 0.8, 0.8, 1.2, "hazard"),
    # 健身室
    prop("健身长凳 1", 14, -8, 2, 0.6, 0.5),
    prop("健身长凳 2", 14, -4, 2, 0.6, 0.5),
    prop("器械架", 21, -8, 2, 1, 1.8),
    prop("健身房储物柜", 23, -3, 0.8, 2, 1.9),
    # 休息室
    prop("沙发 1", 14, 4, 2, 0.9, 0.7),
    prop("沙发 2", 18, 8.4, 0.9, 2, 0.7),
    prop("茶几", 17, 4, 1.2, 0.8, 0.45),
    prop("电视柜", 22.6, 0, 0.5, 2, 1.2),
    # 东服务走廊
    prop("货箱 E1", 26, -6, 1.5, 1.5, 1.5),
    prop("货箱 E2", 26, 2, 1.5, 1.5, 1.5),
    prop("管线槽", -2, 11, 12, 2, 0.6, "metal"),
]

MEZZANINES = [
    {"id": "CafKitchen", "x1": -14, "x2": -8, "z1": -21, "z2": -17, "y": 2.4,
     "thickness": 0.2,
     "stair": {"x1": -12, "x2": -10, "z1": -17, "z2": -12, "steps": 12}},
]


def loot(name, x, z, pool="basic", y=0.0, valuable=-1.0):
    return {"type": "container", "name": name, "x": x, "z": z, "y": y,
            "pool": pool, "valuable": valuable}


LOOT = [
    loot("行李柜", -27, 20),
    loot("工具箱", -14.5, 17),
    loot("床头柜", -27, -9),
    loot("宿舍储物柜", -27, 8),
    loot("食品柜", -13, -19),
    loot("厨具柜", -4, -19),
    loot("员工柜", -10, -19, y=2.4),
    loot("医疗柜", 1, -12, "medical"),
    loot("药柜", 10, -20, "medical"),
    loot("健身房储物柜", 23, -8),
    loot("工具柜", 0, 20),
    loot("化学品柜", 5, 20, "medical"),
    loot("居民保险箱", 24, -12.5, "basic", valuable=0.6),
    loot("气闸应急箱", -26, -19, "medical"),
]

GROUND_SPAWNS = [
    {"x": -18, "z": 15, "pool": "basic"},
    {"x": -20, "z": 0, "pool": "basic"},
    {"x": -10, "z": -14, "pool": "basic"},
    {"x": 6, "z": -15, "pool": "medical"},
    {"x": 10, "z": 19, "pool": "medical"},
    {"x": 21, "z": 19, "pool": "basic"},
]

SPAWNS = [
    {"x": 0, "z": 4},
    {"x": -4, "z": -14},
    {"x": -14, "z": 2},
    {"x": 6, "z": -14},
    {"x": 18, "z": -6},
    {"x": 8, "z": 19},
    {"x": -2, "z": 16},
    {"x": 26, "z": 4},
]

PATROLS = [
    {"x": -4, "z": -4},
    {"x": -7, "z": -15},
    {"x": -14, "z": -6},
    {"x": 8, "z": -16},
    {"x": 6, "z": 14},
]

COVERS = [
    {"x": 0, "z": 2.6},
    {"x": -22, "z": 19.4},
    {"x": -12, "z": -13.6},
    {"x": 2, "z": -18.4},
    {"x": 18, "z": -6.8},
    {"x": 10, "z": 17.4},
]

EXTRACTS = [
    {"name": "东侧渡口", "x": 23, "z": 18, "y": 0.0},
    {"name": "西北气闸", "x": -22, "z": -16, "y": 0.0},
]

SIGNS = [
    {"text": "接驳口 · 栖木环", "x": -22, "y": 2.6, "z": 13.5, "size": 48, "color": "#dfe9ff"},
    {"text": "生活广场", "x": 0, "y": 3.8, "z": 7.5, "size": 64, "color": "#ffe8c2"},
    {"text": "宿舍区", "x": -14, "y": 2.4, "z": -2, "size": 44, "color": "#e8e2d4"},
    {"text": "食堂", "x": -8, "y": 3.0, "z": -10.6, "size": 48, "color": "#ffd9a0"},
    {"text": "诊所", "x": 6, "y": 2.6, "z": -10.6, "size": 44, "color": "#cfe6ff"},
    {"text": "健身室", "x": 18, "y": 2.8, "z": -2.6, "size": 40, "color": "#e8e2d4"},
    {"text": "休息室", "x": 18, "y": 2.4, "z": 6, "size": 40, "color": "#e8e2d4"},
    {"text": "温室", "x": 10, "y": 3.0, "z": 10.6, "size": 48, "color": "#bfffd0"},
    {"text": "洗衣 / 维修", "x": -2, "y": 2.4, "z": 12.6, "size": 36, "color": "#dfe9ff"},
    {"text": "撤离 A · 东侧渡口", "x": 23, "y": 3.0, "z": 14.5, "size": 40, "color": "#7dffb0"},
    {"text": "撤离 B · 西北气闸", "x": -22, "y": 3.0, "z": -13.5, "size": 40, "color": "#7dffb0"},
    {"text": "D 区封锁", "x": 11.2, "y": 2.2, "z": -16, "size": 36, "color": "#ff6a5a"},
    {"text": "→ 撤离 A", "x": 26, "y": 2.6, "z": 6, "size": 32, "color": "#7dffb0"},
]

SIGNS += [
    {"text": "中央广场", "x": 0, "y": 2.4, "z": -8.6, "size": 34, "color": "#ffe8c2"},
    {"text": "休息区", "x": 7, "y": 2.8, "z": 8.6, "size": 30, "color": "#ffe8c2"},
    {"text": "宿舍 ←", "x": -11.3, "y": 2.6, "z": 2, "size": 26, "color": "#dfe9ff"},
    {"text": "温室 →", "x": 10, "y": 2.6, "z": 8.6, "size": 26, "color": "#bfffd0"},
    {"text": "营养站\n热食 · 咖啡", "x": -9.8, "y": 2.65, "z": -7.45, "size": 22, "color": "#ffd9a0"},
    {"text": "生活广场\n树池 / 餐饮 / 休息", "x": -2, "y": 2.45, "z": -9.4, "size": 22, "color": "#ffe8c2"},
    {"text": "休息区\n沙发 · 茶水", "x": 7, "y": 2.45, "z": 7.7, "size": 22, "color": "#ffe8c2"},
]

LIGHTS = [
    {"x": -22, "y": 3.6, "z": 17, "range": 12, "energy": 1.2, "color": "#ffe6c0"},
    {"x": -2, "y": 3.0, "z": 17, "range": 10, "energy": 1.0, "color": "#ffe6c0"},
    {"x": 10, "y": 3.2, "z": 15, "range": 12, "energy": 1.1, "color": "#bfffd0"},
    {"x": 22, "y": 3.6, "z": 18, "range": 10, "energy": 1.0, "color": "#7dffb0"},
    {"x": -22, "y": 3.2, "z": -16, "range": 10, "energy": 1.0, "color": "#7dffb0"},
    {"x": -4, "y": 4.6, "z": -2, "range": 14, "energy": 1.3, "color": "#ffe8c2"},
    {"x": 4, "y": 4.6, "z": 4, "range": 14, "energy": 1.3, "color": "#ffe8c2"},
    {"x": -14, "y": 2.6, "z": -6, "range": 10, "energy": 1.0, "color": "#ffe6c0"},
    {"x": -14, "y": 2.6, "z": 6, "range": 10, "energy": 1.0, "color": "#ffe6c0"},
    {"x": -22, "y": 2.7, "z": -6, "range": 8, "energy": 0.9, "color": "#ffe6c0"},
    {"x": -22, "y": 2.7, "z": 0, "range": 8, "energy": 0.9, "color": "#ffe6c0"},
    {"x": -22, "y": 2.7, "z": 6, "range": 8, "energy": 0.9, "color": "#ffe6c0"},
    {"x": -12, "y": 4.0, "z": -12, "range": 12, "energy": 1.1, "color": "#ffd9a0"},
    {"x": -4, "y": 4.0, "z": -18, "range": 10, "energy": 1.0, "color": "#ffd9a0"},
    {"x": -11, "y": 4.4, "z": -19, "range": 6, "energy": 0.8, "color": "#ffd9a0"},
    {"x": 3, "y": 3.0, "z": -14, "range": 10, "energy": 1.0, "color": "#cfe6ff"},
    {"x": 9, "y": 3.0, "z": -19, "range": 9, "energy": 0.9, "color": "#cfe6ff"},
    {"x": 20, "y": 2.8, "z": -16, "range": 10, "energy": 1.0, "color": "#ff5a4a"},
    {"x": 18, "y": 3.2, "z": -6, "range": 10, "energy": 1.0, "color": "#ffe6c0"},
    {"x": 18, "y": 2.9, "z": 4, "range": 10, "energy": 1.0, "color": "#ffe6c0"},
    {"x": 26, "y": 2.9, "z": -4, "range": 9, "energy": 0.9, "color": "#dfe9ff"},
    {"x": 26, "y": 2.9, "z": 4, "range": 9, "energy": 0.9, "color": "#dfe9ff"},
]


PROPS += [
    prop("灯带 广场 北", 0, -7.75, 8, 0.08, 0.12, "strip_orange", y=4.9, collision=False),
    prop("灯带 广场 东", 11.75, 4, 0.08, 6, 0.12, "strip_teal", y=3.8, collision=False),
    prop("灯带 诊所", 11.75, -16, 0.08, 4, 0.12, "strip_teal", y=2.9, collision=False),
    prop("灯带 温室", 10, 10.1, 6, 0.08, 0.1, "strip_green", y=3.4, collision=False),
    prop("灯带 接驳口", -22, 10.1, 10, 0.08, 0.1, "strip_orange", y=3.9, collision=False),
    prop("灯带 隔离", 11.8, -21, 0.08, 2, 0.12, "strip_red", y=2.6, collision=False),
    prop("灯带 宿舍", -15.75, 2, 0.08, 4, 0.1, "strip_orange", y=2.6, collision=False),
]
LIGHTS += [
    {"x": 8, "y": 3.8, "z": 2, "range": 8, "energy": 1.2, "color": "#2aa8c8"},
    {"x": -8, "y": 3.8, "z": 4, "range": 7, "energy": 1.0, "color": "#ff8a3a"},
    {"x": -9.8, "y": 3.2, "z": -6.0, "range": 7, "energy": 1.2, "color": "#ffd9a0"},
    {"x": 7.0, "y": 3.2, "z": 6.0, "range": 7, "energy": 1.2, "color": "#ffe6c0"},
    {"x": 0.0, "y": 4.3, "z": 0.0, "range": 5, "energy": 0.55, "color": "#b8d8a8"},
    {"x": -10.0, "y": 2.9, "z": -2.0, "range": 8, "energy": 1.5, "color": "#ffd9a0"},
    {"x": 10.0, "y": 2.9, "z": -1.0, "range": 8, "energy": 1.5, "color": "#ffe6c0"},
    {"x": 7.0, "y": 3.0, "z": 6.0, "range": 8, "energy": 1.4, "color": "#ffd9a0"},
    {"x": -9.8, "y": 2.5, "z": -6.4, "range": 7, "energy": 1.6, "color": "#ffd9a0"},
    {"x": -15.7, "y": 2.5, "z": -2, "range": 6, "energy": 0.8, "color": "#2aa8c8"},
]

SPEC = {
    "id": "life_1",
    "display_name": "生活区·栖木环",
    "raid_time_limit": 420.0,
    "root_name": "LifeMap",
    "footprint": {"x1": FOOT[0], "x2": FOOT[1], "z1": FOOT[2], "z2": FOOT[3]},
    "player": {"x": -24, "y": 1.0, "z": 17, "yaw": -90},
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
}


SPEC["theme"] = {
    "floor_by_zone": {
        "dock": "floor_metal", "warm": "floor_wood", "clinic": "floor_tile_cool",
        "green": "floor_tile_green", "hazard": "floor_hazard", "extract": "floor_metal",
    },
    "floor_by_room": {
        "宿舍 A": "floor_carpet", "宿舍 B": "floor_carpet", "宿舍 C": "floor_carpet",
        "休息室": "floor_carpet", "食堂 / 厨房": "floor_wood", "生活广场": "floor_tile_warm",
        "诊所": "floor_tile_cool",
    },
    "floor": "floor_wood",
    "wall": "wall_panel64",
    "lintel": "wall_panel64",
    "ceiling": "ceil_panel",
    "trim": "trim_metal",
    "prop_cover": "metal_grey",
    "containers": ["container_blue"],
    "wood": "wood_warm",
    "fabric": "fabric_grey",
    "metal": "metal_grey",
    "hazard": "wall_hazard",
    "cold": "metal_white",
    "glass": "glass",
    "catwalk": "metal_deck",
    "door": "door_metal",
    "ambient": 1.2,
    "fog_density": 0.0025,
}

# ---------------------------------------------------------------- 校验


def validate():
    # 房间不得重叠
    for i, a in enumerate(ROOMS):
        for b in ROOMS[i + 1:]:
            if a["x1"] < b["x2"] and a["x2"] > b["x1"] and a["z1"] < b["z2"] and a["z2"] > b["z1"]:
                raise SystemExit(f"房间重叠: {a['name']} / {b['name']}")
    # 门洞必须落在两条房间的公共边上
    for o in OPENINGS:
        if o["axis"] == "z":
            left = [r for r in ROOMS if abs(r["z1"] - o["fixed"]) < 1e-6 or abs(r["z2"] - o["fixed"]) < 1e-6]
            left = [r for r in left if r["x1"] <= o["start"] and r["x2"] >= o["end"]]
            if len(left) < 2:
                print("警告：门洞可能只挨着一个房间", o, [r["name"] for r in left])
        else:
            near = [r for r in ROOMS if abs(r["x1"] - o["fixed"]) < 1e-6 or abs(r["x2"] - o["fixed"]) < 1e-6]
            near = [r for r in near if r["z1"] <= o["start"] and r["z2"] >= o["end"]]
            if len(near) < 2:
                print("警告：门洞可能只挨着一个房间", o, [r["name"] for r in near])


# ---------------------------------------------------------------- 预览图

COLORS = {
    "dock": (74, 84, 96),
    "warm": (96, 84, 70),
    "clinic": (76, 92, 108),
    "green": (66, 94, 78),
    "hazard": (110, 62, 58),
    "extract": (54, 92, 72),
}


def render():
    s = 11
    pad = 70
    w = int((FOOT[1] - FOOT[0]) * s) + pad * 2
    h = int((FOOT[3] - FOOT[2]) * s) + pad * 2 + 70
    img = Image.new("RGB", (w, h), (22, 24, 28))
    d = ImageDraw.Draw(img, "RGBA")

    def X(x):
        return pad + (x - FOOT[0]) * s

    def Z(z):
        return pad + (z - FOOT[2]) * s

    font_path = "C:/Windows/Fonts/msyh.ttc"
    try:
        f_big = ImageFont.truetype(font_path, 18)
        f_mid = ImageFont.truetype(font_path, 13)
        f_small = ImageFont.truetype(font_path, 11)
    except OSError:
        f_big = f_mid = f_small = ImageFont.load_default()

    d.text((pad, 18), "生活区 · 栖木环  (56 × 44 m)", font=f_big, fill=(235, 240, 250))
    d.text((pad, 42), "北 ↑  蓝=出生 / 绿=撤离 / 红=敌人点 / 橙=巡逻 / 紫=掩体 / 黄=容器", font=f_small, fill=(160, 168, 180))

    # 房间
    for r in ROOMS:
        c = COLORS.get(r["floor"], (80, 80, 80))
        d.rectangle([X(r["x1"]), Z(r["z1"]), X(r["x2"]), Z(r["z2"])], fill=c + (110,), outline=(190, 196, 206, 200), width=2)
        cx = (X(r["x1"]) + X(r["x2"])) / 2
        cz = (Z(r["z1"]) + Z(r["z2"])) / 2
        label = r["name"]
        bb = d.textbbox((0, 0), label, font=f_mid)
        d.text((cx - (bb[2] - bb[0]) / 2, cz - 8), label, font=f_mid, fill=(245, 245, 240))
        size_txt = f'{abs(r["x2"]-r["x1"]):.0f}×{abs(r["z2"]-r["z1"]):.0f}'
        bb2 = d.textbbox((0, 0), size_txt, font=f_small)
        d.text((cx - (bb2[2] - bb2[0]) / 2, cz + 8), size_txt, font=f_small, fill=(180, 184, 190))

    # 家具
    for p in PROPS:
        x1 = p["x"] - p["w"] / 2
        x2 = p["x"] + p["w"] / 2
        z1 = p["z"] - p["d"] / 2
        z2 = p["z"] + p["d"] / 2
        d.rectangle([X(x1), Z(z1), X(x2), Z(z2)], fill=(160, 164, 170, 70), outline=(200, 204, 210, 110), width=1)

    # 门洞：把墙画成缺口的效果
    for o in OPENINGS:
        if o["axis"] == "z":
            x1, x2, z = X(o["start"]), X(o["end"]), Z(o["fixed"])
            d.line([x1, z, x2, z], fill=(20, 20, 20, 255), width=4)
            if o["kind"] == "gate":
                d.line([x1, z, x2, z], fill=(255, 90, 60, 255), width=3)
            elif o["kind"] == "door":
                d.line([x1, z, x2, z], fill=(240, 160, 70, 255), width=3)
            else:
                d.line([x1, z, x2, z], fill=(120, 200, 255, 200), width=3)
        else:
            z1, z2, x = Z(o["start"]), Z(o["end"]), X(o["fixed"])
            d.line([x, z1, x, z2], fill=(20, 20, 20, 255), width=4)
            if o["kind"] == "gate":
                d.line([x, z1, x, z2], fill=(255, 90, 60, 255), width=3)
            elif o["kind"] == "door":
                d.line([x, z1, x, z2], fill=(240, 160, 70, 255), width=3)
            else:
                d.line([x, z1, x, z2], fill=(120, 200, 255, 200), width=3)

    # 封条
    for b in BULKHEADS:
        if b["axis"] == "x":
            x, z1, z2 = X(b["fixed"]), Z(b["start"]), Z(b["end"])
            d.line([x, z1, x, z2], fill=(255, 70, 60, 255), width=6)
        else:
            z, x1, x2 = Z(b["fixed"]), X(b["start"]), X(b["end"])
            d.line([x1, z, x2, z], fill=(255, 70, 60, 255), width=6)

    # 物资
    for l in LOOT:
        cx, cz = X(l["x"]), Z(l["z"])
        col = (245, 205, 80) if l["pool"] == "basic" else (120, 220, 150)
        d.ellipse([cx - 4, cz - 4, cx + 4, cz + 4], fill=col, outline=(30, 30, 30))
    for g in GROUND_SPAWNS:
        cx, cz = X(g["x"]), Z(g["z"])
        d.ellipse([cx - 3, cz - 3, cx + 3, cz + 3], fill=(120, 200, 255), outline=(30, 30, 30))

    # 敌人点 / 巡逻 / 掩体
    for e in SPAWNS:
        cx, cz = X(e["x"]), Z(e["z"])
        d.line([cx - 5, cz - 5, cx + 5, cz + 5], fill=(255, 80, 70), width=3)
        d.line([cx - 5, cz + 5, cx + 5, cz - 5], fill=(255, 80, 70), width=3)
    for p in PATROLS:
        cx, cz = X(p["x"]), Z(p["z"])
        d.polygon([(cx, cz - 6), (cx + 6, cz), (cx, cz + 6), (cx - 6, cz)], outline=(255, 160, 70), width=2)
    for c in COVERS:
        cx, cz = X(c["x"]), Z(c["z"])
        d.rectangle([cx - 4, cz - 4, cx + 4, cz + 4], outline=(190, 130, 230), width=2)

    # 撤离
    for e in EXTRACTS:
        cx, cz = X(e["x"]), Z(e["z"])
        d.rectangle([cx - 10, cz - 10, cx + 10, cz + 10], fill=(70, 220, 120, 110), outline=(120, 255, 160), width=3)
        d.text((cx - 4, cz - 6), "撤", font=f_mid, fill=(10, 30, 15))

    # 出生点
    px, pz = X(SPEC["player"]["x"]), Z(SPEC["player"]["z"])
    d.polygon([(px, pz - 12), (px + 9, pz + 8), (px - 9, pz + 8)], fill=(90, 160, 255), outline=(230, 240, 255))
    d.text((px - 22, pz + 12), "出生", font=f_small, fill=(180, 215, 255))

    # 比例尺 / 指北
    bx, by = pad, h - 40
    d.line([bx, by, bx + 10 * s, by], fill=(220, 220, 220), width=3)
    d.text((bx, by + 5), "10 m", font=f_small, fill=(220, 220, 220))
    d.text((w - pad - 40, pad - 28), "N ↑", font=f_mid, fill=(230, 230, 230))

    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_PNG)
    print("wrote", OUT_PNG)


if __name__ == "__main__":
    validate()
    OUT_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(json.dumps(SPEC, ensure_ascii=False, indent=2), encoding="utf-8")
    print("wrote", OUT_JSON)
    render()
