extends Node2D

var particles: CPUParticles2D
var start_color: Color = Color.WHITE

func _ready():
	particles = CPUParticles2D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.lifetime = 0.5
	particles.amount = 16
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(16, 8)
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.gravity = Vector2(0, 400)
	particles.initial_velocity_min = 50.0
	particles.initial_velocity_max = 150.0
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 6.0
	particles.color = start_color
	
	add_child(particles)
	
	# Start emitting on the next frame to ensure setup is complete
	call_deferred("_start_emitting")
	
func _start_emitting():
	particles.emitting = true
	
func _process(_delta):
	if particles and not particles.emitting and particles.is_inside_tree():
		queue_free()
