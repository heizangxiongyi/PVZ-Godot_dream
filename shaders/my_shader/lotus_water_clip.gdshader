shader_type canvas_item;

// ─────────────────────────────────────────────────────────────
// 藕花仙子 · 水盆形态的「差集」遮罩
//
// 目的：种进水盆时，把植物在 `mask_tex` 覆盖区域内的像素整块挖掉
//       （可视面积 = 植物 − 遮罩），遮罩本身不输出颜色。
//       水盆自带水面美术，挖掉之后露出来的是盆里的水。
//
// 用法：挂在 Anim_idle / Anim_attack 上，`mask_enabled` 由脚本按格子地形开关。
//       mask_tex 用玩家手绘的原始画布（384×256），不用 AtlasTexture，
//       因为 VERTEX + offset 能直接算回那块画布的坐标，跟裁剪框无关。
// ─────────────────────────────────────────────────────────────

uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform bool mask_enabled = false;
// 遮罩贴图那张画布的尺寸（水波 = 384×256）
uniform vec2 mask_canvas_size = vec2(384.0, 256.0);
// 当前精灵裁剪框在那张画布里的左上角（idle = (77,1)、attack = (74,1)）
uniform vec2 mask_canvas_offset = vec2(77.0, 1.0);
// alpha 超过这个值就算遮罩区。0 会把半透明边缘一起算进来
uniform float mask_threshold : hint_range(0.0, 1.0) = 0.05;

// 精灵自身局部坐标（centered=false 时就是 0..宽 / 0..高）。
// 自己声明 varying 传下去，不依赖 VERTEX 在 fragment 里是否可见。
varying vec2 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	if (mask_enabled) {
		// 局部坐标 + 裁剪框原点 = 回到 384×256 画布坐标系，再除以画布尺寸得到 UV。
		vec2 canvas_uv = (v_local + mask_canvas_offset) / mask_canvas_size;
		if (canvas_uv.x >= 0.0 && canvas_uv.x <= 1.0 && canvas_uv.y >= 0.0 && canvas_uv.y <= 1.0) {
			if (texture(mask_tex, canvas_uv).a > mask_threshold) {
				col.a = 0.0;
			}
		}
	}
	COLOR = col;
}
