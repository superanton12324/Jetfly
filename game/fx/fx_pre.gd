extends CompositorEffect
## Runs just before the transparent pass, on behalf of fx_post.gd.
var post: RefCounted

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	needs_motion_vectors = true

func _render_callback(_type: int, data: RenderData) -> void:
	if post: post.before_water(data)
