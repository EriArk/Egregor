shader_type spatial;
render_mode unshaded, cull_disabled;

void vertex() {
    float wave = sin(TIME * 1.3 + VERTEX.y * 3.7 + VERTEX.x * 4.4);
    VERTEX.x += UV.x * wave * 0.052;
}
void fragment() {
    ALBEDO = COLOR.rgb;
}
