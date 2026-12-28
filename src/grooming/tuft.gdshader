shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;

// One lock of fur. UV.y runs from the root (0) to the tip (1); the instance colour is the
// coat colour where the lock is planted. Locks bend toward their tips: they lag behind
// the body's turning, drift in a light breeze and lean away from the clipper.

// Springy angular velocity of the body (see FurSway) and the point it turns around.
uniform vec3 sway_velocity = vec3(0.0);
uniform vec3 sway_center = vec3(0.0);
uniform float sway_amount = 0.02;
uniform float wind_amount = 0.0035;
// Where the clipper touches, in world space; radius 0 = nowhere.
uniform vec3 press_point = vec3(0.0);
uniform float press_radius = 0.0;

void vertex() {
	float height = UV.y;
	float bend = height * height;
	VERTEX -= cross(sway_velocity, VERTEX - sway_center) * sway_amount * bend;
	vec3 breeze = vec3(
		sin(TIME * 1.7 + VERTEX.x * 9.0 + VERTEX.y * 5.0),
		sin(TIME * 2.3 + VERTEX.z * 7.0) * 0.4,
		cos(TIME * 1.3 + VERTEX.z * 8.0 + VERTEX.x * 3.0));
	VERTEX += breeze * wind_amount * bend;
	vec3 away = VERTEX - press_point;
	float press = 1.0 - clamp(length(away) / max(press_radius, 0.0001), 0.0, 1.0);
	VERTEX += normalize(away + vec3(0.0001)) * press * press * 0.04 * height;
}

void fragment() {
	// Roots sit in each other's shadow; tips catch the light.
	float shade = mix(0.45, 1.15, pow(UV.y, 0.7));
	// Instance colours arrive in sRGB; lighting works in linear space.
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * shade;
	ROUGHNESS = 0.9;
}
