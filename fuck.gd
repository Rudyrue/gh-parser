class_name Fuck;

class Chart:
	var difficulty:String = ''
	var notes:Array[NoteData] = []
	var star_power:Array[NoteData] = []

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
var difficulty_list:PackedStringArray = ['EasySingle', 'MediumSingle', 'HardSingle', 'ExpertSingle']
var difficulties:Dictionary = Dictionary()

func load(path:String):
	var file = FileAccess.open("res://" + path, FileAccess.READ)
	var content = file.get_as_text().replace('\r', '').replace('\n', '').replace('\t', '  ').replace('}', '')

	for tab in content.split('[', false):
		var name = tab.left(tab.find(']{'))
		
		var section = tab.split(']{', false)
		if section.size() == 1:
			continue
				
		var members = section[1].split('  ', false)
		if difficulty_list.has(name):
			parseDifficulty(name, members)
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
		#print(point.type + ' ' + String.num(time, 3) + ' seconds')
		
		last_position = point.position
		if point.type == 'B':
			crotchet = 60 / point.value

# stealing this from my simfile parser
# since these 2 formats are so similiar
func position_to_time(position:float, relative_to_point:bool = true) -> float:
	var point = sync_track[0]
	var crotchet:float = 0.0
	
	# don't have to worry about stops here
	for next_point in sync_track:
		if next_point.position > position: break
		
		point = next_point
		if next_point.type == 'B': crotchet = 60 / next_point.value
	
	var tick_distance:float = position
	if relative_to_point: tick_distance = position - point.position
	
	var beat_distance:float = tick_distance / resolution
	var distance:float = (beat_distance * crotchet)

	if relative_to_point:
		return point.time + distance
		
	return distance

# fuck me bro
func parseDifficulty(name:String, notes:PackedStringArray):
	var chart:Chart = Chart.new()
	chart.difficulty = name

	for note in notes:
		note = note.replace(' =', '').strip_edges()
		var data = note.split(' ')
		
		var type:String = data[1]
		
		# apparently certain events can be in the difficulty tabs ????
		# okay bro
		if type == 'E': continue
		
		var position:float = float(data[0])
		var length:float = position_to_time(float(data[3]), false)
		
		# we parse star power differently than events/normal notes
		# also don't need to account for lanes since their lane is
		# automatically 7 for some reason
		if type == 'S': 
			chart.star_power.push_back(NoteData.new(type, position, 7, length))
			continue
		
		# lane == 6 means this row is a tap row
		# so make every other note on this same row tap notes
		# (somehow)
		#
		# lane == 5 means this row is a "forced" row
		# so make every other note on this same row "forced"
		#
		# (whatever that means
		var lane:int = int(data[2])
		if lane == 5: continue
		if lane == 6: continue
		
		var note_data = NoteData.new(type, position, lane, length)
		note_data.time = position_to_time(position)

		print(type + ' ' + String.num(note_data.time, 3) + ' seconds')

		chart.notes.push_back(note_data)
	
	difficulties.set(name, chart)
