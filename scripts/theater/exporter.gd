extends Node
## 植物剧场离线渲染。按时间轴定位再读舞台纹理，帧率不受电脑预演速度影响。
signal progress(fraction: float, note: String)

const FPS := 24
const PATTERN := "frame_%06d.png"
const CANCELLED := "已取消导出"
const H264_X := "libx264"
const H264_JY := "libbytevc0"

# 每个任务只写自己独立的快照，限制同时在内存中的图片数量。
class FrameWrite:
	var image: Image
	var path: String
	var task: int
	var error := OK

	func save() -> void:
		error = image.save_png(path)


var _pending: Array[FrameWrite] = []
var _busy := false
var _cancelled := false
var _folder := ""
var _count := 0
var _pid := -1
var _cleaning := -1


func cancel() -> void:
	if _busy:
		_cancelled = true


func _exit_tree() -> void:
	if not _busy:
		return
	cancel()
	_stop_encoder()
	while not _pending.is_empty():
		_finish_first()
	if _cleaning >= 0:
		WorkerThreadPool.wait_for_task_completion(_cleaning)
	elif not _folder.is_empty():
		_clear_files(_folder,_count,false)


func _find_encoder() -> String:
	var windows := OS.get_name() == "Windows"
	var exe := "ffmpeg.exe" if windows else "ffmpeg"
	for folder in OS.get_environment("PATH").split(";" if windows else ":",false):
		var base := folder.strip_edges().trim_prefix('"').trim_suffix('"')
		if base.is_absolute_path() and FileAccess.file_exists(base.path_join(exe)):
			return base.path_join(exe)
	if not windows:
		return ""
	var installs := PackedStringArray()
	for name in ["LOCALAPPDATA","ProgramFiles","ProgramFiles(x86)"]:
		var location := OS.get_environment(name)
		if location.is_absolute_path():
			installs.append(location.path_join("JianyingPro/Apps"))
			installs.append(location.path_join("CapCut/Apps"))
			installs.append(location.path_join("剪映/JianyingPro"))
	for index in DirAccess.get_drive_count():
		var drive := DirAccess.get_drive_name(index)
		if drive.length() >= 2 and drive[1] == ":":
			installs.append(drive.left(2)+"/剪映/JianyingPro")
	for install in installs:
		if not (FileAccess.file_exists(install.path_join("JianyingPro.exe")) or FileAccess.file_exists(install.path_join("CapCut.exe"))):
			continue
		var dir := DirAccess.open(install)
		if not dir:
			continue
		var versions := dir.get_directories()
		versions.reverse()
		for version in versions:
			if not version.left(1).is_valid_int():
				continue
			var path := install.path_join(version).path_join(exe)
			if FileAccess.file_exists(path):
				return path
	return ""


func _finish_first() -> Error:
	var frame := _pending.pop_front() as FrameWrite
	WorkerThreadPool.wait_for_task_completion(frame.task)
	return frame.error


func _capture(view: SubViewport, seek: Callable, frames: int, size: Vector2i) -> String:
	for i in frames:
		if _cancelled:
			return CANCELLED
		if not is_instance_valid(view) or not seek.is_valid() or view.size != size:
			return "导出期间舞台已关闭或分辨率发生变化"
		seek.call(float(i)/FPS)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if _cancelled or not is_instance_valid(view):
			return CANCELLED
		var frame := FrameWrite.new()
		frame.image = view.get_texture().get_image()
		if not frame.image or frame.image.get_size() != size:
			return "无法读取舞台画面"
		frame.path = _folder.path_join(PATTERN % i)
		frame.task = WorkerThreadPool.add_task(frame.save)
		_pending.append(frame)
		_count += 1
		progress.emit(0.84*_count/frames, "渲染画面  %d / %d" % [_count,frames])
		if _pending.size() >= 3:
			while not WorkerThreadPool.is_task_completed(_pending.front().task):
				await get_tree().process_frame
			if _finish_first() != OK:
				return "画面写入失败，请检查磁盘空间和保存权限"
	return ""


func _audio_args(clips: Array, duration: float, args: PackedStringArray) -> String:
	var graph := PackedStringArray()
	var inputs := ""
	for clip in clips:
		if not clip is Dictionary:
			return "请检查音轨数据"
		var start := float(clip.get("start",0))
		var length := float(clip.get("length",duration))
		var offset := float(clip.get("offset",0))
		var gain := float(clip.get("volume",1))
		if not is_finite(start) or not is_finite(length) or not is_finite(offset) or not is_finite(gain):
			return "请检查音轨的起点、时长和音量"
		if start < 0:
			offset -= start
			length += start
			start = 0
		if start >= duration or length <= 0 or gain <= 0:
			continue
		var path := ProjectSettings.globalize_path(str(clip.get("path","")))
		var suffix := path.get_extension().to_lower()
		if not path.is_absolute_path() or suffix not in ["wav","ogg","mp3"] or not FileAccess.file_exists(path):
			return "找不到本地音频或格式不支持，请检查 " + path.get_file()
		# 输入强制为对应的本地音频格式。文件路径独立传参，滤镜只引用编号和数字。
		args.append_array(PackedStringArray(["-protocol_whitelist","file","-f",suffix,
			"-ss","%.6f"%maxf(offset,0),"-t","%.6f"%minf(length,duration-start),"-i",path]))
		var n := graph.size()+1
		graph.append(("[%d:a:0]asetpts=PTS-STARTPTS,aresample=48000,aformat=channel_layouts=stereo,"+
			"volume=%.6f,adelay=%d:all=1[a%d]") % [n,clampf(gain,0,2),roundi(start*1000),n])
		inputs += "[a%d]"%n
	if graph.is_empty():
		args.append_array(PackedStringArray(["-map","0:v:0","-an"]))
		return ""
	graph.append(inputs+"amix=inputs=%d:normalize=0,alimiter=limit=0.96:level=0,apad,atrim=duration=%.6f[mix]" % [graph.size(),duration])
	args.append_array(PackedStringArray(["-filter_complex",";".join(graph),"-map","0:v:0","-map","[mix]","-c:a","aac","-b:a","192k"]))
	return ""


func _stop_encoder() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1


func _encode(exe: String, args: PackedStringArray, codec: String) -> bool:
	var log_path := _folder.path_join("progress.txt")
	var out := _folder.path_join("movie.mp4")
	var params := args.duplicate()
	params.append_array(PackedStringArray(["-vf","pad=ceil(iw/2)*2:ceil(ih/2)*2",
		"-c:v",codec,"-pix_fmt","yuv420p","-threads","4","-crf","16",
		"-movflags","+faststart","-progress",log_path,out]))
	_pid = OS.create_process(exe,params,false)
	if _pid <= 0:
		return false
	var next_check := 0
	while OS.is_process_running(_pid):
		if _cancelled:
			_stop_encoder()
			return false
		if Time.get_ticks_msec() >= next_check:
			next_check = Time.get_ticks_msec()+250
			var log := FileAccess.open(log_path,FileAccess.READ)
			if log:
				var i := log.get_as_text().rsplit("frame=",true,1)[-1].get_slice("\n",0).to_int()
				progress.emit(0.84+0.14*clampf(float(i)/_count,0,1),"正在合成 MP4")
				log.close()
		await get_tree().process_frame
	var status := OS.get_process_exit_code(_pid)
	_pid = -1
	var succeeded := status == 0 and FileAccess.file_exists(out)
	if not succeeded:
		if FileAccess.file_exists(out):
			DirAccess.remove_absolute(out)
		if FileAccess.file_exists(log_path):
			DirAccess.remove_absolute(log_path)
	return succeeded


# 只清理此次生成的明确文件，不递归删除目录。
static func _clear_files(folder: String, count: int, keep_frames: bool) -> void:
	if not keep_frames:
		for i in count:
			DirAccess.remove_absolute(folder.path_join(PATTERN%i))
	for name in ["progress.txt","movie.mp4",".gdignore"]:
		var path := folder.path_join(name)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if not keep_frames:
		DirAccess.remove_absolute(folder)


func render(view: SubViewport, seek: Callable, duration: float, audio: Array, path: String) -> String:
	if _busy:
		return "已有导出任务进行中"
	if not is_inside_tree() or not is_instance_valid(view) or not view.is_inside_tree() or DisplayServer.get_name() == "headless":
		return "导出视频需要可渲染的舞台窗口"
	if not is_finite(duration) or duration <= 0:
		return "请先设置有效的影片时长"
	path = ProjectSettings.globalize_path(path)
	if not path.is_absolute_path() or path.get_extension().to_lower() != "mp4":
		return "请选择 .mp4 视频保存路径"
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		return "已有同名文件，请换个名字"
	var dir := path.get_base_dir()
	var folder := dir.path_join("剧场帧_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var exe := _find_encoder()
	var args := PackedStringArray(["-hide_banner","-nostdin","-loglevel","error","-n",
		"-framerate",str(FPS),"-i",folder.replace("%","%%").path_join(PATTERN)])
	if not exe.is_empty():
		var audio_error := _audio_args(audio,duration,args)
		if not audio_error.is_empty():
			return audio_error
	if DirAccess.make_dir_absolute(folder) != OK:
		return "无法创建导出目录，请检查路径和写入权限"
	# 导出到工程内时，避免编辑器将几百张临时 PNG 当作新增游戏素材。
	if ProjectSettings.localize_path(folder).begins_with("res://"):
		var ignore := FileAccess.open(folder.path_join(".gdignore"),FileAccess.WRITE)
		if ignore:
			ignore.close()
	_busy = true
	_cancelled = false
	_folder = folder
	var previous := view.render_target_update_mode
	var message := await _capture(view,seek,ceili(duration*FPS),view.size)
	if is_instance_valid(view):
		view.render_target_update_mode = previous
	while not _pending.is_empty():
		while not WorkerThreadPool.is_task_completed(_pending.front().task):
			await get_tree().process_frame
		if _finish_first() != OK:
			message = "写入失败，请检查磁盘空间"
	var keep := false
	if message.is_empty() and not _cancelled:
		progress.emit(0.84,"正在合成 MP4")
		var encoded := false
		if not exe.is_empty():
			var codecs := [H264_X,H264_JY]
			if exe.contains("JianyingPro") or exe.contains("CapCut"):
				codecs.reverse()
			for codec in codecs:
				if _cancelled:
					break
				encoded = await _encode(exe,args,codec)
				if encoded:
					break
		if not _cancelled:
			if not encoded:
				keep = true
				var cause := "未找到 FFmpeg" if exe.is_empty() else "视频编码失败，请检查 FFmpeg 和音频"
				message = cause+"。已保存每秒 24 帧的 PNG 序列，不含声音。\n"+folder
			elif FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path) or DirAccess.rename_absolute(folder.path_join("movie.mp4"),path) != OK:
				message = "目标文件已存在或无法写入，请换个路径"
	if _cancelled:
		message = CANCELLED
	_cleaning = WorkerThreadPool.add_task(_clear_files.bind(folder,_count,keep))
	while not WorkerThreadPool.is_task_completed(_cleaning):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_cleaning)
	_cleaning = -1
	_folder = ""
	_count = 0
	_busy = false
	if message.is_empty():
		progress.emit(1.0,"导出完成")
	return message
