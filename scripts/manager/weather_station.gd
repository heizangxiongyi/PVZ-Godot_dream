extends Node2D

## 天气站电子表：独立场景，管理时间走时与显示
## 用法：在主场景中实例化，调用 start() 显示并走时，stop() 隐藏，reset() 重置为 8:00

@onready var editbox: Sprite2D = $Editbox
@onready var sunny_icon: Sprite2D = $SunnyIcon
@onready var hour_tens: Label = $HourTens
@onready var hour_ones: Label = $HourOnes
@onready var colon: Label = $Colon
@onready var minute_tens: Label = $MinuteTens
@onready var minute_ones: Label = $MinuteOnes

var _hour: int = 8
var _minute: int = 0
var _timer: float = 0.0
var _running: bool = false

func _ready() -> void:
	visible = false
	_update_digits()

## 重置时间为 8:00
func reset() -> void:
	_hour = 8
	_minute = 0
	_timer = 0.0
	_update_digits()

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

func _update_digits() -> void:
	var hh := "%02d" % _hour
	var mm := "%02d" % _minute
	hour_tens.text = hh[0]
	hour_ones.text = hh[1]
	colon.text = ":"
	minute_tens.text = mm[0]
	minute_ones.text = mm[1]
