shader_type canvas_item;
// Writes TIME into one pixel, so that traffic.gd can set its clock: 24 bits over 4096 s.
void fragment() {
	float t = mod(TIME, 4096.0) * 16.0;      // 65536 = full turn
	float a = floor(t / 256.0), b = floor(t - a * 256.0), c = floor(fract(t) * 256.0);
	COLOR = vec4(vec3(a, b, c) / 255.0, 1.0);
}
