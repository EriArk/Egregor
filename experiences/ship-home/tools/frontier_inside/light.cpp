// SPDX-License-Identifier: GPL-3.0-or-later
// Lantern's visibility and lamp integrator. Its lift cut is outside this room.
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wreturn-type"
#define main unused_lantern_cli
#include "../lantern/irradiance.cpp"
#undef main
#pragma GCC diagnostic pop

// Visibility of the actual glazed openings, including sash bars and planted
// sills. Keep these separate so the host's day/night cycle can crossfade them.
void parquet(const World &world, const fs::path &dir, int samples) {
    constexpr int size = 320;
    vector<uint8_t> pixels(size * size * 4);
    #pragma omp parallel for schedule(dynamic,4)
    for (int y=0; y<size; ++y) for (int x=0; x<size; ++x) {
        V p{(x+.5f)/32-5, .034f, (y+.5f)/32-5};
        if (abs(p.x)>3.8 || abs(p.z)>4.25) continue;
        auto e = world.shade(p,{0,1,0},samples);
        float sun=0, sky=0;
        for (int i=0; i<samples; ++i) {
            float a=i*2.39996323f, r=sqrtf((i+.5f)/samples);
            float u=r*cosf(a), v=r*sinf(a);
            V d{-1,.48f+.026f*v,-.31f+.028f*u};
            sun+=world.ray(p,d,p.x+3.87f,1).hit.geomID==RTC_INVALID_GEOMETRY_ID;
            V q{3.89f,1.68f+.78f*v,.52f+1.13f*u};
            sky+=world.ray(p,q-p,1.f,1).hit.geomID==RTC_INVALID_GEOMETRY_ID;
        }
        size_t k=(y*size+x)*4;
        pixels[k]=quantize(e.x);
        pixels[k+1]=quantize(sqrtf(e.y));
        pixels[k+2]=quantize(sun/samples);
        pixels[k+3]=quantize(sky/samples);
    }
    ofstream out(dir/"floor.raw", ios::binary);
    out.exceptions(ios::badbit | ios::failbit);
    write(out,pixels);
}

// Two side benches (2 cm per texel) and the customer counter (1.05 cm).
// This small luminance map lets plain tabletops receive detailed shadowing
// from the selected stock. The moving tray gets a separate soft footprint.
void benches(const World &world,const fs::path &path,int samples) {
    constexpr int width=256, height=160;
    vector<uint8_t> pixels(width*height);
    #pragma omp parallel for schedule(dynamic,4)
    for (int y=0; y<height; ++y) for (int x=0; x<width; ++x) {
        V p;
        if (y<112) {
            p={(x<128 ? -2.388f:2.388f)+(x%128-63.5f)*.02f,
               .469f,-2.921f+(y-55.5f)*.02f};
        } else {
            p={(x-127.5f)*.0105f,.680f,-1.749f+(y-135.5f)*.020f};
            if (abs(p.x-.137f)<.6835f && abs(p.z+1.736f)<.331f) p.y=.692f;
        }
        pixels[y*width+x]=quantize(world.shade(p,{0,1,0},samples).x);
    }
    ofstream out(path,ios::binary);
    out.exceptions(ios::badbit | ios::failbit);
    write(out,pixels);
}

int main(int argc,char **argv) {
    if (argc!=4) return 2;
    fs::path src=argv[1], dest=argv[2];
    int samples=clamp(stoi(argv[3]),2,128);
    RTCDevice device=rtcNewDevice("threads=2");
    if (!device) throw runtime_error("Embree unavailable");
    vector<fs::path> paths;
    for (auto& item:fs::recursive_directory_iterator(src))
        if (item.path().extension()==".bin") paths.push_back(item.path());
    sort(paths.begin(),paths.end());
    vector<Asset> common;
    for (auto& file:paths)
        if (file.parent_path()==src/"room") common.emplace_back(src,file);
    {
        World room(device);
        for (auto &part:common) room.add(device,part);
        room.finish();
        for (auto &part:common) {
            room.illuminate(part,samples);
            part.save(dest);
        }
        parquet(room,dest,samples);
    }
    for (auto& file:paths) {
        auto group=file.parent_path();
        if (group==src/"room") continue;
        Asset part(src,file);
        World scene(device);
        if (group==src/"work" || group==src/"roof" || group==src/"sill")
            for (auto &fixed:common) scene.add(device,fixed);
        scene.add(device,part);
        scene.finish();
        if (group==src/"work")
            benches(scene,dest/("bench-"+file.stem().string()+".raw"),samples);
        scene.illuminate(part,samples);
        part.save(dest);
    }
    if (rtcGetDeviceError(device)!=RTC_ERROR_NONE) throw runtime_error("Light bake failed");
    rtcReleaseDevice(device);
}
