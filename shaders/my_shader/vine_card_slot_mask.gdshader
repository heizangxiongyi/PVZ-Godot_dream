shader_type canvas_item;

// ============================================================================
// 卡槽「只遮藤蔓」遮罩
// ============================================================================
//
// 用途：
//   藤蔓环的 z_index = 999，远高于选卡槽所在画布（游戏中 layer = -1），
//   所以第一行植物上的藤蔓环默认会盖在卡槽木板上，看起来很难看。
//   本 shader 做一件非常窄的事：像素落在「卡槽矩形」内时直接丢弃，
//   于是藤蔓看起来像是钻到卡槽下面去了。
//
// 为什么必须用 shader，而不能用一块普通半透明矩形：
//   普通矩形的遮挡规则是「在上面的整块遮住下面的全部」。
//   要想盖住藤蔓（z=999），矩形就得在 z>=1000，
//   可那个高度会连僵尸（z=30~280）、植物、小推车一起盖住。
//   唯一的办法是「只裁掉藤蔓自己的那部分像素」，别人完全不参与。
//
// 为什么用屏幕坐标（SCREEN_UV）而不是本地坐标：
//   卡槽在 CanvasLayer 里，固定贴在屏幕上、不跟随相机；
//   藤蔓跟着世界和相机走。用屏幕坐标判断后，
//   「卡槽挡藤蔓」这层关系自动成立 —— 无论藤蔓在世界哪个位置，
//   只要它的屏幕像素落进卡槽区域，就被裁掉。相机平移/缩放都不需要额外处理。
//
// 参数：
//   mask_rect_uv = (left, top, right, bottom)，卡槽矩形，屏幕 UV 空间，0~1
//   weather_rect_uv = (left, top, right, bottom)，天气站矩形，屏幕 UV 空间，0~1
//   tool_rect_uv = (left, top, right, bottom)，铲子+手套按钮的并集矩形，屏幕 UV 空间，0~1
//   mask_enabled = 总开关，关掉后藤蔓恢复原样（重新压在卡槽上面）
//
// 由 scripts/garden/card_slot_vine_mask.gd 每帧写入，不要手改。

uniform vec4 mask_rect_uv = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 weather_rect_uv = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 tool_rect_uv = vec4(0.0, 0.0, 0.0, 0.0);
uniform bool mask_enabled = false;

void fragment() {
	if (mask_enabled) {
		vec2 p = SCREEN_UV;
		// 落在卡槽范围内 → 丢弃
		bool in_card = (p.x >= mask_rect_uv.x && p.x <= mask_rect_uv.z
				&& p.y >= mask_rect_uv.y && p.y <= mask_rect_uv.w);
		// 落在天气站范围内 → 丢弃
		bool in_weather = (p.x >= weather_rect_uv.x && p.x <= weather_rect_uv.z
				&& p.y >= weather_rect_uv.y && p.y <= weather_rect_uv.w);
		// 落在铲子 / 手套按钮范围内 → 丢弃
		bool in_tool = (p.x >= tool_rect_uv.x && p.x <= tool_rect_uv.z
				&& p.y >= tool_rect_uv.y && p.y <= tool_rect_uv.w);
		if (in_card || in_weather || in_tool) {
			discard;
		}
	}
	// 其余像素什么都不做：fragment() 里的输入 COLOR 已经等于
	// 「顶点色 × modulate × self_modulate × 贴图颜色」，是引擎算好的最终色。
	// 千万不要再写 COLOR *= texture(TEXTURE, UV);
	// 那等于把贴图和 modulate(1.3) 又乘了一遍 —— 颜色会明显变暗、变浓，边缘也会变薄。
}
