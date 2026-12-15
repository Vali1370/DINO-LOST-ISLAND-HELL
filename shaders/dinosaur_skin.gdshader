shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.105, 0.16, 0.105, 1.0);
uniform vec4 scale_color : source_color = vec4(0.035, 0.075, 0.045, 1.0);
uniform float scale_frequency = 34.0;
uniform float scale_strength = 0.28;
uniform float roughness_value = 0.86;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
    vec2 uv = UV * vec2(scale_frequency, scale_frequency * 0.58);
    float broad = value_noise(uv * 0.12);
    float fine = value_noise(uv * 1.8);
    vec2 cell = fract(uv) - 0.5;
    float radius = length(cell + (vec2(hash21(floor(uv)), hash21(floor(uv) + vec2(7.0))) - 0.5) * 0.22);
    float scale_pattern = 1.0 - smoothstep(0.22, 0.48, radius);
    float mottling = (broad - 0.5) * 0.25 + (fine - 0.5) * 0.12;
    vec3 skin = base_color.rgb * (0.82 + broad * 0.30 + mottling);
    skin = mix(skin, scale_color.rgb * (0.82 + fine * 0.28), scale_pattern * scale_strength);
    ALBEDO = max(skin, vec3(0.0));
    ROUGHNESS = roughness_value;
    METALLIC = 0.0;
    SPECULAR = 0.24;
}
