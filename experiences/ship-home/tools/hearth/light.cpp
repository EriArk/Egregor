// SPDX-License-Identifier: GPL-3.0-or-later
// The existing anchorage hierarchy is single-threaded and takes Forge surfaces.
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wreturn-type"
#define main anchorage_tool_main
#include "../anchorages/light.cpp"
#undef main
#pragma GCC diagnostic pop

static void sample(ofstream& file, float value) {
    file.put(static_cast<char>(lroundf(clamp(value, 0.f, 1.f)*255.f)));
}

// R is contact visibility, G the projected brass transoms and sill, B the
// opposed sconce. Reserve the bottom 64 scanlines for the actual worktops.
static void parquet(const Scene& room, const fs::path& folder) {
    ofstream out(folder/"parquet.raw", ios::binary);
    out.exceptions(ios::failbit|ios::badbit);
    for (int y=0;y<320;y++) for (int x=0;x<288;x++) {
        V p;
        if (y<256) {
            p={(x-143.5f)/32.f,.03f,(y-127.5f)/32.f};
        } else if (x<112) {
            p={(x-55.5f)/35.f, .769f, (y-287.5f)/35.f-1.38f};
        } else {
            int s=x<200?-1:1;
            p={s*(3.52f+(y-287.5f)/40.f), .894f, .8f+((x-112)%88-43.5f)/34.f};
        }
        auto uv=room.shade(p,{0,1,0});
        float window=0;
        // The fixed lower sash throws shadows across the planks. Keep the
        // three high interchangeable fanlights out of this common light map.
        for (int j=0;j<7;j++) {
            float a=j*2.399963f, k=.008f*sqrtf(j+.5f);
            V ray{-.439f+k*cosf(a),.536f+k*sinf(a),-1.f};
            float d=p.z+4.46f;
            if (p.y+d*ray.y<3.37f && !room.cast(p,ray,d).face)
                window+=1.f/7.f;
        }
        V q{p.x<0?-4.59f:4.59f,1.996f,-2.245f};
        float glow=0;
        for(int j=-1;j<=1;j++) {
            V d=q+V{0,.236f*j,.729f*j}-p;
            if(!room.cast(p,d,.998f).face)glow+=1.f/3.f;
        }
        sample(out,uv[0]);
        sample(out,window);
        sample(out,glow);
    }
}

// Check the joins before packing. The frame above the windows differs by
// family, but even the undressed structural room must close against the sky.
static void reveals(const Scene& room) {
    const V stations[]={{0,1.3f,3.14f},{2.57f,1.2f,.8f},{-2.57f,1.2f,.8f},
        {0,1.2f,.09f},{.447f,1.912f,1.44f},{2.22f,1.959f,3.737f},
        {-2.68f,1.43f,-3.49f},{2.68f,1.43f,-3.49f}};
    int samples=0;
    for(auto p:stations) for(int i=0;i<360;i++) {
        float a=i*.0174532925f;
        for(float y:{-3.f,-1.f,-.5f,-.24f,-.1f,0.f,.1f,.24f,.5f,1.f,3.f}) {
            V d=unit({cosf(a),y,sinf(a)});
            if(!room.cast(p,d,30.f).face) {
                cerr<<"Open from "<<p.x<<","<<p.y<<","<<p.z<<" into "<<i<<"/"<<y<<endl;
                throw runtime_error("Open room reveal");
            }
            ++samples;
        }
    }
    cout<<"Closed structural room, "<<samples<<" rays"<<endl;
}

int main(int argc,char** argv) {
    if(argc!=3)return 2;
    fs::path source=argv[1], dest=argv[2];
    vector<fs::path> paths;
    for (const auto& file:fs::directory_iterator(source))
        if(file.path().extension()==".bin") paths.push_back(file.path());
    sort(paths.begin(),paths.end());
    vector<Piece> fixed;
    vector<string> shared;
    ifstream entries(source/"fixed.txt");
    for(string name;entries>>name;)shared.push_back(name);
    Scene room;
    for(const auto& file:paths) {
        string key=file.stem().string();
        if(find(shared.begin(),shared.end(),key)!=shared.end()){
            auto& part=fixed.emplace_back(file);
            room.add(part.metal);
        } else {
            Piece part(file);
            Scene piece;
            piece.add(part.metal);
            piece.build(0,piece.faces.size());
            piece.illuminate(part.metal);
            part.save(dest);
            cout<<"Lit "<<key<<endl;
        }
    }
    if(fixed.size()!=shared.size())throw runtime_error("Missing fixed architecture");
    if(!fixed.empty()){
        room.build(0,room.faces.size());
        reveals(room);
        for (auto& part:fixed) {
            room.illuminate(part.metal);
            part.save(dest);
            cout<<"Lit "<<part.name<<endl;
        }
        parquet(room,dest);
    }
}
