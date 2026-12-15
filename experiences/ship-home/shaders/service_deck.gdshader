// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
uniform int light_detail = 1;
uniform vec2 fixture_gain=vec2(1.);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear_mipmap;
uniform vec3 origin;
varying vec2 deck;

void vertex() {
    deck = VERTEX.xz;
}

void fragment() {
    // Powder-coated removable plates with a gasket, milled lip and inset screws.
    vec2 cell = deck / vec2(1.12, 0.84);
    vec2 corner = (0.5 - abs(fract(cell) - 0.5)) * vec2(1.12, 0.84);
    float aa = clamp(max(fwidth(deck.x), fwidth(deck.y)), 0.001, 0.045);
    float edge = min(min(corner.x, corner.y), (corner.x + corner.y - 0.051) * 0.707);
    float seam = 1.0 - smoothstep(0.0, 0.007 + aa, edge);
    float lip = 1.0 - smoothstep(0.001, 0.004 + aa, abs(edge - 0.013));
    float bolt = 1.0 - smoothstep(0.008, 0.013 + aa, length(corner - vec2(0.063)));
    float near_detail = 1.0 - smoothstep(0.012, 0.045, aa);
    float brushed = texture(grain, deck * vec2(0.51, 10.5)).r - 0.93;
    float panel = fract(dot(floor(cell), vec2(0.738, 0.427)));
    vec2 uv = (deck + origin.xz) / 16.0 + 0.5;
    float base = textureLod(contacts, uv, 1.15).r;
    float shade = textureLod(contacts, uv, 2.95).r;
    float clear = (1.0 - 0.56 * base) * (1.0 - 0.51 * shade);
    // The mill runs along the long edge. A bevel and recessed fastener
    // catch the strip light from opposite sides as the observer walks past.
    vec2 slope = vec2(0.);
    float socket = 0.;
    float wear = 0.;
    float bevel = near_detail * (0.56 * lip + 0.72 * bolt);
    if (light_detail>0) {
        vec2 side = sign(.5-fract(cell));
        vec2 inward = side*vec2(1.-step(corner.y,corner.x),step(corner.y,corner.x));
        vec2 hub = corner-vec2(.063);
        float slot = abs(hub.x+hub.y*(.55+panel))*.7;
        socket = bolt*near_detail*(1.-smoothstep(.001,.002+aa,slot));
        wear = (brushed+.056)*near_detail;
        // Break the brushed reflection with minute parallel tool marks.
        if (light_detail>1) {
            vec2 pos = deck * vec2(.7,4.8)+panel;
            float track = texture(grain,pos).r;
            wear += near_detail*.65*(track-.94);
            socket += .6*bolt*near_detail*smoothstep(.006,.010,length(hub));
        }
        slope = near_detail*(-.45*inward*lip + 26.*side*hub*bolt);
        slope.y += wear*.50;
        NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
        bevel += .18*near_detail*lip+.11*wear;
    }
    ALBEDO = vec3(0.032,0.068,0.085) * (0.82 + panel * 0.35 + brushed * 1.2 + bevel) *
        (1.0 - 0.83 * seam) * (1. - .76*socket) * clear;
    METALLIC = clamp(.34 + .54 * bevel - .16*socket, .12, .96);
    ROUGHNESS = clamp(0.39 + panel * 0.10 + brushed * 0.9 + wear * .46 + socket * .33 + seam * 0.26 - bevel * 0.27, 0.18, 0.94);
    // The two overhead strips reflected on brushed plating. Only the upward face
    // sees the lamps. The view ray is in ship coordinates, including in photo mode.
    vec3 eye = INV_VIEW_MATRIX[3].xyz - origin;
    vec2 hit = deck + (deck - eye.xz) * (2.42 / max(eye.y, 0.12));
    hit += 1.7*slope;
    float lamp = hit.y < 0.0 ? -3.3 : 3.5;
    vec2 delta = vec2(max(abs(hit.x)-0.76,0.0), (hit.y - lamp) * 0.62);
    float glow = 1.0 / (1.0 + 4.8 * dot(delta,delta));
    vec3 tint = lamp < 0.0 ? vec3(0.32,0.87,0.86) : vec3(1.0,0.63,0.29);
    float sheen = .15*glow;
    if (light_detail>0) {
        // Elongate the reflection along the grain, broken up by the milled finish.
        vec2 blur = vec2(max(abs(hit.x)-.73,0.),hit.y-lamp);
        blur.y += brushed*2.1;
        float strip = 1./(1.+dot(blur*blur,vec2(6.8,2.1)));
        sheen += .29*strip*strip + .072*glow;
        if (light_detail>1) {
            float polish = texture(grain,deck*vec2(2.2,21.)).r;
            float rib = smoothstep(.10,.43,abs(fract(hit.x/.212)-.5));
            sheen += (.28+.39*rib)*polish*exp2(-dot(blur*blur,vec2(59.,26.)));
        }
        // Coloured spill along the satin plating stays put while the highlight travels.
        vec2 pool = deck-vec2(0.,deck.y<0.?-3.3:3.5);
        vec3 local = deck.y<0. ? vec3(.23,.80,.97) : vec3(1.,.48,.19);
        ALBEDO *= .66 + 1.16*(deck.y<0.?fixture_gain.x:fixture_gain.y)*local/(1.+.57*dot(pool,pool));
    }
    EMISSION = (lamp<0.?fixture_gain.x:fixture_gain.y)*tint*sheen*clear*(1.-seam)*(1.-socket)*(1.-ROUGHNESS)*step(0.,eye.y);
}
