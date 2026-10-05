"""
生成冰雹贴图 - 纯平面不规则图形 + 一半规则一半不规则 + 三点渐变色块高光（无描边）
"""
from PIL import Image, ImageDraw, ImageFilter
import math
import random

SIZE = 64
img = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))

# 4倍超采样抗锯齿
BIG = SIZE * 4
big_img = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
draw = ImageDraw.Draw(big_img)

cx = BIG // 2
cy = BIG // 2
R = BIG * 0.36

random.seed(777)

# 生成不规则图形：右边横平竖直（规则），左边凹凸（不规则）
vertices = []
# 顶部：从左到右，右边部分是水平直线
# 右上顶点（规则角）
top_right = (cx + R, cy - R * 0.7)
vertices.append(top_right)
# 右中（竖直线，规则边）
right_mid = (cx + R * 1.05, cy)
vertices.append(right_mid)
# 右下顶点（规则角）
bottom_right = (cx + R, cy + R * 0.7)
vertices.append(bottom_right)
# 底部：从右到左，右边部分水平
bottom_mid_right = (cx + R * 0.3, cy + R * 0.95)
vertices.append(bottom_mid_right)
# 左下区域：不规则凹凸
num_left_bottom = 4
for i in range(num_left_bottom):
    t = (i + 1) / (num_left_bottom + 1)
    angle = math.pi * (0.5 + t * 0.5)  # 从底部到左侧
    r = R * random.uniform(0.85, 1.10)
    x = cx + r * math.cos(angle)
    y = cy + r * math.sin(angle)
    vertices.append((x, y))
# 左上区域：不规则凹凸
num_left_top = 4
for i in range(num_left_top):
    t = i / num_left_top
    angle = math.pi * (1.0 + t * 0.5)  # 从左侧到顶部
    r = R * random.uniform(0.88, 1.08)
    x = cx + r * math.cos(angle)
    y = cy + r * math.sin(angle)
    vertices.append((x, y))
# 顶部左半：连接回右上
top_mid_left = (cx - R * 0.3, cy - R * 0.95)
vertices.append(top_mid_left)

# 蒙版
mask = Image.new('L', (BIG, BIG), 0)
ImageDraw.Draw(mask).polygon(vertices, fill=255)

# 基础填充：淡蓝渐变（上亮下暗）
base = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
base_pixels = base.load()
for y in range(BIG):
    for x in range(BIG):
        if mask.getpixel((x, y)) > 0:
            t = (y - (cy - R)) / (2 * R)
            t = max(0, min(1, t))
            r = int(205 - 45 * t)
            g = int(228 - 35 * t)
            b = int(250 - 15 * t)
            a = 235
            base_pixels[x, y] = (r, g, b, a)

big_img = Image.alpha_composite(big_img, base)

# 三点高光：在右上角规则边那里，纯渐变色块，无描边
# 高光1：最大，右上角
hl1 = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
hl1_draw = ImageDraw.Draw(hl1)
# 用多边形画一个柔和的色块，然后模糊
hl1_draw.polygon([
    (cx + R * 0.1, cy - R * 0.65),
    (cx + R * 0.85, cy - R * 0.55),
    (cx + R * 0.9, cy - R * 0.15),
    (cx + R * 0.2, cy - R * 0.05),
], fill=(255, 255, 255, 90))
hl1 = hl1.filter(ImageFilter.GaussianBlur(BIG * 0.025))
big_img = Image.alpha_composite(big_img, hl1)

# 高光2：中等，右中偏上
hl2 = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
hl2_draw = ImageDraw.Draw(hl2)
hl2_draw.polygon([
    (cx + R * 0.3, cy - R * 0.1),
    (cx + R * 0.85, cy - R * 0.05),
    (cx + R * 0.8, cy + R * 0.25),
    (cx + R * 0.35, cy + R * 0.2),
], fill=(255, 255, 255, 65))
hl2 = hl2.filter(ImageFilter.GaussianBlur(BIG * 0.028))
big_img = Image.alpha_composite(big_img, hl2)

# 高光3：小，右下
hl3 = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
hl3_draw = ImageDraw.Draw(hl3)
hl3_draw.polygon([
    (cx + R * 0.4, cy + R * 0.3),
    (cx + R * 0.8, cy + R * 0.35),
    (cx + R * 0.75, cy + R * 0.6),
    (cx + R * 0.45, cy + R * 0.55),
], fill=(255, 255, 255, 50))
hl3 = hl3.filter(ImageFilter.GaussianBlur(BIG * 0.03))
big_img = Image.alpha_composite(big_img, hl3)

# 内部小气泡（2个，偏左侧不规则区域）
bub = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
bub_draw = ImageDraw.Draw(bub)
bub_draw.ellipse([cx - R * 0.5, cy - R * 0.1, cx - R * 0.5 + BIG*0.03, cy - R * 0.1 + BIG*0.03], fill=(255, 255, 255, 70))
bub_draw.ellipse([cx - R * 0.3, cy + R * 0.3, cx - R * 0.3 + BIG*0.025, cy + R * 0.3 + BIG*0.025], fill=(255, 255, 255, 60))
bub = bub.filter(ImageFilter.GaussianBlur(BIG * 0.005))
big_img = Image.alpha_composite(big_img, bub)

# 深蓝色轮廓边
outline = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
ol_draw = ImageDraw.Draw(outline)
ol_draw.polygon(vertices, outline=(45, 85, 155, 200), width=3)
outline = outline.filter(ImageFilter.GaussianBlur(BIG * 0.002))
big_img = Image.alpha_composite(big_img, outline)

# 缩小
img = big_img.resize((SIZE, SIZE), Image.LANCZOS)

out = r"D:\练手\PVZ-Godot_dream_20260101_v1.1.1\PVZ-Godot_dream_20260101_v1.1.1\assets\image\particles\hail.png"
img.save(out)
print(f"纯平面不规则冰雹生成完成: {out}")
