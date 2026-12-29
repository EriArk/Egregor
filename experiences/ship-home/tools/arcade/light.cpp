// SPDX-License-Identifier: GPL-3.0-or-later
// Borrow Lantern's single-threaded tracer. No render device or game scene.
// The included command-line tool normally gets C++'s implicit return 0.
// Its renamed entry point is unused here.
#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wreturn-type"
#endif
#define main anchorage_main
#include "../anchorages/light.cpp"
#undef main
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

namespace {
struct Bounds {
    V lo,hi;
    const char* name;
};
const Bounds reserved[] = {
    {{-6.381f,0,-2.511f},{-3.454f,3.541f,2.711f},"oven"},
    {{-2.611f,0,-5.731f},{ 2.611f,3.541f,-2.804f},"chart"},
    {{ 3.454f,0,-2.511f},{ 6.381f,3.541f,2.711f},"nursery"},
    {{-2.63f,0,-2.802f},{2.63f,4.201f,5.18f},"crossing"},
    {{-3.45f,0,-2.125f},{3.45f,4.201f,2.67f},"shops"},
    {{-6.08f,0,3.56f},{6.08f,4.201f,5.064f},"lower aisle"}
};

bool intersects(V a,V b,V c,const Bounds& room){
    V lo=low(a,low(b,c)),hi=high(a,high(b,c));
    for(int k=0;k<3;++k)
        if(hi[k]<=room.lo[k] || lo[k]>=room.hi[k])return false;
    // Clip the whole face, including long edges with both ends in the clear.
    vector<V> poly{a,b,c},cut;
    for(int k=0;k<3;++k) for(int sign:{-1,1}){
        if(poly.empty())return false;
        float plane=sign>0?room.hi[k]:room.lo[k];
        V prev=poly.back();
        cut.clear();
        for(V p:poly){
            bool keep=(p[k]-plane)*sign<0;
            if(keep!=((prev[k]-plane)*sign<0))
                cut.push_back(prev+(p-prev)*((plane-prev[k])/(p[k]-prev[k])));
            if(keep)cut.push_back(p);
            prev=p;
        }
        poly.swap(cut);
    }
    return !poly.empty();
}

void inspect(const Piece& part){
    const auto& s=part.metal;
    for(unsigned i=0;i<s.idx.size();i+=3){
        V a=s.pos[s.idx[i]],b=s.pos[s.idx[i+1]],c=s.pos[s.idx[i+2]];
        for(const auto& box:reserved){
            if(!intersects(a,b,c,box))continue;
            cerr<<part.name<<" in "<<box.name<<": "
                <<a.x<<","<<a.y<<","<<a.z<<" / "<<b.x<<","<<b.y<<","<<b.z<<" / "
                <<c.x<<","<<c.y<<","<<c.z<<endl;
            throw runtime_error("Intrusion into clear volume");
        }
    }
}

void envelope(const Scene& hull){
    for(float x:{-2.58f,0.f,2.58f}) for(float z:{-1.9f,.1f,4.75f})
        for(int i=0;i<64;++i) for(int j=0;j<40;++j) {
            float a=(i+.5f)*6.2831853f/64.f,b=(j+.5f)*3.14159265f/40.f;
            V d={cosf(a)*sinf(b),cosf(b),sinf(a)*sinf(b)};
            V eye={x,1.4f,z};
            if(!hull.cast(eye,d,24.f).face)
                throw runtime_error("Hole in Arcade shell");
        }
    cout<<"Closed interior from nine sights, 23040 rays"<<endl;
}

void contacts(Scene world,const fs::path& dst){
    // The supplied counter runs all the way to the bay sides. Model only
    // its contact with the floor. These boxes never enter the art stream.
    for(int i=0;i<3;++i){
        V p=i==1?V{0,0,-3.35f}:V{4.f*(i-1),0,.1f};
        V r=i==1?V{2.48f,.8f,.49f}:V{.49f,.8f,2.48f};
        Surface s;
        for(float k:{-1.f,1.f}) for(float h:{-1.f,1.f}) for(float y:{0.f,1.f}){
            s.pos.push_back(p+r*V{k,y,h});
            s.color.push_back({.25f,.3f,.35f,0});
        }
        for(unsigned b:{0,2,6,4}){
            unsigned e=(b==0?2:b==2?6:b==6?4:0);
            s.idx.insert(s.idx.end(),{b,b+1,e,b+1,e,e+1});
        }
        world.add(s);
    }
    world.build(0,world.faces.size());
    ofstream f(dst/"contacts.raw",ios::binary);
    f.exceptions(ios::failbit|ios::badbit);
    for(int z=0;z<230;++z) for(int x=0;x<256;++x){
        auto ao=world.shade({(x+.5f)*.05f-6.4f,.01f,(z+.5f)*.05f-5.75f},{0,1,0});
        f.put(uint8_t(lroundf(ao[0]*255.f)));
    }
}
}

int main(int argc,char** argv){
    if(argc!=3)return 2;
    fs::path raw=argv[1],dst=argv[2];
    Scene base;
    for(auto key:{"pavement","walls"})
        base.add(Piece(raw/(string(key)+".bin")).metal);
    Scene hull=base;
    hull.build(0,hull.faces.size());
    envelope(hull);
    const vector<string> common={"pavement","walls","piers","return","roses","benches","shifts"};
    for(auto& key:common)
        if(key!="pavement" && key!="walls")base.add(Piece(raw/(key+".bin")).metal);
    contacts(base,dst);
    Scene body=base;
    body.build(0,body.faces.size());
    vector<fs::path> files;
    for(const auto& file:fs::directory_iterator(raw))
        if(file.path().extension()==".bin")files.push_back(file.path());
    sort(files.begin(),files.end());
    for(const auto& file:files){
        Piece p(file);
        string key=file.stem().string();
        if(key!="pavement"){
            inspect(p);
            if(find(common.begin(),common.end(),key)!=common.end()){
                body.illuminate(p.metal);
            }else{
                Scene local=base;
                local.add(p.metal);
                local.build(0,local.faces.size());
                local.illuminate(p.metal);
            }
        }
        p.save(dst);
        cout<<"Fit and lit "<<key<<endl;
    }
    return 0;
}
