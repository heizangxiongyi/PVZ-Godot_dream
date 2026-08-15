shader_type canvas_item;

// 火苗专用：忽略祖先节点的调色（modulate），只显示贴图原色
void fragment() {
	COLOR = texture(TEXTURE, UV);
}
