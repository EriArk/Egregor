shader_type spatial;
render_mode unshaded;
uniform float phase = 0.0;
uniform vec4 shallows : source_color = vec4(0.22, 0.75, 0.74, 1.0);
uniform vec4 depths : source_color = vec4(0.02, 0.14, 0.23, 1.0);

void fragment() {
    float depth = 1.0 - UV.y;
    float x = UV.x * 25.0 + UV.y * 3.2 + 0.4 * sin(11.0 * UV.x + phase);
    float rays = pow(0.5 + 0.5 * sin(x), 4.0) * (0.8 + 0.2 * sin(3.0 * x + phase));
    float light = 0.035 + depth * depth * (0.79 + 0.28 * rays);
    vec3 water = mix(depths.rgb, shallows.rgb, light);
    // Air from two diffusers, with a glint at the top left of each bubble.
    float pipe = abs(UV.x - 0.5);
    if (pipe > 0.236 && pipe < 0.38) {
        vec2 q = vec2((pipe - 0.308) * 2.56, UV.y);
        for (int i = 0; i < 2; i++) {
            float h = float(i);
            float y = q.y * 6.0 + phase * (2.0 + h) / 6.2831853 + step(0.5, UV.x) * 0.5;
            float r = 0.92 - 0.24 * h;
            vec2 p = vec2((q.x + h * 0.052 + 0.024 * sin(16.0 * q.y + phase + h)) * 6.0, fract(y)-0.5);
            p /= 0.066 * r;
            float d = length(p);
            water += vec3(0.55,0.93,1.0) * (0.20 * (1.0 - smoothstep(0.05,0.24,abs(d-0.87)))
                   + 0.53 * (1.0 - smoothstep(0.14,0.41,length(p+vec2(0.38,0.43)))));
        }
    }
    ALBEDO = water;
}
