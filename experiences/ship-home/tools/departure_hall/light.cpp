// SPDX-License-Identifier: GPL-3.0-or-later
// Use the existing single-threaded Lantern forge reader and Anchorage BVH.
// Only the window light, contact projection and local reflection probe differ.
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wreturn-type"
#define main anchorage_tool_main
#include "../anchorages/light.cpp"
#undef main
#pragma GCC diagnostic pop

static void write_channel(ofstream &out, float k) {
    out.put(static_cast<char>(lroundf(clamp(k,0.f,1.f)*255.f)));
}

static void contacts(const Scene &room, const fs::path &dest) {
    ofstream out(dest,ios::binary);
    out.exceptions(ios::failbit|ios::badbit);
    // In room coordinates. The floor shader samples at 12 texels per m.
    for (int j=0;j<256;j++) for (int i=0;i<384;i++) {
        V p{(i-191.5f)/12,.026f,(j-127.5f)/12};
        UV glow=room.shade(p,{0,1,0});
        float sun=0;
        // The same shaft crosses the full vault, including each brace.
        for(int k=0;k<5;k++) {
            float a=k*2.39996323f;
            float s=.0106f*sqrtf(k+.5f);
            V ray{.419f+s*cosf(a),.73f,.589f+s*sinf(a)};
            if (!room.cast(p,ray,27.f).face) sun+=.2f;
        }
        float side=abs(p.z);
        float dx=p.x-5.275f*clamp(roundf(p.x/5.275f),-2.f,2.f);
        float lamp=1.f/(1.f+.436f*(dx*dx+powf(side-3.13f,2.f)));
        write_channel(out,glow[0]);
        write_channel(out,sqrtf(glow[1]));
        write_channel(out,sun);
        write_channel(out,lamp);
    }
}

// Each exhibit can occupy any bay. Trace the actual feet, foliage and
// shade hood with a broad source high above the open side of the bed.
// The two channels hold contact visibility and direct light separately.
static void specimen(const Scene &scene, const fs::path &dest) {
    ofstream out(dest,ios::binary);
    out.exceptions(ios::failbit|ios::badbit);
    for(int j=0;j<128;j++) for(int i=0;i<128;i++) {
        V p{(i-63.5f)/16,.014f,(j-63.5f)/16};
        if (abs(p.x)>3.76f || abs(p.z)>3.76f) {
            write_channel(out,1);
            write_channel(out,1);
            continue;
        }
        float ao=scene.shade(p,{0,1,0})[0];
        float light=0;
        for(int k=0;k<13;k++) {
            float a=k*2.39996323f;
            float s=.019f*sqrtf(k+.5f);
            V ray{.162f+s*cosf(a),1,.291f+s*sinf(a)};
            if (!scene.cast(p,ray,6.2f).face) light+=1.f/13;
        }
        write_channel(out,max(.19f,1-2.83f*(1-ao)));
        write_channel(out,light);
    }
}

static void panorama(const Scene &room, const fs::path &dest) {
    ofstream out(dest,ios::binary);
    out.exceptions(ios::failbit|ios::badbit);
    for(int j=0;j<128;j++) for(int i=0;i<256;i++) {
        float a=((i+.5f)/128-1)*3.14159265f;
        float b=((j+.5f)/128-.5f)*3.14159265f;
        V d{cosf(a)*cosf(b),sinf(b),sinf(a)*cosf(b)};
        Hit h=room.cast({0,2.2f,0},d,36);
        V c=V{.058f,.093f,.205f}*(1.03f+.56f*d.y);
        if (h.face) {
            const auto &tri=*h.face;
            float light=.23f+.31f*abs(dot(unit(cross(tri.u,tri.v)),{.44f,.77f,.47f}));
            c=tri.ink*tri.ink*(tri.lum>0.f?5.1f*tri.lum:light);
        }
        for(int k=0;k<3;k++) write_channel(out,sqrtf(c[k]/6.f));
    }
}

int main(int argc, char **argv) {
    if (argc!=3) return 2;
    fs::path src=argv[1], dst=argv[2];
    fs::create_directories(dst);
    vector<fs::path> paths;
    for(auto &file:fs::directory_iterator(src))
        if(file.path().extension()==".bin") paths.push_back(file.path());
    sort(paths.begin(),paths.end());
    for(auto &path:paths) {
        Piece part(path);
        Scene room;
        string name=path.stem().string();
        room.add(part.metal);
        bool promenade=name.find("promenade_")==0;
        bool vault=name.find("vault_")==0;
        if (promenade || vault) {
            string family=name.substr(name.find('_')+1);
            auto other=src/((promenade?"vault_":"promenade_")+family+".bin");
            room.add(Piece(other).metal);
            room.add(Piece(src/"office.bin").metal);
        }
        room.build(0,room.faces.size());
        room.illuminate(part.metal);
        part.save(dst);
        if (name.find("bed_")==0) specimen(room,dst/(name+"_shade.raw"));
        if (promenade) {
            string family=name.substr(name.find('_')+1);
            contacts(room,dst/(family+"_light.raw"));
            panorama(room,dst/(family+"_sky.raw"));
        }
        cout<<"Lit "<<name<<endl;
    }
    return 0;
}
