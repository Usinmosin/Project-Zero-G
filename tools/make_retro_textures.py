"""生成 Quake 3 / Doom 风材质：亮度 -> 3 段色阶映射 + 面板线/铆钉/污渍，
再限色到 24 色、128px 逻辑分辨率（2× 最近邻输出 256px）。

为什么这么做：90 年代贴图靠"有限色阶 + 强对比"出风格，不是靠照片细节。
直接把照片降采样会糊成一团；先取亮度、再用 3 段色阶染色，才有 Doom/Q3 的块面感。

来源混用：
- 项目现有贴图 textures/world/*.png
- CC0 实拍底图（ambientCG，先下到 %TEMP%/retro_src/）

用法： python tools/make_retro_textures.py
"""

import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "textures", "world")
WEB_DIR = os.path.join(os.environ.get("TEMP", "."), "retro_src")
OUT_DIR = os.path.join(SRC_DIR, "retro")
SIZE = 128
UPSCALE = 2
PALETTE = 24

# ramp = (暗部, 中间调, 亮部)；panel = wall/floor/ceil/None
SETS = [
    {
        "id": "doom_base",
        "wall": ("proj", "metal_rust_panel.png", dict(ramp=((24, 16, 10), (96, 66, 38), (198, 158, 96)), grime=0.55, panel="wall")),
        "floor": ("proj", "floor_square.png", dict(ramp=((22, 20, 16), (86, 78, 62), (176, 160, 128)), grime=0.45, panel="floor")),
        "ceil": ("proj", "metal_dark_panel.png", dict(ramp=((14, 12, 12), (56, 52, 48), (128, 120, 110)), grime=0.6, panel="ceil")),
    },
    {
        "id": "q3_rust",
        "wall": ("proj", "metal_corrugated_rust.png", dict(ramp=((28, 14, 8), (104, 54, 26), (190, 118, 58)), grime=0.45, panel="wall")),
        "floor": ("proj", "metal_grate.png", dict(ramp=((10, 9, 8), (44, 38, 30), (104, 92, 74)), grime=0.2, panel=None)),
        "ceil": ("proj", "metal_deck.png", dict(ramp=((14, 12, 10), (70, 56, 40), (140, 112, 78)), grime=0.25, panel="ceil")),
    },
    {
        "id": "q3_blue",
        "wall": ("proj", "metal_corrugated_256.png", dict(ramp=((8, 12, 20), (38, 58, 82), (120, 156, 188)), grime=0.35, panel="wall")),
        "floor": ("proj", "metal_panel.png", dict(ramp=((8, 10, 16), (42, 54, 70), (112, 132, 160)), grime=0.5, panel="floor")),
        "ceil": ("proj", "metal_panel_v.png", dict(ramp=((8, 10, 14), (34, 44, 60), (110, 132, 164)), grime=0.55, panel="ceil")),
    },
    {
        "id": "doom_toxic",
        "wall": ("proj", "wall_painted_green.png", dict(ramp=((12, 18, 10), (52, 66, 32), (108, 122, 62)), grime=0.6, panel="wall")),
        "floor": ("proj", "floor_concrete_02.png", dict(ramp=((12, 16, 10), (52, 62, 34), (116, 130, 74)), grime=0.6, panel="floor")),
        "ceil": ("proj", "ceil_concrete.png", dict(ramp=((14, 16, 12), (56, 60, 46), (128, 132, 108)), grime=0.3, panel="ceil")),
    },
    {
        "id": "quake_stone",
        "wall": ("web", "Bricks097.jpg", dict(ramp=((10, 8, 8), (48, 38, 34), (120, 102, 92)), grime=0.6, panel=None)),
        "floor": ("web", "Tiles143.jpg", dict(ramp=((16, 16, 16), (72, 70, 64), (162, 158, 146)), grime=0.55, panel="floor")),
        "ceil": ("web", "Rock030.jpg", dict(ramp=((14, 12, 10), (62, 54, 46), (138, 126, 108)), grime=0.3, panel=None)),
    },
    {
        "id": "doom_marble",
        "wall": ("web", "Marble016.jpg", dict(ramp=((6, 10, 6), (26, 54, 30), (84, 126, 86)), grime=0.4, panel="wall")),
        "floor": ("web", "Onyx015.jpg", dict(ramp=((6, 8, 6), (30, 52, 32), (120, 150, 120)), grime=0.45, panel="floor")),
        "ceil": ("web", "Travertine009.jpg", dict(ramp=((14, 15, 13), (62, 66, 56), (146, 150, 132)), grime=0.4, panel="ceil")),
    },
]


def load_luminance(kind: str, name: str) -> np.ndarray:
    path = os.path.join(SRC_DIR if kind == "proj" else WEB_DIR, name)
    if not os.path.exists(path):
        raise FileNotFoundError(path)
    im = Image.open(path).convert("RGB")
    w, h = im.size
    side = min(w, h)
    im = im.crop(((w - side) // 2, (h - side) // 2, (w - side) // 2 + side, (h - side) // 2 + side))
    im = im.resize((SIZE, SIZE), Image.BOX)
    arr = np.asarray(im).astype(np.float32) / 255.0
    lum = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
    lo, hi = np.percentile(lum, 2), np.percentile(lum, 98)
    lum = np.clip((lum - lo) / max(hi - lo, 1e-3), 0.0, 1.0)
    # 轻度 S 曲线：让色阶更硬，像老贴图
    lum = np.clip((lum - 0.5) * 1.25 + 0.5, 0.0, 1.0)
    return lum


def ramp_lookup(ramp) -> np.ndarray:
    stops = np.array(ramp, dtype=np.float32)
    xs = np.array([0.0, 0.5, 1.0], dtype=np.float32)
    lut = np.zeros((256, 3), dtype=np.float32)
    for i in range(256):
        t = i / 255.0
        if t <= 0.5:
            a, b, f = stops[0], stops[1], t / 0.5
        else:
            a, b, f = stops[1], stops[2], (t - 0.5) / 0.5
        lut[i] = a + (b - a) * f
    return lut / 255.0


def add_detail(lum: np.ndarray, amount: float = 0.35) -> np.ndarray:
    """保留一点高频细节（划痕/纹理），避免色阶导出成纯色块。"""
    base = np.asarray(Image.fromarray((lum * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255.0
    detail = lum - base
    return np.clip(lum + detail * amount, 0.0, 1.0)


def add_grime(lum: np.ndarray, seed: int, amount: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    noise = rng.random((SIZE // 8, SIZE // 8)).astype(np.float32)
    noise = np.asarray(Image.fromarray((noise * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.BICUBIC)).astype(np.float32) / 255.0
    noise = np.clip((noise - 0.4) * 1.8, 0.0, 1.0)
    lum = lum * (1.0 - amount * 0.5 * noise)
    streaks = rng.random((SIZE, 1)).astype(np.float32)
    streaks = np.repeat(streaks, SIZE, axis=1)
    streaks = np.asarray(Image.fromarray((streaks * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1))).astype(np.float32) / 255.0
    lum = lum * (1.0 - amount * 0.35 * np.clip(streaks - 0.5, 0, 1))
    return np.clip(lum, 0.0, 1.0)


def draw_overlay(im: Image.Image, kind: str, seed: int) -> Image.Image:
    rng = random.Random(seed)
    d = ImageDraw.Draw(im, "RGBA")
    if kind == "wall":
        for x in (0, 64):
            d.line([(x, 0), (x, SIZE)], fill=(0, 0, 0, 110), width=1)
            d.line([(min(x + 1, SIZE - 1), 0), (min(x + 1, SIZE - 1), SIZE)], fill=(255, 240, 220, 40), width=1)
        for y in (0, 42, 84):
            d.line([(0, y), (SIZE, y)], fill=(0, 0, 0, 110), width=1)
            d.line([(0, min(y + 1, SIZE - 1)), (SIZE, min(y + 1, SIZE - 1))], fill=(255, 240, 220, 40), width=1)
        for x in (64, SIZE - 4):
            for y in (8, 46, 88):
                d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=(0, 0, 0, 150))
                d.point((x, y), fill=(236, 224, 200, 235))
                d.point((x - 1, y - 1), fill=(60, 48, 36, 200))
    elif kind == "floor":
        for v in (0, 64):
            d.line([(v, 0), (v, SIZE)], fill=(0, 0, 0, 90), width=1)
            d.line([(0, v), (SIZE, v)], fill=(0, 0, 0, 90), width=1)
        for _ in range(8):
            px, py = rng.randint(3, SIZE - 4), rng.randint(3, SIZE - 4)
            d.rectangle([px, py, px + rng.randint(1, 3), py + 1], fill=(0, 0, 0, 80))
    elif kind == "ceil":
        d.line([(0, 63), (SIZE, 63)], fill=(0, 0, 0, 120), width=1)
    for _ in range(10):
        x0, y0 = rng.randint(0, SIZE - 1), rng.randint(0, SIZE - 1)
        d.line([(x0, y0), (x0 + rng.randint(-2, 2), y0 + rng.randint(3, 12))], fill=rng.choice([(240, 232, 214, 60), (10, 8, 6, 80)]), width=1)
    return im


def render(kind: str, name: str, params: dict, seed: int) -> Image.Image:
    lum = load_luminance(kind, name)
    lum = add_detail(lum, 0.3)
    lum = add_grime(lum, seed, params["grime"])
    lut = ramp_lookup(params["ramp"])
    idx = np.clip((lum * 255).astype(np.int32), 0, 255)
    arr = lut[idx]
    im = Image.fromarray((arr * 255).astype(np.uint8), "RGB")
    im = draw_overlay(im, params["panel"], seed + 13)
    im = im.quantize(colors=PALETTE, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
    return im.resize((SIZE * UPSCALE, SIZE * UPSCALE), Image.NEAREST)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    count = 0
    for index, spec in enumerate(SETS):
        for surface in ("wall", "floor", "ceil"):
            kind, name, params = spec[surface]
            im = render(kind, name, params, seed=2000 + index * 17 + len(surface) * 3)
            out = os.path.join(OUT_DIR, f"{spec['id']}_{surface}.png")
            im.save(out)
            count += 1
            print(f"[retro] {spec['id']:<12} {surface:<5} <- {name}")
    print(f"[retro] 完成 {count} 张 -> textures/world/retro/")


if __name__ == "__main__":
    main()
