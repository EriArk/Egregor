// SPDX-License-Identifier: GPL-3.0-or-later
// Share Lantern's forge streams, emitter grid, and Embree integrator. Only
// the camera, footprint and assembly schedule for this room are different.
// The shared offline implementation has its own CLI entry point. Its
// implicit main() return is not meaningful when included under a new name.
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wreturn-type"
#define main unused_lantern_cli
#include "../lantern/irradiance.cpp"
#undef main
#pragma GCC diagnostic pop

// A floor contact field, always in room space. Leave moving feet and the
// two interchangeable planters out of the static visibility solution.
void floor_map(const World &world, const fs::path &dir, int samples) {
    vector<uint8_t> pixels(512 * 512 * 4);
    #pragma omp parallel for schedule(dynamic,4)
    for (int y=0; y<512; ++y) for (int x=0; x<512; ++x) {
        const V p{(x+.5f)/32-8, .029f, (y+.5f)/32-8};
        auto b = world.shade(p, {0,1,0}, samples);
        // Soft banks of light from the glowing transit hall and six aisle
        // pendants. Store their visibility separately from the contact term.
        float daylight=0, lamps=0;
        for (int i=0; i<samples; ++i) {
            float angle=i*2.39996323f, r=sqrtf((i+.5f)/samples);
            float du=r*cosf(angle), dv=r*sinf(angle);
            V d{-.245f+.071f*du,.379f+.051f*dv,-1.f};
            auto ray=world.ray(p,d,max(.01f,p.z+7.585f),1);
            daylight += ray.hit.geomID==RTC_INVALID_GEOMETRY_ID;
            V bulb{copysignf(2.469f,p.x), 2.49f,
                   2.092f+clamp(roundf((p.z-2.092f)/2.973f),-1.f,1.f)*2.973f};
            V delta=bulb+V{du*.215f,0,dv*.215f}-p;
            auto direct=world.ray(p,delta,.997f,1);
            if (direct.hit.geomID==RTC_INVALID_GEOMETRY_ID)
                lamps += 1.f/(1.f+.746f*(delta.x*delta.x+delta.z*delta.z));
        }
        size_t k = (y*512+x)*4;
        pixels[k] = quantize(b.x);
        pixels[k+1] = quantize(sqrtf(b.y));
        pixels[k+2] = quantize(daylight/samples);
        pixels[k+3] = quantize(lamps/samples);
    }
    ofstream out(dir/"contacts.raw", ios::binary);
    out.exceptions(ios::badbit | ios::failbit);
    write(out, pixels);
}

// One box-projected sky per hall, including the real ceiling and suspended
// mechanisms. Encode radiance as sqrt(L/6), to keep the enamel highlights.
void probe(const World &world, const fs::path &file) {
    vector<uint8_t> pixels(384 * 192 * 3);
    #pragma omp parallel for schedule(dynamic,4)
    for (int y=0; y<192; ++y) for (int x=0; x<384; ++x) {
        const float a = ((x+.5f)/384-.5f)*2*pi, b = ((y+.5f)/192-.5f)*pi;
        V ray{cosf(a)*cosf(b), sinf(b), sinf(a)*cosf(b)};
        auto h = world.ray({0,1.31f,0},ray,32,3);
        V c{.16f,.29f,.52f};
        if (h.hit.geomID != RTC_INVALID_GEOMETRY_ID) {
            const auto& m = *world.objects.at(h.hit.geomID);
            auto i = m.idx[h.hit.primID*3];
            V v = m.col[i].rgb;
            if (m.mat==light) c = v*v*6.f;
            else if (m.mat==instrument) c = v*v*1.36f;
            else {
                V2 e=m.energy[i];
                c = v*v*(V{.22f,.27f,.38f}+V{1,.53f,.21f}*min(1.96f,5.f*e.y))*e.x;
                if (m.mat==8) c=c*.3f;
            }
        }
        size_t k = (y*384+x)*3;
        pixels[k] = quantize(sqrtf(c.x/6));
        pixels[k+1] = quantize(sqrtf(c.y/6));
        pixels[k+2] = quantize(sqrtf(c.z/6));
    }
    ofstream out(file, ios::binary);
    out.exceptions(ios::badbit | ios::failbit);
    write(out, pixels);
}

int main(int argc,char** argv) {
    if (argc!=4) return 2;
    fs::path src=argv[1], dest=argv[2];
    int samples=clamp(stoi(argv[3]),2,128);
    fs::create_directories(dest);
    RTCDevice device=rtcNewDevice("threads=2");
    if (!device) throw runtime_error("Embree unavailable");
    vector<fs::path> names;
    for (auto& path:fs::recursive_directory_iterator(src))
        if (path.path().extension()==".bin") names.push_back(path.path());
    sort(names.begin(),names.end());
    vector<Asset> base;
    for (const auto &name:names) {
        if (name.parent_path()==src/"hall") base.emplace_back(src,name);
        if (name.parent_path()==src/"moving") {
            Asset moving(src,name);
            World local(device);
            local.add(device,moving);
            local.finish();
            local.illuminate(moving,samples);
            moving.save(dest);
        }
    }
    {
        World hall(device);
        for (auto& a:base) hall.add(device,a);
        hall.finish();
        for (auto& a:base) {
            hall.illuminate(a,samples);
            a.save(dest);
        }
        floor_map(hall,dest,samples);
    }
    for (const string name:{"cinder","prism","sounding"}) {
        Asset roof(src,src/"vault"/(name+".bin"));
        World hall(device);
        for (auto& a:base) hall.add(device,a);
        hall.add(device,roof);
        hall.finish();
        hall.illuminate(roof,samples);
        roof.save(dest);
        probe(hall,dest/(name+".raw"));
    }
    if (rtcGetDeviceError(device)!=RTC_ERROR_NONE) throw runtime_error("failed to trace meshes");
    rtcReleaseDevice(device);
}
