"""
生成冰雹贴图 - 圆润立方体（圆角冰块）+ 三面不同色 + 自然面高光
"""
from PIL import Image, ImageDraw, ImageFilter
import math

SIZE = 64
img = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))

# 用一个更大的画布画，然后缩小抗锯齿
BIG = SIZE * 4
big_img = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
draw = ImageDraw.Draw(big_img)

cx = BIG // 2
cy = BIG // 2

# 圆润立方体参数
s = BIG * 0.28  # 立方体半宽
h = BIG * 0.12  # 顶面高度
corner_r = BIG * 0.06  # 圆角半径

# 等轴测立方体的三个面（带圆角效果）
# 顶面（最亮）
top_color = (215, 238, 255, 240)
# 左面（中等）
left_color = (175, 205, 240, 235)
# 右面（最暗）
right_color = (135, 170, 220, 235)

# 顶面四个点（圆润菱形）
top_pts = [
    (cx, cy - h - s),
    (cx + s, cy - h),
    (cx, cy - h + s),
    (cx - s, cy - h),
]

# 左面四个点
left_pts = [
    (cx - s, cy - h),
    (cx, cy - h + s),
    (cx, cy + s),
    (cx - s, cy + s - h),
]

# 右面四个点
right_pts = [
    (cx + s, cy - h),
    (cx, cy - h + s),
    (cx, cy + s),
    (cx + s, cy + s - h),
]

# 画三个面
draw.polygon(top_pts, fill=top_color)
draw.polygon(left_pts, fill=left_color)
draw.polygon(right_pts, fill=right_color)

# 用高斯模糊模拟圆角边缘（先画一个蒙版，然后模糊边缘）
# 实际上，我们可以通过给整个形状加一个轻微的模糊来模拟圆润
big_img = big_img.filter(ImageFilter.GaussianBlur(radius=BIG*0.008))

# 重新画一遍面（模糊后颜色变淡，再叠一层）
draw = ImageDraw.Draw(big_img)
draw.polygon(top_pts, fill=(220, 240, 255, 180))
draw.polygon(left_pts, fill=(180, 208, 242, 160))
draw.polygon(right_pts, fill=(140, 175, 225, 160))

# 顶面自然高光（面的上半部分更亮，不是圆点）
hl_layer = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
hl_draw = ImageDraw.Draw(hl_layer)
# 顶面高光：一个大的柔和亮区
hl_draw.polygon([
    (cx - s*0.7, cy - h - s*0.5),
    (cx + s*0.3, cy - h - s*0.7),
    (cx + s*0.6, cy - h - s*0.1),
    (cx - s*0.4, cy - h + s*0.2),
], fill=(255, 255, 255, 100))
hl_layer = hl_layer.filter(ImageFilter.GaussianBlur(BIG*0.02))
big_img = Image.alpha_composite(big_img, hl_layer)

# 左面高光
hl_layer2 = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
hl_draw2 = ImageDraw.Draw(hl_layer2)
hl_draw2.polygon([
    (cx - s*0.8, cy - h + s*0.1),
    (cx - s*0.2, cy - h + s*0.5),
    (cx - s*0.3, cy + s*0.6),
    (cx - s*0.9, cy + s*0.3),
], fill=(255, 255, 255, 60))
hl_layer2 = hl_layer2.filter(ImageFilter.GaussianBlur(BIG*0.025))
big_img = Image.alpha_composite(big_img, hl_layer2)

# 内部小气泡（2个，自然分布）
bub_layer = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
bub_draw = ImageDraw.Draw(bub_layer)
# 气泡1：左面
bub_draw.ellipse([cx - s*0.6, cy - s*0.1, cx - s*0.6 + BIG*0.025, cy - s*0.1 + BIG*0.025], fill=(255, 255, 255, 80))
# 气泡2：右面
bub_draw.ellipse([cx + s*0.3, cy + s*0.2, cx + s*0.3 + BIG*0.02, cy + s*0.2 + BIG*0.02], fill=(255, 255, 255, 70))
bub_layer = bub_layer.filter(ImageFilter.GaussianBlur(BIG*0.005))
big_img = Image.alpha_composite(big_img, bub_layer)

# 深蓝色轮廓边（圆润）
outline = Image.new('RGBA', (BIG, BIG), (0, 0, 0, 0))
ol_draw = ImageDraw.Draw(outline)
ol_draw.polygon(top_pts, outline=(50, 90, 160, 200), width=3)
ol_draw.polygon(left_pts, outline=(50, 90, 160, 180), width=3)
ol_draw.polygon(right_pts, outline=(50, 90, 160, 180), width=3)
outline = outline.filter(ImageFilter.GaussianBlur(BIG*0.003))
big_img = Image.alpha_composite(big_img, outline)

# 缩小到目标尺寸
img = big_img.resize((SIZE, SIZE), Image.LANCZOS)

# 保存
out = r"D:\练手\PVZ-Godot_dream_20260101_v1.1.1\PVZ-Godot_dream_20260101_v1.1.1\assets\image\particles\hail.png"
img.save(out)
print(f"圆润立方体冰雹生成完成: {out} ({SIZE}x{SIZE})")
