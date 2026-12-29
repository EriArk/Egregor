// SPDX-License-Identifier: GPL-3.0-or-later
// Reuse Lantern's single-threaded diffuse tracer. Keep the moving shutters
// and live coals out of permanent occlusion on the masonry and stock rack.
#define main anchorage_main
#include "../anchorages/light.cpp"
#undef main

void fixed(Scene &scene, Surface part) {
    vector<U> fixed;
    for (size_t i = 0; i < part.idx.size(); i += 3) {
        int mode = lroundf(part.color[part.idx[i]][3] * 255.f);
        if (mode < 12) fixed.insert(fixed.end(), part.idx.begin()+i, part.idx.begin()+i+3);
    }
    part.idx.swap(fixed);
    scene.add(part);
}

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    fs::path src=argv[1], dst=argv[2];
    for (const auto &file: fs::directory_iterator(src)) {
        if (file.path().extension() != ".bin") continue;
        Piece piece(file);
        Scene scene;
        auto &surface = piece.metal;
        const auto key = file.path().stem().string();
        if (key=="pantry" || key=="bench" || key=="kiln") fixed(scene,surface);
        else scene.add(surface);
        scene.build(0,scene.faces.size());
        for (size_t i=0; i<surface.pos.size(); ++i) {
            const int mode=lroundf(surface.color[i][3]*255.f);
            if (mode==LIGHT || mode==LIT || mode==12 || mode==13 || mode>=16) continue;
            surface.energy[i] = scene.shade(surface.pos[i],unit(surface.normal[i]));
        }
        piece.save(dst);
    }
    return 0;
}
