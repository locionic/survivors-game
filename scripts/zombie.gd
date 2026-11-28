class_name Zombie
extends CharacterBody2D

## Zombie enemy with 5 archetypes: walker, runner, bloater, spitter, boss.

@export var kind: String = "walker"
var max_hp: float = 32.0
var hp: float = 32.0
var speed: float = 78.0
var contact_dmg: float = 10.0
var xp_drop: float = 10.0
var gold_drop: int = 3
var is_boss: bool = false
var is_dead: bool = false

var knockback: Vector2 = Vector2.ZERO
var _dmg_cd: float = 0.0
var _spit_cd: float = 2.5
var _anim_t: float = randf() * TAU

const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("zombies")
	_configure_kind()

func setup(z_kind: String, wave_num: int, danger: int) -> void:
	kind = z_kind
	_configure_kind()
	var wave_mult := 1.0 + float(wave_num - 1) * 0.22
	var danger_mult := 1.0 + float(danger) * 0.35
	max_hp *= wave_mult * danger_mult
	hp = max_hp
	speed *= 1.0 + float(danger) * 0.12

func _configure_kind() -> void:
	var tex_path := "res://assets/textures/zombie_walker.png"
	match kind:
		"walker":
			max_hp = 30.0; speed = 78.0; contact_dmg = 10.0; xp_drop = 10.0; gold_drop = 3
			tex_path = "res://assets/textures/zombie_walker.png"
		"runner":
			max_hp = 18.0; speed = 148.0; contact_dmg = 8.0; xp_drop = 12.0; gold_drop = 4
			tex_path = "res://assets/textures/zombie_runner.png"
		"bloater":
			max_hp = 68.0; speed = 58.0; contact_dmg = 16.0; xp_drop = 22.0; gold_drop = 7
			tex_path = "res://assets/textures/zombie_bloater.png"
			scale = Vector2(1.25, 1.25)
		"spitter":
			max_hp = 42.0; speed = 68.0; contact_dmg = 12.0; xp_drop = 18.0; gold_drop = 6
			tex_path = "res://assets/textures/zombie_spitter.png"
		"boss":
			is_boss = true
			max_hp = 950.0; speed = 92.0; contact_dmg = 24.0; xp_drop = 120.0; gold_drop = 45
			tex_path = "res://assets/textures/bio_titan.png"
			scale = Vector2(1.8, 1.8)
	hp = max_hp
	if sprite and ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_dmg_cd = maxf(0.0, _dmg_cd - delta)
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	var dir: Vector2 = to_p.normalized() if dist > 1.0 else Vector2.ZERO

	if kind == "spitter" and dist < 240.0:
		velocity = knockback
	else:
		velocity = dir * speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 600.0 * delta)
	move_and_slide()

	if sprite and absf(dir.x) > 0.05:
		sprite.flip_h = dir.x < 0.0
	if sprite:
		_anim_t += delta
		var freq := 13.0 if kind == "runner" else (5.5 if is_boss else 8.5)
		var s := sin(_anim_t * freq)
		var base := 0.72 if (sprite.texture and sprite.texture.get_width() >= 60 and not is_boss) else 1.0
		sprite.position.y = -absf(s) * (4.0 if kind == "runner" else 2.5)
		sprite.rotation = s * 0.09
		sprite.scale = Vector2(base * (1.0 + absf(s) * 0.08), base * (1.0 - absf(s) * 0.08))

	if dist < (38.0 if is_boss else 24.0) and _dmg_cd <= 0.0:
		_dmg_cd = 0.5
		if player.has_method("take_damage"):
			player.take_damage(contact_dmg)

func take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO, is_crit: bool = false) -> void:
	if is_dead:
		return
	hp -= amount
	if from_pos != Vector2.ZERO:
		var push := (global_position - from_pos).normalized() * (35.0 if is_boss else 140.0)
		knockback += push
	if sprite:
		if not (sprite.material is ShaderMaterial):
			var sh := Shader.new()
			sh.code = "shader_type canvas_item;\nuniform float flash : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a); }"
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sprite.material = sm
		(sprite.material as ShaderMaterial).set_shader_parameter("flash", 1.0)
		var tw := create_tween()
		tw.tween_method(func(v: float): if is_instance_valid(sprite): (sprite.material as ShaderMaterial).set_shader_parameter("flash", v), 1.0, 0.0, 0.10)
	FloatingText.spawn(global_position + Vector2(0, -14), str(int(round(amount))) + ("!" if is_crit else ""), UITheme.AMBER if is_crit else Color.WHITE, 16 if is_crit else 13)
	_spawn_hit_sparks(from_pos, is_crit)
	if hp <= 0.0:
		_die()

func _spawn_hit_sparks(from_pos: Vector2, is_crit: bool) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var away := (global_position - from_pos).normalized() if from_pos != Vector2.ZERO else Vector2.UP
	var count := 5 if is_crit else 3
	for _i in range(count):
		var p := ColorRect.new()
		p.size = Vector2(4, 4) if is_crit else Vector2(3, 3)
		p.color = Color("#EF4444") if randf() < 0.7 else Color("#84CC16")
		p.global_position = global_position
		p.z_index = 4
		scene.add_child(p)
		var vel := away.rotated(randf_range(-0.7, 0.7)) * randf_range(24.0, 62.0)
		var tw := p.create_tween()
		tw.tween_property(p, "global_position", global_position + vel, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "modulate:a", 0.0, 0.22)
		tw.tween_callback(p.queue_free)

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	GameData.run_kills += 1
	GameData.total_kills += 1
	if randf() < 0.35:
		SoundFX.play("hit", 0.15, -7.0)

	var scene := get_tree().current_scene
	if scene:
		# Persistent fading blood splat on asphalt
		var splat := Polygon2D.new()
		splat.polygon = PackedVector2Array([
			Vector2(-10, -4), Vector2(-3, -11), Vector2(8, -7),
			Vector2(12, 3), Vector2(3, 10), Vector2(-9, 7)
		])
		splat.color = Color(0.28, 0.55, 0.18, 0.55) if kind == "bloater" else Color(0.55, 0.07, 0.09, 0.52)
		splat.global_position = global_position
		splat.rotation = randf() * TAU
		splat.scale = Vector2(1.8, 1.8) if is_boss else Vector2(randf_range(0.75, 1.25), randf_range(0.75, 1.25))
		splat.z_index = -3
		scene.add_child(splat)
		var stw := splat.create_tween()
		stw.tween_interval(4.5)
		stw.tween_property(splat, "modulate:a", 0.0, 1.5)
		stw.tween_callback(splat.queue_free)

		# Always drop XP Bio-Vial
		var xp := PICKUP_SCENE.instantiate()
		xp.setup("xp", xp_drop)
		xp.global_position = global_position
		scene.call_deferred("add_child", xp)

		# Gold drop
		if is_boss or randf() < 0.65:
			var g := PICKUP_SCENE.instantiate()
			g.setup("gold", float(gold_drop))
			g.global_position = global_position + Vector2(10, 6)
			scene.call_deferred("add_child", g)

		# Food / Medkit drop! (8% normal, 100% boss)
		if is_boss or randf() < 0.08:
			var f := PICKUP_SCENE.instantiate()
			f.setup("food", 30.0)
			f.global_position = global_position + Vector2(-10, -6)
			scene.call_deferred("add_child", f)

	if kind == "bloater" or is_boss:
		SoundFX.play("explosion", 0.1, -3.0)
		var arena := get_tree().current_scene
		if arena and arena.has_method("add_screen_shake"):
			arena.add_screen_shake(12.0 if is_boss else 5.0)

	queue_free()
