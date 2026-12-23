shader_type spatial;
// The teleport diamond: flat glowing facets, lighter toward its tips and edges.
render_mode unshaded, cull_back;
varying float climb;

void vertex() { climb = VERTEX.y; }

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float key = 0.5 + 0.5 * dot(facet, normalize(vec3(-0.45, 0.65, 0.6)));
	float edge = pow(1.0 - abs(facet.z), 2.0);
	vec3 color = mix(vec3(0.035, 0.36, 0.95), vec3(0.22, 0.95, 1.30), smoothstep(0.30, 0.95, key));
	color += vec3(0.35, 0.55, 0.60) * (edge * 0.5 + smoothstep(0.35, 1.0, abs(climb)) * 0.55);
	ALBEDO = color * (1.0 + 0.10 * sin(TIME * 1.6));
}
