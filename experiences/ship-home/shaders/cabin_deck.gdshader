shader_type spatial;
uniform int light_detail = 1;
uniform vec2 fixture_gain=vec2(1.);
render_mode cull_disabled;
uniform sampler2D veneer : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 timber : source_color = vec4(0.48, 0.355, 0.27, 1.0);
uniform vec4 runner : source_color = vec4(0.115, 0.255, 0.26, 1.0);
uniform vec4 binding : source_color = vec4(0.76, 0.57, 0.33, 1.0);
uniform float tank_gain=1.;
uniform vec4 tank_spill; // Centre and tangent of the installed aquarium in deck coordinates.
uniform float helm_shade : hint_range(0.0, 1.0) = 0.0;
varying vec2 plan;

void vertex() {
    plan = VERTEX.xz;
}

void fragment() {
    float course = floor(plan.x / 0.34);
    vec2 board = vec2(plan.x / 0.34, plan.y / 2.12 + fract(course * 0.382));
    vec2 joint = min(fract(board), 1.0 - fract(board)) * vec2(0.34, 2.12);
    float aa = max(fwidth(plan.x) + fwidth(plan.y), 0.001);
    float seam = 1.0 - smoothstep(0.0, 0.003 + min(aa, 0.014), min(joint.x, joint.y));
    float figure = texture(grain, vec2(plan.x * 3.4 + course * 0.27, plan.y * 0.25)).r;
    vec3 walnut = texture(veneer, vec2(plan.y * 0.57 + course * 0.382, plan.x * 1.25)).rgb;
    vec3 wood = mix(timber.rgb, walnut, 0.67) * (0.70 + 0.24 * figure + 0.21 * fract(course * 0.618));
    // Grain direction follows each plank. The end joints and varnish
    // are on the timber only, never on the fabric runner.
    float pores = 0.;
    float varnish = 0.;
    vec2 slope = vec2(0.);
    if (light_detail>0) {
        float close = 1.-smoothstep(.008,.048,aa);
        float growth = dot(walnut,vec3(.36,.52,.12));
        pores = close*(smoothstep(.045,.24,growth)-.5);
        float ash = fract(dot(floor(board),vec2(.37,.63)));
        varnish = (.4+.6*ash)*(.68+.32*close);
        float ridge = 1.-smoothstep(.002,.006+aa,min(joint.x,joint.y));
        vec2 facing = sign(.5-fract(board));
        vec2 side = facing*vec2(1.-step(joint.y,joint.x),step(joint.y,joint.x));
        slope = -.19*close*ridge*side;
        slope.x += .042*pores;
        if (light_detail>1) {
            float fibre = texture(grain,plan*vec2(14.,.43)+vec2(course*.19,figure*.15)).r;
            slope.x += (fibre-.93)*.45*close;
            wood *= 1.+(fibre-.93)*.84*close;
        }
        wood *= vec3(.89,.84,.79)+vec3(.19,.20,.21)*ash+.19*pores;
    }
    wood *= 1.0 - 0.44 * seam;
    // Cut the ends of the inset runner to the same radius as the interior trim.
    vec2 end = abs(plan - vec2(0.0, 0.62)) - vec2(0.66, 3.80);
    float edge = length(max(end, vec2(0.0))) + min(max(end.x, end.y), 0.0) - 0.18;
    float cloth = 1.0 - smoothstep(-aa, aa, edge);
    float piping = 1.0 - smoothstep(0.005, 0.012 + aa, abs(edge + 0.047));
    vec3 weave = runner.rgb * (0.78 + 0.26 * texture(grain, plan * 6.0).r);
    float rib = sin(103.0 * (plan.y + abs(plan.x) * 0.48)) * (1.0 - smoothstep(0.014, 0.045, aa));
    weave *= 1.0 + rib * 0.045;
    float end_motif = abs(abs(plan.y - 0.62) - 3.54 + abs(plan.x) * 0.33);
    float stitch = 1.0 - smoothstep(0.007, 0.011 + aa, abs(end_motif - 0.045));
    weave = mix(weave, binding.rgb, stitch * 0.48 * (1.0 - smoothstep(0.65, 0.70, abs(plan.x))));
    ALBEDO = mix(wood, mix(weave, binding.rgb, 0.78 * piping), cloth);
    // Only the forward recess falls into shadow when the pilot takes the seat.
    float bow = (1.0-smoothstep(-3.65,-2.3,plan.y))*(1.0-smoothstep(1.65,2.7,abs(plan.x)));
    ALBEDO *= mix(vec3(1.0),vec3(.078,.10,.13),bow*helm_shade);
    // A local ripple of refracted tank light on the deck in front of the glass.
    vec2 tank = plan - tank_spill.xy;
    vec2 patch = vec2(dot(tank, tank_spill.zw), dot(tank, vec2(-tank_spill.w, tank_spill.z)));
    float spill = 1.0 - smoothstep(0.30, 1.0, dot(patch / vec2(1.51, 0.91), patch / vec2(1.51, 0.91)));
    spill *= tank_gain;
    EMISSION = vec3(0.0);
    if (spill > 0.0) {
        float drift = TIME * 0.48;
        float waves = sin(patch.x * 12.4 + 1.7 * sin(patch.y * 5.1 + drift))
                    + sin(patch.y * 12.0 - 1.35 * sin(patch.x * 5.7 - drift * 0.71));
        float caustic = 1.0 - smoothstep(0.06, 0.36, abs(waves));
        EMISSION = vec3(0.025, 0.22, 0.19) * spill * (0.13 + 0.72 * caustic);
    }
    // Contact at the uprights, wider shade under furnishings and soft falloff
    // at the hull. The runner stays matte under the polished metal binding.
    vec2 uv = plan / 16.0 + 0.5;
    float foot = textureLod(contacts, uv, 1.2).r;
    float skirt = textureLod(contacts, uv, 2.92).r;
    float wall = smoothstep(5.1, 6.12, length(plan - vec2(0.0,0.60)));
    float clear = (1.0 - foot * 0.63) * (1.0 - skirt * 0.55) * (1.0 - wall * 0.50);
    ALBEDO *= clear;
    ROUGHNESS = mix(0.30 + 0.13 * figure + seam * 0.25, 0.92 - 0.56 * piping, cloth);
    slope *= 1.-cloth;
    NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
    ROUGHNESS = clamp(ROUGHNESS - (1.-cloth)*(.085*varnish+.104*pores),.18,.98);
    METALLIC = 0.55 * piping;
    vec3 eye = INV_VIEW_MATRIX[3].xyz;
    vec2 lens = plan + (plan - eye.xz) * (2.80 / max(eye.y, 0.15)) - vec2(0.0, 0.60);
    lens += 3.4*slope;
    float ring = length(lens) - 0.91;
    float glint = (1.0 - cloth) * (1.0 - seam) * (0.73 + 0.27 * figure) / (1.0 + ring * ring * 3.8);
    if (light_detail>0) {
        // Splayed paths of the two bow windows. Diffuse bands stay on the
        // boards. Their satin reflection follows the observer across the grain.
        vec2 local = vec2(abs(plan.x),plan.y);
        vec2 light = local - vec2(.96,-1.82);
        vec2 pane = vec2(dot(light,vec2(.80,.60)),dot(light,vec2(-.60,.80)));
        float cast = 1.-smoothstep(.19,1.,dot(pane*pane,vec2(.59,.21)));
        float bars = smoothstep(.012,.130,abs(abs(pane.x)-.42));
        float wash = cast*(.19+.81*bars)*fixture_gain.x;
        ALBEDO *= .81+vec3(.36,.72,.94)*wash;
        EMISSION += vec3(.018,.065,.091)*wash*(1.-.74*cloth);
        // Soft amber highlight on the inner lip of the visible roof ring.
        float shine = 1./(1.+75.*ring*ring);
        EMISSION += vec3(.21,.128,.045)*shine*varnish*(1.-seam)*(1.-cloth)*fixture_gain.y;
        if (light_detail>1) {
            vec2 ray = plan+(plan-eye.xz)*(1.53/max(eye.y,.16));
            ray += 2.8*slope;
            vec2 glass = vec2(abs(ray.x),ray.y-.60);
            float arc = length(glass)-5.86+(figure-.9)*.91;
            float sill = (1.-smoothstep(-4.76,-3.28,glass.y))/(1.+1.08*arc*arc);
            float frame = smoothstep(.0,.24,abs(sin(atan(glass.x,-glass.y+.0001)*12.)));
            EMISSION += vec3(.039,.076,.100)*sill*frame*(1.-cloth)*(1.-seam)*fixture_gain.x;
        }
    }
    EMISSION = (EMISSION + vec3(0.096,0.065,0.031) * glint * fixture_gain.y) * clear;
}
