"""
生成冰雹贴图 - 不规则多边形 + 多切面 + 三点高光 + 淡蓝透明
"""
from PIL import Image, ImageDraw, ImageFilter
import math
import random

SIZE = 64
cx = SIZE // 2
cy = SIZE // 2
R = SIZE // 2 - 4

img = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)

random.seed(2025)

# 1. 生成不规则多边形顶点（11边形，带随机偏移，右边更方左边更乱）
num_vertices = 11
vertices = []
for i in range(num_vertices):
    angle = 2 * math.pi * i / num_vertices - math.pi / 2
    angle_deg = math.degrees(angle)
    # 右边规整，左边不规则
    if -60 <= angle_deg <= 60:
        r = R * random.uniform(0.98, 1.04)
    elif 120 <= angle_deg <= 240:
        r = R * random.uniform(0.85, 1.10)
    else:
        r = R * random.uniform(0.92, 1.06)
    x = cx + r * math.cos(angle)
    y = cy + r * math.sin(angle)
    vertices.append((x, y))

# 2. 从中心向各顶点连线，生成三角形切面，每个切面颜色不同
mask = Image.new('L', (SIZE, SIZE), 0)
ImageDraw.Draw(mask).polygon(vertices, fill=255)

# 蓝色调色板（淡蓝系，上亮下暗）
light_blues = [(225, 242, 255), (210, 232, 252), (195, 222, 248)]
mid_blues = [(175, 205, 240), (160, 192, 232), (145, 180, 225)]
dark_blues = [(125, 162, 210), (105, 145, 195), (85, 128, 180)]

for i in range(num_vertices):
    p1 = vertices[i]
    p2 = vertices[(i + 1) % num_vertices]
    face_cy = (p1[1] + p2[1] + cy) / 3
    t = (face_cy - (cy - R)) / (2 * R)
    if t < 0.3:
        palette = light_blues
    elif t < 0.55:
        palette = light_blues + mid_blues
    elif t < 0.75:
        palette = mid_blues + dark_blues
    else:
        palette = dark_blues
    color = random.choice(palette)
    variation = random.randint(-8, 8)
    color = (
        max(0, min(255, color[0] + variation)),
        max(0, min(255, color[1] + variation)),
        max(0, min(255, color[2] + variation)),
        235
    )
    draw.polygon([(cx, cy), p1, p2], fill=color)

# 3. 三点高光（不规则位置，大小不同）
hl_layer = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
hl_draw = ImageDraw.Draw(hl_layer)

# 高光1：左上，大椭圆
hl_draw.ellipse([cx - 16, cy - 18, cx - 2, cy - 6], fill=(255, 255, 255, 200))
# 高光2：中间偏右，中椭圆
hl_draw.ellipse([cx + 2, cy - 4, cx + 12, cy + 2], fill=(255, 255, 255, 160))
# 高光3：左下，小圆点
hl_draw.ellipse([cx - 10, cy + 8, cx - 4, cy + 14], fill=(255, 255, 255, 140))

hl_layer = hl_layer.filter(ImageFilter.GaussianBlur(1.2))
hl_masked = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
hl_masked.paste(hl_layer, (0, 0), mask)
img = Image.alpha_composite(img, hl_masked)

# 4. 内部小气泡（3个，偏左边）
bub_layer = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
bub_draw = ImageDraw.Draw(bub_layer)
bubble_positions = [
    (cx - 6, cy + 2, 2),
    (cx - 12, cy - 4, 1.5),
    (cx - 4, cy + 10, 1.5),
]
for bx, by, br in bubble_positions:
    bub_draw.ellipse([bx - br, by - br, bx + br, by + br], fill=(255, 255, 255, 100))
bub_layer = bub_layer.filter(ImageFilter.GaussianBlur(0.5))
bub_masked = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
bub_masked.paste(bub_layer, (0, 0), mask)
img = Image.alpha_composite(img, bub_masked)

# 5. 深蓝色轮廓边
outline_color = (40, 80, 150, 220)
for i in range(num_vertices):
    p1 = vertices[i]
    p2 = vertices[(i + 1) % num_vertices]
    draw.line([p1, p2], fill=outline_color, width=2)

# 6. 内部切面线（淡）
inner_line = (120, 165, 215, 80)
for i in range(num_vertices):
    draw.line([(cx, cy), vertices[i]], fill=inner_line, width=1)

# 7. 右下阴影
sh_layer = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
ImageDraw.Draw(sh_layer).ellipse([cx + 2, cy + 4, cx + R - 4, cy + R - 2], fill=(60, 100, 170, 35))
sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(3))
sh_masked = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
sh_masked.paste(sh_layer, (0, 0), mask)
img = Image.alpha_composite(img, sh_masked)

# 保存
out = r"D:\练手\PVZ-Godot_dream_20260101_v1.1.1\PVZ-Godot_dream_20260101_v1.1.1\assets\image\particles\hail.png"
img.save(out)
print(f"程序生成冰雹贴图完成: {out} ({SIZE}x{SIZE})")
