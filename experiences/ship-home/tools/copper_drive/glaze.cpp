// SPDX-License-Identifier: GPL-3.0-or-later
// Reuse the game's single-threaded geometry reader and light hierarchy.
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wreturn-type"
#define main anchorage_tool_main
#include "../anchorages/light.cpp"
#undef main
#pragma GCC diagnostic pop

static void write_byte(ofstream& f, float v) {
    f.put(static_cast<char>(lroundf(clamp(v,0.f,1.f)*255.f)));
}

// Both gallery levels share an atlas. Bake daylight through the actual
// spandrels and rails and a separate short contact term for the floor.
static void project(const Scene& room, const fs::path& out) {
    ofstream file(out/"contact.raw",ios::binary);
    file.exceptions(ios::failbit|ios::badbit);
    for (int j=0;j<256;j++) for (int i=0;i<256;i++) {
        float x=(i+.5f)*.1f-12.8f, z=(j+.5f)*.1f-14.f;
        for (int k=0;k<2;k++) {
            float h=k ? 6.26f*clamp((z+10.f)/12.5f,0.f,1.f) : 0;
            V p{x,h+.039f,z};
            bool deck=k ? (z>=2.5f && z<5.5f) || (abs(x)>7.78f && abs(x)<11.32f && z>=-10.f && z<2.51f)
                        : (abs(x)<11.29f && z>-13.f && z<10.61f);
            if(!deck) {
                write_byte(file,1);
                write_byte(file,1);
                continue;
            }
            V normal=k && z<2.5f ? unit({0,1,-.501f}) : V{0,1,0};
            auto shade=room.shade(p,normal);
            float light=0;
            for(int s=0;s<5;s++) {
                float a=2.399963f*s, d=.0202f*sqrtf(s+.5f);
                V ray{.374f+cosf(a)*d,.632f,.676f+sinf(a)*d};
                if(!room.cast(p,ray,24.f).face)light+=.2f;
            }
            write_byte(file,shade[0]);
            write_byte(file,light);
        }
    }
}

int main(int argc,char** argv) {
    if(argc!=3)return 2;
    fs::path src=argv[1],dst=argv[2];
    vector<fs::path> list;
    for(const auto& e:fs::directory_iterator(src))
        if(e.path().extension()==".bin") list.push_back(e.path());
    sort(list.begin(),list.end());
    vector<Piece> fixed;
    Scene room;
    for(auto& path:list) {
        string key=path.stem().string();
        if(key=="court" || key=="bridge" || key=="gate" ||
           key=="bed" || key=="supports" || key=="weir") {
            auto& p=fixed.emplace_back(path);
            room.add(p.metal);
        } else {
            Piece p(path);
            if(key!="pool" && key!="fall" && key!="corona"){
                Scene own;
                own.add(p.metal);
                own.build(0,own.faces.size());
                own.illuminate(p.metal);
            }
            p.save(dst);
        }
    }
    if(!fixed.empty()) {
        if(fixed.size()!=6)return 3;
        room.build(0,room.faces.size());
        for(auto& p: fixed) {
            room.illuminate(p.metal);
            p.save(dst);
        }
        project(room,dst);
    }
    return list.empty()?4:0;
}
