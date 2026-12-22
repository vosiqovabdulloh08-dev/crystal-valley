shader_type sky;
// Небо с облаками: тот же приём, что в «Острове Моне», но закатные цвета.
uniform vec3 top : source_color = vec3(0.20, 0.33, 0.66);
uniform vec3 horizon : source_color = vec3(1.0, 0.74, 0.52);
uniform vec3 cloud : source_color = vec3(1.0, 0.86, 0.76);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y);
}
void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 c = mix(horizon, top, pow(up, 0.5));
	vec2 p = EYEDIR.xz / (up + 0.22) * 1.5 + TIME * 0.008;
	float n = noise(p) * 0.55 + noise(p * 2.3) * 0.3 + noise(p * 5.0) * 0.15;
	c = mix(c, cloud, smoothstep(0.52, 0.62, n) * smoothstep(0.02, 0.18, up) * 0.85);
	if (LIGHT0_ENABLED) c += LIGHT0_COLOR * (smoothstep(0.9990, 0.9996, dot(EYEDIR, LIGHT0_DIRECTION)) * 2.0 + pow(max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0), 60.0) * 0.25);
	COLOR = c;
}
