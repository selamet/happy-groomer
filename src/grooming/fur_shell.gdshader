shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Shell-textured fur. The mesh is drawn once per shell; each shell is pushed out along
// the normal and keeps only the fragments where a strand is tall enough to reach it.

uniform sampler2D mask_tex : filter_linear, repeat_disable, hint_default_white;
uniform float fur_length = 0.12;
// Length of the coat left after shaving, as a fraction of the full coat.
uniform float short_ratio = 0.14;
// The animal's own coat texture: what the trimmed coat looks like, and the fur's colour.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 fur_color : source_color = vec3(1.0);
uniform vec3 tip_color : source_color = vec3(1.0);
// Strand cells across the texture.
uniform float density = 300.0;
// How strongly strands spiral on their way up: 0 = straight coat, 1 = tight curls.
uniform float curl = 0.0;
// Shell height from 0 (skin) to 1 (tips). Set per shell instance.
instance uniform float shell_t = 0.0;

varying float fur_factor;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	fur_factor = COLOR.r;
	VERTEX += NORMAL * fur_length * fur_factor * shell_t;
}

void fragment() {
	float remaining = mix(short_ratio, 1.0, texture(mask_tex, UV).r);
	if (shell_t > 0.0) {
		// Curly coats: each clump of strands drifts in a spiral as it rises.
		vec2 clump = floor(UV * density * 0.25);
		float turn = hash(clump) * 6.2832 + shell_t * 7.0;
		vec2 strand_uv = UV * density + vec2(cos(turn), sin(turn)) * curl * 2.2 * shell_t;
		vec2 cell = floor(strand_uv);
		vec2 local = fract(strand_uv) - 0.5;
		// Every strand has its own height, so the coat looks uneven instead of terraced.
		float strand_height = mix(0.55, 1.0, hash(cell)) * remaining;
		if (shell_t > strand_height) {
			discard;
		}
		// Strands taper toward their tip.
		float thickness = 0.5 * (1.0 - shell_t / strand_height * 0.75);
		vec2 jitter = (vec2(hash(cell + 7.1), hash(cell + 3.7)) - 0.5) * 0.4;
		if (length(local - jitter) > thickness) {
			discard;
		}
	}
	vec3 coat = texture(albedo_tex, UV).rgb;
	// Darker at the roots, lighter at the tips: cheap self-shadowing.
	float shade = mix(0.55, 1.04, pow(shell_t, 0.6));
	vec3 long_coat = coat * mix(fur_color, tip_color, shell_t * shell_t) * shade;
	// Where the coat is cut, the animal's own trimmed-coat texture shows.
	ALBEDO = mix(coat, long_coat, smoothstep(0.0, 0.6, remaining));
	ROUGHNESS = 1.0;
}
