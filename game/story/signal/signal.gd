extends Node3D
## An investigation at the south gate, the old boathouse and the village wireless.
signal transmission(speaker: String, message: String)
signal completed(result: Dictionary)

const Instruments := preload("res://story/signal/instruments.gd")
const Human := preload("res://characters/visuals/crew.gd")
const Navigation := preload("res://outpost/navigation.gd")
const MEET := Vector3(-3.0, 0, 15.5)
const ARCHIVE := Vector3(-14.75, 0, -1.15)
const ARCHIVE_FRONT := ARCHIVE + Vector3(0,0,1.40)
const RAKE := ARCHIVE + Vector3(1.66,0,0.69)
const WIRELESS := Vector3(1.75, 0, 6.35)
const BOARD := WIRELESS + Vector3(-0.49,0,1.43)
const DIAL := WIRELESS + Vector3(0.65,0,1.38)
const PULSE_PERIOD := 2.8
const CARRIERS := [4,9,12]
const VOICES := [
	preload("res://assets/signal/south.wav"),
	preload("res://assets/signal/north.wav"),
	preload("res://assets/signal/east.wav")
]
const HISS := preload("res://assets/signal/hiss.wav")

var stage := "meet"
var mark := 3
var disclosure := ""
var _position := MEET + Vector3.BACK*4
var _radio_clock := 0.0
var _settle := 0.0
var _ending := 0.0
var _pending_time := 0.0
var _pending := ""
var _active := false
var _mara_target := MEET
var _route := Navigation.new()
var _mara: Node3D
var _props := Instruments.new()
var _carrier := AudioStreamPlayer3D.new()
var _static := AudioStreamPlayer3D.new()
var _audio_channel := -1
var _audio_paused := false

func _ready() -> void:
	add_child(_props)
	_props.build(ARCHIVE, WIRELESS)
	_mara=Human.new()
	_mara.name="MaraVale"
	_mara.role="runner"
	add_child(_mara)
	_mara.position=MEET
	_mara.rotation.y=0.56
	_mara.set_pose("work",0.82)
	var receivers := Node3D.new()
	receivers.name="FieldSet"
	_mara.left_mitten().add_child(receivers)
	receivers.position=Vector3(0,-0.37,0)
	var parts := preload("res://characters/visuals/mesh.gd").new()
	parts.box(receivers,Vector3.ZERO,Vector3(0.105,0.163,0.063),Color("#343d39"))
	parts.taper(receivers,Vector3(0.035,0.05,0),Vector3(0.035,0.32,0),0.010,0.003,Color("#777572"),6)
	for i in 4:
		parts.box(receivers,Vector3(0,0.009-i*0.015,-0.034),Vector3(0.064,0.008,0.004),Color("#b8a578"))
	parts.bake()
	for sound in [_carrier,_static]:
		sound.unit_size=4
		sound.max_distance=18
		add_child(sound)
	_static.stream=_cycle(HISS)

func _cycle(asset: AudioStreamWAV) -> AudioStreamWAV:
	var stream := asset.duplicate() as AudioStreamWAV
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin=0
	stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
	return stream

func begin() -> void:
	stage="meet"
	mark=3
	disclosure=""
	_active=true
	_mara.show()
	_mara.get_node("VillagerBody").collision_layer=4
	_mara_target=MEET
	_mara.position=MEET
	_route.reset()
	_settle=0
	_ending=0
	_pending=""
	_position=MEET+Vector3.BACK*4
	_props.opened(false)
	_props.pen_trace.hide()
	_props.signal_level(mark,0,0)
	_radio_clock=0
	_audio_channel=-1
	_radio_at(MEET+Vector3.UP*1.27,1,0.85)
	transmission.emit("UNKNOWN", "South Watch. Two lamps on the ice. Is anyone still listening?")

func retire() -> void:
	_active=false
	stage="sent"
	_carrier.stop()
	_static.stop()
	_mara.hide()
	_mara.get_node("VillagerBody").collision_layer=0
	_props.opened(true)
	_props.reveal_chart()
	_props.advance(1.0,0.0)
	_props.signal_level(9,1.0,0.0)

func objective() -> String:
	match stage:
		"meet": return "Find Mara at the gate"
		"talk": return "Speak with Mara"
		"book": return "Read the watch book"
		"rake": return "Catch the carbon print"
		"chart","identify": return "Identify the second light"
		"receiver","tune": return "Tune the field receiver"
		"decide": return "Choose who hears Runa"
	return "North Cut answered"

func status() -> String:
	match stage:
		"meet","talk": return "SOUTH WATCH"
		"book": return "BOATHOUSE ARCHIVE"
		"rake": return "Raking light   %d%%" % roundi(_alignment(_position)*100)
		"chart","identify": return "Watch log   ━  ━  •"
		"receiver": return "NORTH CUT  ·  MARK 09"
		"tune": return "DIAL %02d   ·   %d%% carrier" % [mark,roundi(_strength()*100)]
		"decide": return "OPEN CHANNEL"
	return "SIGNAL LOCKED"

func destination() -> Vector3:
	match stage:
		"meet","talk": return MEET+Vector3(0.7,0,-1.03)
		"book": return ARCHIVE_FRONT
		"rake": return RAKE
		"chart","identify": return BOARD
	return DIAL

func _near(at: Vector3, target: Vector3, range_m: float) -> bool:
	return at.distance_squared_to(target) <= range_m*range_m

func _alignment(at: Vector3) -> float:
	# The spring inspection lamp pivots across the page as the player takes its side handle.
	var local := at-ARCHIVE
	if local.z < -0.40 or at.distance_to(ARCHIVE) > 2.32:
		return 0.0
	return smoothstep(0.20,1.45,local.x) * (1.0-smoothstep(1.1,2.25,absf(local.z)))

func action(at: Vector3) -> String:
	match stage:
		"meet","talk":
			return "TALK" if _near(at,_mara.position,2.45) else ""
		"book":
			return "OPEN LOG" if _near(at,ARCHIVE_FRONT,1.72) else ""
		"rake":
			return "LIFT PRINT" if _alignment(at)>=0.68 else ""
		"chart","identify":
			return "READ CHART" if _near(at,BOARD,1.60) else ""
		"receiver","tune":
			return "TUNE" if _near(at,DIAL,1.55) else ""
		"decide":
			return "ANSWER" if _near(at,DIAL,1.65) else ""
	return ""

func interact(at: Vector3) -> bool:
	if not _active or action(at).is_empty():
		return false
	_position=at
	match stage:
		"meet":
			stage="talk"
			transmission.emit("MARA", "I was nine when they closed North Cut. That was its call. I used to hear it through my bedroom wall.")
		"book":
			stage="rake"
			_props.opened(true)
			transmission.emit("WATCH BOOK", "21:10. “Iven left the wheel.” A whole sheet is missing. The lamp has a side handle.")
			_after(5.5,"MARA|Come around to the brass lamp. Look across the paper.")
		"rake":
			stage="chart"
			_pending=""
			_mara_target=WIRELESS+Vector3(-1.64,0,1.1)
			_route.reset()
			transmission.emit("CARBON COPY", "21:13. “Second light. Two long flashes, one short. Paid out the relief line.” Signed I. Vale.")
			_after(6.2,"MARA|Three minutes after they said he'd gone. Match those flashes against the wireless chart.")
		"chart":
			stage="identify"
			_pending=""
			transmission.emit("LIGHT LIST", "Every station has its own flash. Which one matches Iven’s carbon copy?")
		"receiver":
			stage="tune"
			_audio_channel=-1
			_radio_clock=0
			transmission.emit("MARA", "Turn the brass dial. When the two long calls and a short one come through clean, key the mic.")
		_: pass
	return true

func choices() -> PackedStringArray:
	if not _active or action(_position).is_empty():
		return PackedStringArray()
	match stage:
		"talk": return PackedStringArray(["What happened to Iven?", "Listen to the call", "Find the watch book"])
		"identify": return PackedStringArray(["South Bell   • • •", "North Cut   ━ ━ •", "East Bar   • ━"])
		"tune": return PackedStringArray(["Dial down", "Key the mic", "Dial up"])
		"decide": return PackedStringArray(["Broadcast Runa to the village","Keep the line with Mara"])
	return PackedStringArray()

func choose(index: int) -> void:
	if index < 0 or index >= choices().size(): return
	match stage:
		"talk":
			match index:
				0: transmission.emit("MARA","My brother ran the winch. The inquiry said he walked away. He hasn't set foot in the watch house since.")
				1:
					_radio_clock=0.0
					_carrier.play(0.0)
					transmission.emit("FIELD SET","Two long notes. A short one. Then the carrier drops.")
				2:
					stage="book"
					_mara_target=ARCHIVE+Vector3(-1.5,0,0.75)
					_route.reset()
					transmission.emit("MARA","They blamed my brother for losing that bridge. He kept a carbon under every entry. Come see.")
		"identify":
			if index!=1:
				transmission.emit("LIGHT LIST","South Bell repeats three short flashes." if index==0 else "East Bar gives one short, one long.")
				return
			stage="receiver"
			_props.reveal_chart()
			transmission.emit("MARA","North Cut. Mark nine. That set's been silent for six winters.")
		"tune":
			if index != 1:
				mark = wrapi(mark + (1 if index==2 else -1),1,14)
				_settle = 0.0
				_props.signal_level(mark,_strength(),_pulse(_station(),_radio_clock))
				return
			if mark!=9:
				var reply := "Only air. The needle can't hold there."
				if mark==4: reply="South Bell. Automatic harbor test. Three short."
				elif mark==12: reply="East Bar. Buoy house empty. Short, long."
				transmission.emit("FIELD SET", reply)
				return
			if _settle < 0.32:
				transmission.emit("MARA","Let the needle settle, then key it again.")
				return
			stage="decide"
			transmission.emit("RUNA","Mara? It's Runa. I came back for the cut pin. I'm on the far side and the bank's going.")
			_after(5.8,"MARA|I know that voice. The whole village can hear her if you open the relay.")
		"decide":
			disclosure="broadcast" if index==0 else "private"
			stage="sent"
			_pending=""
			_ending=3.4
			if disclosure=="broadcast":
				transmission.emit("SOUTH WATCH","All stations. Runa lives. North Cut crew, bring the rescue cradle.")
			else:
				transmission.emit("MARA","Just us, Runa. I won't let the village tell your story for you. Hold on.")

func _after(seconds: float, line: String) -> void:
	_pending_time=seconds
	_pending=line

func _station() -> int:
	var nearest := 0
	for i in CARRIERS.size():
		if absi(mark-CARRIERS[i])<absi(mark-CARRIERS[nearest]): nearest=i
	return nearest

func _strength() -> float:
	return exp(-0.96*pow(float(absi(mark-CARRIERS[_station()])),2))

func _pulse(channel: int, t: float) -> float:
	t=fmod(t,PULSE_PERIOD)
	var spans: Array = [
		[Vector2(0,0.14),Vector2(0.30,0.44),Vector2(0.60,0.74)],
		[Vector2(0,0.53),Vector2(0.71,1.24),Vector2(1.42,1.60)],
		[Vector2(0,0.18),Vector2(0.39,0.97)]][channel]
	for span: Vector2 in spans:
		if t>=span.x and t<span.y: return 1.0
	return 0.0

func _radio_at(place: Vector3, channel: int, strength: float) -> void:
	_carrier.position=place
	_static.position=place
	if _audio_channel != channel:
		_audio_channel=channel
		_carrier.stream=_cycle(VOICES[channel])
		_carrier.play(fmod(_radio_clock,PULSE_PERIOD))
	if not _static.playing: _static.play()
	_carrier.volume_db=linear_to_db(maxf(0.001,strength*0.54))
	_static.volume_db=linear_to_db(0.06+(1.0-strength)*0.43)

func _process(_delta: float) -> void:
	var suspend := not is_visible_in_tree()
	if suspend != _audio_paused:
		_audio_paused=suspend
		_carrier.stream_paused=suspend
		_static.stream_paused=suspend

func advance(delta: float, player: Node3D) -> void:
	if not _active: return
	_position=player.global_position
	_radio_clock+=delta
	_settle+=delta
	_props.advance(delta,_alignment(_position))
	if stage in ["meet","talk"]:
		_radio_at(_mara.position+Vector3.UP*1.31,1,0.92)
	elif stage in ["receiver","tune","decide"]:
		var channel := _station()
		_radio_at(WIRELESS+Vector3(0.55,1.35,0),channel,_strength())
		_props.signal_level(mark,_strength(),_pulse(channel,_radio_clock))
	elif _carrier.playing:
		_carrier.stop()
		_static.stop()
		_audio_channel=-1
	if not _pending.is_empty():
		_pending_time-=delta
		if _pending_time<=0:
			var words := _pending.split("|",true,1)
			_pending=""
			transmission.emit(words[0],words[1])
	_walk_mara(delta)
	if stage=="sent":
		_ending-=delta
		if _ending<=0:
			_active=false
			completed.emit({"disclosure":disclosure,"keeper":"Runa","evidence":"carbon_copy"})

func _walk_mara(delta: float) -> void:
	var current := Vector2(_mara.position.x,_mara.position.z)
	var goal := Vector2(_mara_target.x,_mara_target.z)
	var gap := current.distance_to(goal)
	if gap>0.11:
		_route.advance(delta,get_world_3d().direct_space_state,_mara.position,_mara_target)
		var to := _route.next_point-current
		if to.length_squared()<0.0004: return
		var step := minf(delta*2.00,to.length())
		_mara.position+=Vector3(to.x,0,to.y).normalized()*step
		_mara.rotation.y=lerp_angle(_mara.rotation.y,atan2(-to.x,-to.y),1-exp(-7*delta))
		_mara.set_motion(step/maxf(0.001,delta))
		_mara.set_pose("walk")
	else:
		var watch := _position-_mara.position
		_mara.rotation.y=lerp_angle(_mara.rotation.y,atan2(-watch.x,-watch.z),1-exp(-4*delta))
		_mara.set_motion(0)
		_mara.set_pose("work" if stage in ["talk","rake","decide","sent"] else "idle",0.64)
