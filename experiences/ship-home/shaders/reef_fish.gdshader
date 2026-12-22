shader_type spatial;
render_mode unshaded, cull_disabled;

// UV.x bends the tail, UV.y weights the wing tips. Keep the face rigid.
void vertex() {
    float t = TIME * 4.6 + MODEL_MATRIX[3].y * 2.2;
    VERTEX.z += 0.042 * UV.x * sin(t + 22.0 * VERTEX.x);
    VERTEX.y += UV.y * (0.055 * sin(0.77 * t + VERTEX.x * 15.0));
}
void fragment() {
    ALBEDO = COLOR.rgb;
}
