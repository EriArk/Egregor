// SPDX-License-Identifier: GPL-3.0-or-later
// Tool only. Use the actual glass domes, strips and small lamps in the meshes
// to bake occlusion, light spill, landing deck contact and reflection fields.
// Neither the modeller nor Embree is part of the game.
#include <embree4/rtcore.h>
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <limits>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>

using namespace std;
namespace fs = std::filesystem;
using Index = uint32_t;
constexpr Index glass = 9, light = 4, instrument = 11;
constexpr float pi = 3.14159265359f;

struct V2 { float x, y; };
struct V {
    float x=0, y=0, z=0;
    V operator+(V b) const {return {x+b.x,y+b.y,z+b.z};}
    V operator-(V b) const {return {x-b.x,y-b.y,z-b.z};}
    V operator*(float f) const {return {x*f,y*f,z*f};}
    V operator*(V v) const {return {x*v.x,y*v.y,z*v.z};}
};
float dot(V a,V b) {return a.x*b.x + a.y*b.y + a.z*b.z;}
V cross(V a,V b) {return {a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x};}
float length(V a) {return sqrtf(dot(a,a));}
V unit(V a) {return a*(1.f/max(length(a),1.e-8f));}
struct Color {V rgb; float a;};
static_assert(sizeof(V)==12 && sizeof(V2)==8 && sizeof(Color)==16);

template<class T> void read(ifstream& in, vector<T>& a, size_t n) {
    a.resize(n);
    in.read(reinterpret_cast<char*>(a.data()), sizeof(T)*n);
}
Index word(ifstream& in) {
    Index i;
    in.read(reinterpret_cast<char*>(&i), sizeof(i));
    return i;
}
void write(ofstream& out, Index i) {out.write(reinterpret_cast<char*>(&i),sizeof(Index));}
template<class T> void write(ofstream& out, const vector<T>& a) {
    out.write(reinterpret_cast<const char*>(a.data()), sizeof(T)*a.size());
}
template<class T> void append(vector<T>& dst, const vector<T>& src) {
    dst.insert(dst.end(),src.begin(),src.end());
}
struct Mesh {
    Index mat=0;
    vector<V> pos, nrm;
    vector<V2> uv, energy;
    vector<Color> col;
    vector<Index> idx;
    void append_mesh(const Mesh& src) {
        Index base=pos.size();
        append(pos,src.pos); append(nrm,src.nrm); append(uv,src.uv); append(energy,src.energy);
        for (auto c:src.col) {
            c.a=src.mat/255.f;
            col.push_back(c);
        }
        for (auto i:src.idx) idx.push_back(i+base);
    }
};
// Keep the boarding port, lower ceiling and observation floor aligned, even
// where the dome builders supply curved surfaces. Emit the outside of each
// successive clipping plane, keeping the inner polygon for the next cut.
// The brass lift casing trims the exposed edges. No per-pixel cut-out.
void open_shaft(Mesh& m) {
    constexpr V middle{-2.91f,2.81f,16.12f};
    constexpr V extent{.815f,.586f,.815f};
    const V planes[]={{1,0,0},{-1,0,0},{0,0,1},{0,0,-1},{0,1,0},{0,-1,0}};
    vector<Index> output;
    output.reserve(m.idx.size());
    auto join=[&](Index i, Index j,float t)->Index {
        V2 u=m.uv[i],v=m.uv[j];
        V p=m.pos[i]+(m.pos[j]-m.pos[i])*t;
        m.pos.push_back(p);
        m.nrm.push_back(unit(m.nrm[i]+(m.nrm[j]-m.nrm[i])*t));
        m.uv.push_back({u.x+(v.x-u.x)*t, u.y+(v.y-u.y)*t});
        m.col.push_back({m.col[i].rgb+(m.col[j].rgb-m.col[i].rgb)*t,m.col[i].a});
        return m.pos.size()-1;
    };
    for(size_t i=0;i<m.idx.size();i+=3) {
        Index a=m.idx[i],b=m.idx[i+1],c=m.idx[i+2];
        bool misses=false;
        for(V plane:planes) {
            float bound=dot(plane,middle)+abs(dot(extent,plane));
            if(min({dot(plane,m.pos[a]),dot(plane,m.pos[b]),dot(plane,m.pos[c])}) >= bound) {
                misses=true;
                break;
            }
        }
        if(misses) {
            output.insert(output.end(),{a,b,c});
            continue;
        }
        vector<Index> pending{a,b,c}, next, outside;
        for(V plane:planes) {
            if(pending.size()<3) break;
            next.clear();
            outside.clear();
            float bound=dot(plane,middle)+abs(dot(extent,plane));
            Index prev=pending.back();
            float f=dot(plane,m.pos[prev])-bound;
            for(Index j:pending){
                float g=dot(plane,m.pos[j])-bound;
                if((g>0)!=(f>0)){
                    auto edge=join(prev,j,f/(f-g));
                    next.push_back(edge);
                    outside.push_back(edge);
                }
                (g>0 ? outside : next).push_back(j);
                prev=j;
                f=g;
            }
            for(size_t k=2;k<outside.size();k++){
                auto u=outside[0],v=outside[k-1],w=outside[k];
                if(length(cross(m.pos[v]-m.pos[u],m.pos[w]-m.pos[u]))>1.e-10f)
                    output.insert(output.end(),{u,v,w});
            }
            pending.swap(next);
        }
    }
    m.idx.swap(output);
}
struct Asset {
    fs::path name;
    vector<Mesh> meshes;
    explicit Asset(const fs::path& base, const fs::path& path): name(fs::relative(path,base)) {
        ifstream in(path,ios::binary);
        in.exceptions(ios::badbit | ios::failbit);
        if(word(in)!=0x334b4344) throw runtime_error("not a forge stream");
        Index count=word(in);
        if(count>12) throw runtime_error("too many finishes");
        meshes.resize(count);
        for(auto &m:meshes) {
            m.mat=word(in);
            Index n=word(in), k=word(in);
            if(m.mat>11 || !n || !k || k%3) throw runtime_error("invalid geometry");
            read(in,m.pos,n); read(in,m.nrm,n); read(in,m.uv,n);
            read(in,m.col,n); read(in,m.idx,k);
            if(*max_element(m.idx.begin(),m.idx.end())>=n) throw runtime_error("vertex out of range");
            if(name.filename().string()[0]!='_' && name.parent_path()!="detail")
                open_shaft(m);
            m.energy.resize(m.pos.size(),{1,0});
        }
    }
    void save(const fs::path& dest) const {
        auto target=dest/name;
        fs::create_directories(target.parent_path());
        ofstream out(target,ios::binary);
        out.exceptions(ios::badbit | ios::failbit);
        Mesh opaque, crystal;
        crystal.mat=glass;
        for (auto& m:meshes) (m.mat==glass ? crystal : opaque).append_mesh(m);
        write(out,0x4c414e54);
        write(out,Index(!opaque.idx.empty())+Index(!crystal.idx.empty()));
        for (auto s:{&opaque,&crystal}) {
            if(s->idx.empty()) continue;
            write(out,s->mat); write(out,s->pos.size()); write(out,s->idx.size());
            write(out,s->pos); write(out,s->nrm); write(out,s->uv);
            write(out,s->col); write(out,s->energy); write(out,s->idx);
        }
    }
};
struct Bulb {
    V p;
    float area=0;
};
struct World {
    RTCScene scene;
    vector<const Mesh*> objects;
    map<array<int,3>, Bulb> bulbs;
    // Compact neighbourhoods keep the offline bake insensitive to the number
    // of lamp filaments in distant rooms.
    vector<vector<Bulb>> grid;
    explicit World(RTCDevice device):scene(rtcNewScene(device)),grid(42*44) {}
    ~World(){rtcReleaseScene(scene);}
    void add(RTCDevice device, const Asset& asset) {
        for(const auto& mesh:asset.meshes) {
            if(mesh.mat==glass || mesh.idx.empty()) continue;
            auto geometry=rtcNewGeometry(device,RTC_GEOMETRY_TYPE_TRIANGLE);
            // Embree requires padding after the last shared float3.
            auto vertices=rtcSetNewGeometryBuffer(geometry,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,
                                                  sizeof(V),mesh.pos.size());
            copy(mesh.pos.begin(),mesh.pos.end(),static_cast<V*>(vertices));
            rtcSetSharedGeometryBuffer(geometry,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,
                                       mesh.idx.data(),0,12,mesh.idx.size()/3);
            bool glow=mesh.mat==light || mesh.mat==instrument;
            rtcSetGeometryMask(geometry,glow ? 2:1);
            rtcCommitGeometry(geometry);
            rtcAttachGeometryByID(scene,geometry,objects.size());
            rtcReleaseGeometry(geometry);
            objects.push_back(&mesh);
            if(!glow) continue;
            for(size_t j=0;j<mesh.idx.size();j+=3) {
                auto i=mesh.idx[j];
                V a=mesh.pos[i],b=mesh.pos[mesh.idx[j+1]],c=mesh.pos[mesh.idx[j+2]];
                V p=(a+b+c)*(1.f/3.f);
                // Cool bulbs contribute the blue sky tint on the objects.
                auto tint=mesh.col[i].rgb;
                float energy=mesh.mat==light ? 1.f:.13f;
                float w=length(cross(b-a,c-a))*.5f*energy*max(.12f,tint.x*1.38f-.54f*tint.z);
                auto &bulb=bulbs[{int(floorf(p.x*3+.5f)),int(floorf(p.y*3+.5f)),int(floorf(p.z*3+.5f))}];
                bulb.p=bulb.p+p*w;
                bulb.area+=w;
            }
        }
    }
    void finish(){
        rtcCommitScene(scene);
        for (auto& pair:bulbs) {
            auto b=pair.second;
            if(b.area<.00018f) continue;
            b.p=b.p*(1.f/b.area);
            b.area=min(b.area,.095f);
            for(int z=-12;z<32;z++) for(int x=-26;x<16;x++){
                V gap=b.p-V{x+.5f,b.p.y,z+.5f};
                if(dot(gap,gap)<min(21.f,3.7f+b.area*380.f))
                    grid[(z+12)*42+x+26].push_back(b);
            }
        }
    }
    RTCRayHit ray(V p,V d,float extent,unsigned mask) const {
        RTCRayHit h{};
        h.ray={p.x,p.y,p.z,.0014f,d.x,d.y,d.z,0.f,extent,mask,0,0};
        h.hit.geomID=RTC_INVALID_GEOMETRY_ID;
        rtcIntersect1(scene,&h);
        return h;
    }
    V2 shade(V p,V n,int samples) const {
        // Avoid dark pinholes on convex bevels by offsetting along the normal.
        p=p+n*.0035f;
        V side=unit(cross(n,abs(n.y)<.85f ? V{0,1,0}:V{0,0,1}));
        V up=cross(n,side);
        float occlusion=0;
        for(int i=0;i<samples;i++){
            float k=(i+.5f)/samples,phi=i*2.39996323f;
            V d=(side*cosf(phi)+up*sinf(phi))*sqrtf(k)+n*sqrtf(1-k);
            auto h=ray(p,d,1.08f,3);
            float t=h.ray.tfar;
            occlusion+=max(0.f,1.f-t/1.08f)/(.93f+3.65f*t);
        }
        float access=clamp(1.f-occlusion/samples,.035f,1.f);
        int x=clamp(int(floorf(p.x))+26,0,41), z=clamp(int(floorf(p.z))+12,0,43);
        float lum=0;
        for(const auto& bulb:grid[z*42+x]) {
            V d=bulb.p-p;
            float h=dot(n,d);
            if(h<0) continue;
            float r2=dot(d,d);
            if(r2>14.f) continue;
            float r=sqrtf(r2);
            float w=(h/r)*bulb.area*(1.f-r2/14.f)/(.014f+bulb.area*.55f+r2);
            if(w<.00055f) continue;
            auto hit=ray(p,d*(1.f/r),max(.004f,r-.017f),1);
            if(hit.hit.geomID==RTC_INVALID_GEOMETRY_ID) lum+=w;
        }
        return {access, min(lum,1.5f)};
    }
    void illuminate(Asset& asset,int samples) const {
        for(auto& mesh:asset.meshes) {
            if(mesh.mat==light || mesh.mat==instrument || mesh.mat==glass) continue;
            #pragma omp parallel for schedule(dynamic,256)
            for(size_t i=0;i<mesh.pos.size();i++) {
                mesh.energy[i]=shade(mesh.pos[i],unit(mesh.nrm[i]),samples);
            }
        }
    }
};
uint8_t quantize(float x){return uint8_t(clamp(int(roundf(x*255)),0,255));}

void deck(const World& world, const fs::path& dir,int samples) {
    // RG: accessibility of the skirting and actual spill of the fittings.
    // Atlas extent x=-26..16.666 and z=-10..32.666, at 48 pixels/metre.
    vector<uint8_t> texels(2048*2048*2,0);
    #pragma omp parallel for schedule(dynamic,4)
    for(int y=0;y<2048;y++) for(int x=0;x<2048;x++) {
        V p{(x+.5f)/48-26,.037f,(y+.5f)/48-10};
        // Fit the upper parquet in the unused space west of the apron.
        bool upper=p.x<-12.94f && p.z<5.0f;
        if (upper) p=p+V{18,3.348f,20};
        bool floor=upper || (p.z<=9.5f && p.x*p.x+p.z*p.z<85.f)
            || (p.z>9.f && p.z<27.f && abs(p.x)<4.4f)
            || (p.x<-3.9f && p.z>14.35f && p.z<28.9f)
            || (p.x>2.f && p.z>5.8f && p.z<29.f);
        V2 energy=floor ? world.shade(p,{0,1,0},samples):V2{1,0};
        size_t i=2*(y*2048+x);
        texels[i]=quantize(energy.x);
        texels[i+1]=quantize(sqrtf(energy.y));
    }
    ofstream out(dir/"contacts.raw",ios::binary);
    out.exceptions(ios::badbit | ios::failbit);
    write(out,texels);
}

void radiance(const World& world,const fs::path& dir){
    // Five panoramic probes in one texture. The shader box-projects them back
    // to the walls before sampling; the floor reflects the real window frames.
    const V cameras[]={{0,1.16,17},{-10,1.19,18.62},{0,1.47,1.7},{0,1.08,23.41},{-1.32,4.42,18.26},
                         {-19.81,1.13,18.67},{-12.92,1.06,25.16}};
    vector<uint8_t> texels(512*1792*3,0);
    #pragma omp parallel for schedule(dynamic,4)
    for(int y=0;y<1792;y++) for(int x=0;x<512;x++) {
        float a=((x+.5f)/512-.5f)*pi*2;
        float v=((y%256+.5f)/256-.5f)*pi;
        V from=cameras[y/256],d{cosf(a)*cosf(v),sinf(v),sinf(a)*cosf(v)};
        auto h=world.ray(from,d,56,3);
        V c{.008,.015,.043};
        if (h.hit.geomID!=RTC_INVALID_GEOMETRY_ID) {
            const auto& m=*world.objects.at(h.hit.geomID);
            size_t k=h.hit.primID*3;
            auto i=m.idx[k];
            c=m.col[i].rgb;
            c=c*c;
            if(m.mat==light) c=c*7.1f;
            else if(m.mat==instrument)c=c*1.15f;
            else {
                V2 energy=m.energy[i];
                V warm{1,.49,.21};
                V sky{.089,.129,.21};
                V indirect=y/256==2 ? sky*1.25f:sky+warm*.22f;
                c=c*(indirect+warm*min(1.7f,6.f*energy.y))*energy.x;
            }
        }
        size_t i=3*(y*512+x);
        texels[i]=quantize(sqrtf(c.x*.132f));
        texels[i+1]=quantize(sqrtf(c.y*.132f));
        texels[i+2]=quantize(sqrtf(c.z*.132f));
    }
    ofstream out(dir/"radiance.raw",ios::binary);
    out.exceptions(ios::badbit | ios::failbit);
    write(out,texels);
}

int main(int argc,char** argv) {
    if(argc!=4) {
        cerr<<"usage: irradiance forge-dir baked-dir samples\n";
        return 1;
    }
    fs::path src=argv[1],dest=argv[2];
    int samples=clamp(stoi(argv[3]),2,128);
    fs::create_directories(dest);
    vector<fs::path> names;
    for(auto& file:fs::recursive_directory_iterator(src))
        if(file.path().extension()==".bin") names.push_back(file.path());
    sort(names.begin(),names.end());
    if(names.empty()) return 1;
    auto device=rtcNewDevice("threads=6");
    if(!device) throw runtime_error("Embree unavailable");
    {
        vector<Asset> stationary;
        stationary.reserve(names.size());
        World station(device);
        for(const auto& path:names) {
            if(path.filename().string()[0]=='_') {
                Asset movable(src,path);
                World local(device);
                local.add(device,movable);
                local.finish();
                local.illuminate(movable,samples);
                movable.save(dest);
            } else {
                stationary.emplace_back(src,path);
                station.add(device,stationary.back());
            }
        }
        station.finish();
        for(auto& m:stationary) {
            station.illuminate(m,samples);
            m.save(dest);
            cout<<"Baked "<<m.name<<endl;
        }
        radiance(station,dest);
        deck(station,dest,samples);
        if(rtcGetDeviceError(device)!=RTC_ERROR_NONE) throw runtime_error("failed to trace meshes");
    }
    rtcReleaseDevice(device);
}
