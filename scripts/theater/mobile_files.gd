extends RefCounted
## 本地工程始终使用可原子替换的应用内路径。系统文档只用于导入和另存副本。
const STORE := "user://theater_projects"
const Archive := preload("res://scripts/theater/archive.gd")


static func native_available() -> bool:
	return OS.has_feature("android") and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


static func configure(dialog:FileDialog) -> void:
	dialog.access = FileDialog.ACCESS_USERDATA
	dialog.use_native_dialog = false
	dialog.display_mode = FileDialog.DISPLAY_LIST
	dialog.recent_list_enabled = false
	dialog.favorites_enabled = false
	dialog.hidden_files_toggle_enabled = false
	dialog.folder_creation_enabled = false
	dialog.file_filter_toggle_enabled = false
	dialog.deleting_enabled = false
	dialog.cancel_button_text = "取消"
	var button_size := Vector2(115,40)
	dialog.get_ok_button().custom_minimum_size = button_size
	dialog.get_cancel_button().custom_minimum_size = button_size
	if native_available():
		dialog.add_button("系统文件",true,"system").custom_minimum_size = button_size


static func prepare_local(dialog:FileDialog) -> bool:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STORE))!=OK:
		return false
	dialog.root_subfolder = STORE
	dialog.current_dir = STORE
	dialog.invalidate()
	return true


static func pick(mode:String,path:String,callback:Callable) -> bool:
	if not native_available():return false
	var save := mode=="save"
	var intent := DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if save else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var filename := (path.get_file() if path else "植物剧场.pstage") if save else ""
	var filter := "*.* ; 工程 ; */*"
	if save:filter = "*.pstage ; 植物剧场工程 ; application/octet-stream"
	elif mode=="audio":filter = "*.wav,*.mp3,*.ogg ; 声音 ; audio/*"
	elif mode in ["prop","background"]:filter = "*.png,*.jpg,*.jpeg,*.webp ; 图片 ; image/*"
	return DisplayServer.file_dialog_show("","",filename,false,intent,PackedStringArray([filter]),callback)==OK


static func save_copy(uri:String,archive:Archive,doc:Dictionary) -> String:
	# SAF 不提供同目录临时文件权限。先在私有目录完整打包，再流式写入目标。
	var cache := "user://theater-copy-%s.pstage" % Time.get_ticks_usec()
	if not archive.save(cache,doc):return archive.error
	var copied := _copy(cache,uri)
	DirAccess.remove_absolute(cache)
	return "" if copied else "请检查所选位置和可用空间。也可返回应用内保存。"


static func _copy(path:String,uri:String) -> bool:
	var src := FileAccess.open(path,FileAccess.READ)
	if not src:return false
	var dst := FileAccess.open(uri,FileAccess.WRITE)
	if not dst:return false
	var left := src.get_length()
	while left>0:
		var chunk := src.get_buffer(mini(left,65536))
		if chunk.is_empty() or not dst.store_buffer(chunk):return false
		left -= chunk.size()
	dst.flush()
	var ok := dst.get_error()==OK
	dst.close()
	return ok


static func media_type(uri:String) -> String:
	# Android 文档可能仅有编号，不能通过 URI 后缀判断解码器。
	var f := FileAccess.open(uri,FileAccess.READ)
	if not f:return ""
	var prefix := f.get_buffer(12)
	if prefix.size()<12:return ""
	var tag := prefix.slice(0,4).get_string_from_ascii()
	if prefix[0]==137 and tag.ends_with("PNG"):return "png"
	if prefix[0]==255 and prefix[1]==216 and prefix[2]==255:return "jpg"
	if tag=="RIFF":
		match prefix.slice(8,12).get_string_from_ascii():
			"WEBP":return "webp"
			"WAVE":return "wav"
	if tag=="OggS":return "ogg"
	if tag.begins_with("ID3") or (prefix[0]==255 and (prefix[1]&224)==224):return "mp3"
	return ""
