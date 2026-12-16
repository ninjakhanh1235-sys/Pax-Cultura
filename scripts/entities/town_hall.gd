class_name TownHall
extends Node2D

## 32x32 (2x2 tile) Settlement Hall serving as the civilization's drop-off anchor.

const TEAM_SHADER: Shader = preload("res://assets/shaders/team_tint.gdshader")

var civ: Civilization
var sprite: Sprite2D


func setup(p_civ: Civilization, textures: Dictionary) -> void:
	civ = p_civ
	global_position = civ.get_drop_off_world_pos()

	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite"
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)

	var base_tex: Texture2D = textures["base"]
	var mask_tex: Texture2D = textures["mask"]
	sprite.texture = base_tex
	sprite.position = Vector2(0, -4)

	var mat := ShaderMaterial.new()
	mat.shader = TEAM_SHADER
	mat.set_shader_parameter("mask_tex", mask_tex)
	mat.set_shader_parameter("has_mask", mask_tex != null)
	mat.set_shader_parameter("team_color", civ.banner_color)
	sprite.material = mat
	queue_redraw()


func _draw() -> void:
	# Subtle pixel drop shadow under foundation
	draw_rect(Rect2(-13, 8, 26, 5), Color(0.08, 0.06, 0.08, 0.35), true)
