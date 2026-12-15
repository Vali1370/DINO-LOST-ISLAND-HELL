shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.24;
uniform float grain_strength : hint_range(0.0, 0.08) = 0.018;
uniform vec3 color_grade : source_color = vec3(0.93, 1.0, 0.88);

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
    vec2 uv = SCREEN_UV;
    vec3 color = texture(screen_texture, uv).rgb;
    color *= color_grade;
    color = (color - vec3(0.5)) * 1.075 + vec3(0.5);
    float vignette = 1.0 - smoothstep(0.20, 0.88, length((uv - vec2(0.5)) * vec2(1.0, 0.88)));
    color *= mix(1.0 - vignette_strength, 1.0, vignette);
    float grain = hash12(floor(uv * vec2(1280.0, 720.0)) + vec2(TIME * 37.0)) - 0.5;
    color += grain * grain_strength;
    COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
