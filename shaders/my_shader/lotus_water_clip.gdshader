shader_type canvas_item;

// ─────────────────────────────────────────────────────────────
// 藕花仙子 · 水面专用 shader（差集遮罩 + 可选模仿者灰度）
//
// ① 差集遮罩：种进水盆时把 `mask_tex` 覆盖区内的植物像素整块挖掉
//    （可视面积 = 植物 − 遮罩），遮罩本身不输出颜色；水盆自带水面美术。
// ② 模仿者灰度：`imitater_enabled = true` 时按 imitater.gdshader 同一套公式
//    把整株染灰。之所以要把灰度搬进来，是因为模仿者是用**父节点材质 +
//    use_parent_material = true** 给整株上色的，而那个开关会让人无视精灵
//    自己的材质 → 遮罩当场失效。把灰度并进本 shader 后，两个精灵改用自己
//    的材质即可「既要灰调又要挖洞」。
//
// 用法：挂在 Anim_idle / Anim_attack 上，`mask_enabled` 由脚本按格子地形开关，
//       `imitater_enabled` 由脚本在「这一株是模仿者」时打开。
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

// ── 模仿者灰度（默认值与 shader_material/imitater.tres 保持一致）──
uniform bool imitater_enabled = false;
uniform float gray_strength : hint_range(0.0, 1.0) = 0.85;   // 灰度强度
uniform float whiteness : hint_range(0.0, 1.0) = 0.1;        // 白化强度
uniform float brightness : hint_range(-1.0, 1.0) = 0.05;     // 亮度（加法）
uniform float contrast : hint_range(0.0, 3.0) = 1.2;         // 对比度

// 精灵自身局部坐标（centered=false 时就是 0..宽 / 0..高）。
// 自己声明 varying 传下去，不依赖 VERTEX 在 fragment 里是否可见。
varying vec2 v_local;
// 顶点阶段拿到的 modulate（含上层节点的 modulate），模仿者公式要乘它
varying vec4 v_modulate;

void vertex() {
	v_local = VERTEX;
	v_modulate = COLOR;
}

void fragment() {
	// 🔴 fragment 里的 COLOR 入场值已经是「modulate × 贴图」，不能拿它再乘一次贴图
	//    （否则等于把贴图平方，实测 119→77）。这里按模仿者 shader 的老规矩：
	//    自己采贴图 + 自己乘 v_modulate，这样灰度能作用在**乘 modulate 之前**，
	//    与父节点材质版 imitater 的公式逐项一致。
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = tex.rgb;

	if (imitater_enabled) {
		// 1. 加权灰度
		float gray = dot(rgb, vec3(0.299, 0.587, 0.114));
		// 2. 混原色
		rgb = mix(rgb, vec3(gray), gray_strength);
		// 3. 白化
		rgb = mix(rgb, vec3(1.0), whiteness);
		// 4. 亮度
		rgb = rgb + vec3(brightness);
		// 5. 对比度（以 0.5 为中心）
		rgb = (rgb - vec3(0.5)) * contrast + vec3(0.5);
		// 6. 限幅
		rgb = clamp(rgb, vec3(0.0), vec3(1.0));
	}

	// 7. 乘 modulate（冰冻/催眠染色、施肥大招 1.5 倍提亮都靠这一步）
	rgb *= v_modulate.rgb;
	float alpha = tex.a * v_modulate.a;

	if (mask_enabled) {
		// 局部坐标 + 裁剪框原点 = 回到 384×256 画布坐标系，再除以画布尺寸得到 UV。
		vec2 canvas_uv = (v_local + mask_canvas_offset) / mask_canvas_size;
		if (canvas_uv.x >= 0.0 && canvas_uv.x <= 1.0 && canvas_uv.y >= 0.0 && canvas_uv.y <= 1.0) {
			if (texture(mask_tex, canvas_uv).a > mask_threshold) {
				alpha = 0.0;
			}
		}
	}

	COLOR = vec4(rgb, alpha);
}
