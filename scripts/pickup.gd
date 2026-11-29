class_name Pickup
extends Area2D

## Unified collectible pickup: "xp", "gold", "food", "magnet".

@export_enum("xp", "gold", "food", "magnet") var kind: String = "xp"
@export var value: float = 10.0

var target_player: Node2D = null
var pull_speed: float = 140.0
var _bob: float = 0.0

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("pickups")
	if kind == "xp" or kind == "gold":
		add_to_group("magnetizable")
	body_entered.connect(_on_body_entered)
	_apply_visual()
	_bob = randf() * TAU

func setup(p_kind: String, p_val: float) -> void:
	kind = p_kind
	value = p_val
	_apply_visual()

func _apply_visual() -> void:
	if not sprite:
		return
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	match kind:
		"xp":
			sprite.texture = load("res://assets/textures/bio_vial.png")
			sprite.scale = Vector2(1.2, 1.2)
		"gold":
			sprite.texture = load("res://assets/textures/coin.png")
			sprite.scale = Vector2(1.1, 1.1)
		"food":
			var path := "res://assets/textures/food_burger.png" if randf() < 0.6 else "res://assets/textures/medkit_food.png"
			sprite.texture = load(path)
			sprite.scale = Vector2(1.35, 1.35)
		"magnet":
			sprite.texture = load("res://assets/textures/super_magnet.png")
			sprite.scale = Vector2(1.3, 1.3)

func start_pull(p: Node2D) -> void:
	target_player = p

func _process(delta: float) -> void:
	_bob += delta * 5.0
	if is_instance_valid(target_player):
		pull_speed += 1100.0 * delta
		global_position = global_position.move_toward(target_player.global_position, pull_speed * delta)
		if global_position.distance_to(target_player.global_position) < 20.0:
			_collect(target_player)
	elif sprite:
		sprite.position.y = sin(_bob) * 3.0

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_collect(body)

func _collect(player: Node2D) -> void:
	match kind:
		"xp":
			SoundFX.play("gem", 0.12, -8.0)
			if player.has_method("gain_xp"):
				player.gain_xp(value)
		"gold":
			SoundFX.play("coin", 0.10, -6.0)
			GameData.add_gold(int(value))
			FloatingText.spawn(global_position, "+%dG" % int(value), UITheme.AMBER, 13)
		"food":
			SoundFX.play("powerup", 0.05, -2.0)
			var heal_val := value + (10.0 if GameData.quest_claimed.get("maya", false) else 0.0)
			if player.has_method("heal"):
				player.heal(heal_val)
			FloatingText.spawn(global_position, "+%d HP" % int(heal_val), UITheme.GREEN, 16)
		"magnet":
			SoundFX.play("powerup", 0.05, -2.0)
			FloatingText.spawn(global_position, GameData.t("MAGNET!", "NAM CHÂM!"), UITheme.CYAN, 17)
			for item in get_tree().get_nodes_in_group("magnetizable"):
				if is_instance_valid(item) and item.has_method("start_pull"):
					item.start_pull(player)
	queue_free()
