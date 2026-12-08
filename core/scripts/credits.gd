extends Control

signal opened
signal credits_closed

@export var credits_font: FontFile

@onready var version_label: Label = $CreditsPanel/VersionLabel
@onready var grid: GridContainer = $CreditsScroll/CreditsGrid

const TRACKS := [
	["Ominous Tension", "Liecio"],
	["Ruined Factory", "Retro-BGM-Chan"],
	["Serious Mood", "Retro-BGM-Chan"],
	["Cinematic Drums March of Titans", "BryanSantosBreton"],
	["Happy Action Drums", "IndiaHappy"],
	["Modern Trailer Full Version", "LiteSaturation"],
	["Heavy Metal Music", "331music"],
	["Echoes of Lumen Video Games", "echoes_of_lumen"],
	["Metal Cinematic Trailer", "ikoliks"],
	["A Little Chilled", "nojisuma"],
	["Factory at Night", "Retro-BGM-Chan"],
	["Static Drone Ambient", "Liecio"],
	["Cinematic Abstract Electronic Organism 4", "pietiX"],
	["Cinematic Abstract Electronic Organism 7", "pietiX"],
	["Cinematic Electronic Flesh and Iron 2", "pietiX"],
	["Cinematic Image Movie Africa Asia 2", "pietiX"],
	["Monastic Folk Drone 1", "pietiX"],
	["Monastic Folk Drone 2", "pietiX"],
	["Halloween Atmosphere Music 1", "pietiX"],
	["Halloween Atmosphere Music 2", "pietiX"],
	["Art Pop New 5", "pietiX"],
	["Art Pop New SSSS", "pietiX"],
	["Cinematic Abstract Electronic Organism 5", "pietiX"],
	["Video Game Pixel Chiptune Music", "alex-morgan"],
	["Retro Arcade Game Music", "ARPMedia"],
	["Level Up Sound", "DRAGON-STUDIO"],
	["Game Over Transition FX", "kontraa"],
	["Bass Instrumental Crime Scene", "pietiX"],
	["Cinematic Awards Fanfare 8", "pietiX"],
	["Jwick Mode 2", "pietiX"],
	["Problem", "Retro-BGM-Chan"],
	["Stuck Gear Roaring", "Liecio"],
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_refresh_texts()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_texts()

func _refresh_texts() -> void:
	_update_version_label()
	_build_music_table()

func _update_version_label() -> void:
	if not is_instance_valid(version_label):
		return

	var version_name: String = str(GameManager.current_version_name)
	var template: String = tr("VERSION")

	if "%s" in template:
		version_label.text = template % version_name
	else:
		version_label.text = "%s %s" % [template, version_name]

	if credits_font != null:
		version_label.add_theme_font_override("font", credits_font)

func toggle_shop() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	show()
	get_tree().paused = true
	opened.emit()

# Apenas fecha. Quem devolve o jogador ao Menu é o MenuButton (ou o Menu).
func close() -> void:
	hide()
	get_tree().paused = false
	credits_closed.emit()

func _build_music_table() -> void:
	for child in grid.get_children():
		child.queue_free()

	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)

	var cell_index := 0

	grid.add_child(_create_cell(tr("BGM_TRACK"), true, cell_index))
	cell_index += 1
	grid.add_child(_create_cell(tr("ARTIST"), true, cell_index))
	cell_index += 1

	for item in TRACKS:
		grid.add_child(_create_cell(item[0], false, cell_index))
		cell_index += 1
		grid.add_child(_create_cell("%s — Pixabay" % item[1], false, cell_index))
		cell_index += 1

func _create_cell(text: String, is_header: bool, cell_index: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 26 if is_header else 22)

	# Coluna da esquerda (índice par) alinhada à direita; coluna da direita à esquerda
	if cell_index % 2 == 0:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	if credits_font != null:
		label.add_theme_font_override("font", credits_font)

	return label
