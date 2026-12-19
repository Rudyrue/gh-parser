class_name Fuck;

class SyncPoint:
	var type:String = ''
	var position:float = 0.0
	var time:float = 0.0
	var value:float = 0.0
	
	@warning_ignore("shadowed_variable")
	func _init(type:String, position:float, value:float):
		self.type = type
		self.position = position
		self.value = value
		
class NoteData:
	var type:String = ''
	var position:float = 0.0
	var time:float = 0.0
	var lane:float = 0.0
	var length:float = 0.0
	
	@warning_ignore("shadowed_variable")
	func _init(type:String, position:float, lane:float, length:float):
		self.type = type
		self.position = position
		self.lane = lane
		self.length = length

var title:String = 'unknown'
var offset:float = 0.0
var resolution:float = 0.0 # VERY IMPORTANT
var sync_track:Array[SyncPoint] = []
var difficulties:PackedStringArray = ['EasySingle', 'MediumSingle', 'HardSingle', 'ExpertSingle']

func load(path:String):
	var file = FileAccess.open("res://" + path, FileAccess.READ)
	var content = file.get_as_text().replace('\r', '').replace('\n', '').replace('\t', '  ').replace('}', '')

	for tab in content.split('[', false):
		var name = tab.left(tab.find(']{'))
		
		var section = tab.split(']{', false)
		if section.size() == 1:
			continue
				
		var members = section[1].split('  ', false)
		if difficulties.has(name):
			parseDifficulty(members)
			continue
		
		match name:
			'SyncTrack':
				parseSync(members)
				
			'Events':
				pass
			
			'Song':
				parseMeta(members)
				print('title: ' + title)
				print('offset: ' + String.num(offset) + ' seconds')
				print('resolution: ' + String.num(resolution) + ' ticks')

func parseMeta(elements:PackedStringArray):
	for element in elements:
		var split = element.split(' = ')
		var key = split.get(0)
		var value = split.get(1)
		match key:
			'Offset':
				offset = float(value)
							
			'Resolution':
				resolution = float(value)
				
			'Name':
				title = value

func parseSync(elements:PackedStringArray):
	for element in elements:
		element = element.replace(' =', '')
		var split:PackedStringArray = element.split(' ')
		var position:int = int(split[0])
		var type:String = split[1]
		var value:float = float(split[2])
		
		# B == tempo change
		# TS == time signature change
		if type == 'B': value = value / 1000
		
		sync_track.push_back(SyncPoint.new(type, position, value))
	
	# go through the list again to convert positions to time
	var last_position:float = 0.0
	var time:float = 0.0
	var crotchet:float = 0.0
	for point in sync_track:
		if not point.type == 'B': continue
		crotchet = 60 / point.value
		break
		
	for point in sync_track:
		var tick_distance:float = point.position - last_position
		var beat_distance:float = tick_distance / resolution
		
		time += beat_distance * crotchet
		point.time = time
		print(point.type + ' ' + String.num(time, 3) + ' seconds')
		
		last_position = point.position
		if point.type == 'B':
			crotchet = 60 / point.value

func getTempoChange(position:int) -> SyncPoint:
	var last:SyncPoint = sync_track[0]
	for point in sync_track:
		if position < point.position: break
		if not point.type == 'B': continue
		
		last = point
	
	return last

# fuck me bro
func parseDifficulty(notes:PackedStringArray):
	var list:Array[NoteData] = []
	
	var last_position:int = 0.0
	var time:float = 0.0
	var tempo:float = getTempoChange(0).value
	var crotchet:float = 60 / tempo
		
	for note in notes:
		note = note.replace(' =', '')
		var data = note.split(' ')
		
		var position:int = int(data[0])
		var tick_distance:float = position - last_position
		var beat_distance:float = tick_distance / resolution
		var distance:float = beat_distance * crotchet
		
		# S == star power
		# N == note/sustains
		var type:String = data[1]
	
		# 7 == open/kick
		# 2 == star power (???)
		# 6 == tap row
		#
		# ok so
		# specifically with lane 6/taps
		# if you have a row of notes
		# and *one* of those notes is a tap
		# every one of those notes on that same row
		# automatically turn into a tap note
		# you either have no taps or the entire row is taps
		# no in-between
		# i mean i guess it kinda makes sense but god fucking damn it
		# also this means any notes with lane 6 on it automatically don't count as notes
		# so we can "skip" them
		var lane:int = int(data[2])
		var length:int = int(data[3])
		
		# ignore star power when parsing actual notes
		if type == 'S': continue
		
		list.push_back(NoteData.new(type, position, lane, length))
		
		time += distance
		#print('this better be right ' + String.num(time))
		
		tempo = getTempoChange(position).value
		crotchet = 60 / tempo
		last_position = position
