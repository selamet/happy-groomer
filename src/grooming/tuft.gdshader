shader_type spatial;
render_mode cull_disabled, specular_disabled;

// One lock of fur. UV.y runs from the root (0) to the tip (1); the instance colour is the
// coat colour where the lock is planted.

void fragment() {
	// Roots sit in each other's shadow; tips catch the light.
	float shade = mix(0.5, 1.15, pow(UV.y, 0.7));
	// Instance colours arrive in sRGB; lighting works in linear space.
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * shade;
	ROUGHNESS = 0.9;
}
