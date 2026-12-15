shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.10, 0.14, 0.075, 1.0);
uniform vec4 patch_color : source_color = vec4(0.20, 0.18, 0.105, 1.0);
uniform float macro_scale = 3.2;
uniform float detail_scale = 78.0;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 19.19);
    return fract(p.x * p.y);
}

float noise21(vec2 p) {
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
    vec2 world_uv = UV * 120.0;
    float broad = noise21(world_uv * macro_scale * 0.035);
    float medium = noise21(world_uv * 0.72);
    float fine = noise21(world_uv * detail_scale * 0.16);
    float patches = smoothstep(0.20, 0.82, broad);
    vec3 ground = mix(base_color.rgb, patch_color.rgb, patches * 0.42);
    ground *= 0.82 + medium * 0.22 + fine * 0.08;
    float grain = hash21(floor(world_uv * 11.0));
    ground *= 0.97 + grain * 0.06;
    ALBEDO = ground;
    ROUGHNESS = 0.96;
    METALLIC = 0.0;
}
