shader_type canvas_item;
render_mode unshaded;
// HUD text that fades at the edge of the head-up glass. The dark outline gets stronger over a bright picture.
#include "res://ui/hud/behind.gdshaderinc"
uniform vec4 clip = vec4(0.0);
varying vec2 v_c;
void vertex() { v_c = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	if (COLOR.g < 0.1 && COLOR.a > 0.0) COLOR.a *= mix(0.40, 0.62, behind(SCREEN_UV, SCREEN_PIXEL_SIZE));
	if (clip.z > 0.0) COLOR.a *= 1.0 - smoothstep(clip.z - clip.w, clip.z, distance(v_c, clip.xy));
}
