extends Node2D

## 天气站电子表：独立场景，管理时间走时与显示
## 用法：在主场景中实例化，调用 start() 显示并走时，stop() 隐藏，reset() 重置为 8:00

@onready var editbox: NinePatchRect = $Editbox
@onready var sunny_icon: Sprite2D = $SunnyIcon
@onready var hour_tens: Label = $HourTens
@onready var hour_ones: Label = $HourOnes
@onready var colon: Label = $Colon
@onready var minute_tens: Label = $MinuteTens
@onready var minute_ones: Label = $MinuteOnes
@onready var temp_tens: Label = $TempTens
@onready var temp_ones: Label = $TempOnes

var _hour: int = 8
var _minute: int = 0
var _timer: float = 0.0
var _running: bool = false
var _temperature: int = 25
var _temp_timer: float = 0.0

func _ready() -> void:
	visible = false
	_update_digits()
	_update_temperature()

## 重置时间为 8:00
func reset() -> void:
	_hour = 8
	_minute = 0
	_timer = 0.0
	_temperature = 25
	_temp_timer = 0.0
	_update_digits()
	_update_temperature()

## 显示并开始走时
func start() -> void:
	reset()
	visible = true
	_running = true

## 停止并隐藏
func stop() -> void:
	_running = false
	visible = false

func _process(delta: float) -> void:
	if not _running:
		return
	_timer += delta
	if _timer >= 1.0:
		_timer -= 1.0
		_minute += 1
		if _minute >= 60:
			_minute = 0
			_hour += 1
			if _hour >= 24:
				_hour = 0
		_update_digits()
	# 温度每10秒判定一次：50%不变，50%变成相邻温度
	_temp_timer += delta
	if _temp_timer >= 10.0:
		_temp_timer -= 10.0
		_try_change_temperature()
		_update_temperature()

func _update_digits() -> void:
	var hh := "%02d" % _hour
	var mm := "%02d" % _minute
	hour_tens.text = hh[0]
	hour_ones.text = hh[1]
	colon.text = ":"
	minute_tens.text = mm[0]
	minute_ones.text = mm[1]

func _update_temperature() -> void:
	var t := "%02d" % _temperature
	temp_tens.text = t[0]
	temp_ones.text = t[1]

## 尝试改变温度：50%概率不变，50%变成相邻温度
## 以后有特殊事件（如暴雨、寒潮）时，在这个函数里扩展即可
func _try_change_temperature() -> void:
	# 50%概率温度不变
	if randi() % 2 == 0:
		return
	# 50%概率变成相邻温度
	if _temperature == 24:
		_temperature = 25
	elif _temperature == 26:
		_temperature = 25
	else:
		_temperature = 24 if randi() % 2 == 0 else 26
