# AI 美术工具清单（PZG 2D）

> 目标：用 AI 做**概念图、像素 sprite、图标、贴图、动画帧、去背景、放大**，最后进 Godot。
> 原则：AI 出草稿/变体，人工做最终像素清理；不要直接用“伪像素”图。

---

## 1. 工具分层

### A. 概念图 / 风格探索

| 工具 | 适合 | 注意 |
|---|---|---|
| Adobe Firefly | 概念图、风格变体、生成式填充、放大 | 官方称 Firefly 模型输出可用于商业项目；仍需看当前条款 |
| Scenario | 项目定制模型、角色/道具一致性、批量工作流 | 适合为 PZG 训练统一风格模型 |
| Leonardo.AI | 概念图、游戏资产探索、API | 适合快速出方案 |
| Midjourney | 氛围图、美术方向 | 文字/精确控制较弱 |

### B. 像素 sprite / 动画

| 工具 | 适合 | 注意 |
|---|---|---|
| PixelLab | 真像素网格、角色/道具/地图、Aseprite 插件、API | 适合 32/64/128 像素游戏 sprite |
| Retro Diffusion | 真像素网格、角色/怪物/物品/tileset、动画、Sprite Sheet | 有免费工具/试用；输出透明背景 |
| Aseprite / Pixelorama | 人工最终清理、调色板、帧动画、导出 SpriteFrames | AI 之后的必经步骤 |

### C. 局部修改 / 去背景

| 工具 | 适合 | 注意 |
|---|---|---|
| Krita AI Diffusion | 在 Krita 里 inpaint/outpaint/局部重绘 | 适合修手、修武器、加配件 |
| remove.bg | 批量去背景、透明 PNG | 像素图边缘仍需手动清理 |
| Photoshop Generative Fill | 概念图局部修改 | 与 Firefly 生态配合 |

### D. 放大 / 修复

| 工具 | 适合 | 注意 |
|---|---|---|
| Upscayl | 本地免费放大、批量 | 像素图不要用 AI 放大后当 sprite，会破坏网格 |
| Topaz Gigapixel | 高质量放大 | 付费；同样适合概念图/贴图，不适合原生像素图 |
| Real-ESRGAN | 本地/批量超分 | 适合贴图、概念图 |

### E. 视频/动态参考

- Runway / Pika：做动作参考、预告片镜头，不建议直接当 sprite 动画。
- Retro Diffusion Advanced Animations：单张角色图生成 walk/idle/attack 循环，适合快速出帧。

---

## 2. 推荐给 PZG 的组合

### 原型期（快）

```text
概念：Scenario / Leonardo / Firefly
sprite：PixelLab 或 Retro Diffusion
清理：Aseprite / Pixelorama
去背景：remove.bg 或 Retro Diffusion 内置
```

### 正式资产（可控）

```text
风格圣经 + 参考图
  ↓
Scenario 自定义模型 / Retro Diffusion My Styles
  ↓
PixelLab / Retro Diffusion 生成 32~128px sprite
  ↓
Aseprite 手动修像素、统一调色板
  ↓
Godot 导入（nearest、透明、SpriteFrames）
```

### 本地/离线

```text
ComfyUI + FLUX / SDXL + ControlNet + LoRA
Krita AI Diffusion 做局部修改
Upscayl 做概念图放大
```

适合有显卡、想批量/自动化、需要私密素材的流程。

---

## 3. Godot 导入要点

像素 sprite：

```text
Import:
  Filter = Nearest
  Mipmaps = Off
  Compress = Lossless
```

- 统一画布尺寸（如 32×32、64×64、128×128）
- 角色 pivot 放脚底
- 武器/配件分层导出，不要烘死
- 动画用 SpriteFrames，横向 sprite sheet
- 透明背景保留 alpha，不要预乘黑边

---

## 4. 授权注意

- Adobe Firefly 官方页面称 Firefly 模型输出可用于商业用途；仍要看 Adobe 生成式 AI 条款。
- Retro Diffusion FAQ 明确说输出可用于个人/商业游戏。
- PixelLab 需看当前服务条款/订阅。
- Stable Diffusion / FLUX 的不同模型许可证不同，商用前逐个确认。
- 不要用“某画师名字”做提示词；用项目自己的风格圣经和参考图。
- AI 生成素材建议保留生成记录/参数，方便后续替换和授权审计。

---

## 5. 参考链接

- PixelLab：<https://www.pixellab.ai/image-to-pixel-art>
- PixelLab 工具选择：<https://www.pixellab.ai/select-interface>
- Retro Diffusion：<https://retrodiffusion.ai/>
- Scenario 介绍：<https://help.scenario.com/articles/3401611429-introduction-to-scenario>
- Adobe Firefly：<https://www.adobe.com/products/firefly.html>
- Krita AI Diffusion：<https://kritaaidiffusion.com/>
- Upscayl：<https://upscayl.org/download>
- remove.bg：<https://www.remove.bg/f/overview>
- ComfyUI 文档：<https://docs.comfy.org/>
