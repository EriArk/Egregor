// SPDX-License-Identifier: GPL-3.0-or-later
// Small single-threaded bake for the Pier 03 / Lantern forge streams.
// The portable toolchain has no Embree dependency. Bake the pressure vessel
// once, then trace each detachable roof and its fittings against the vessel.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

namespace fs = std::filesystem;
using namespace std;
using U = uint32_t;
using UV = array<float,2>;
using Tint = array<float,4>;
constexpr U GLASS=9, LIGHT=4, LIT=11;
struct V {
    float x=0, y=0, z=0;
    V operator+(V b) const {return {x+b.x,y+b.y,z+b.z};}
    V operator-(V b) const {return {x-b.x,y-b.y,z-b.z};}
    V operator*(float k) const {return {x*k,y*k,z*k};}
    V operator*(V b) const {return {x*b.x,y*b.y,z*b.z};}
    float operator[](int i) const {return i==0 ? x : (i==1 ? y:z);}
};
float dot(V a,V b) {return a.x*b.x+a.y*b.y+a.z*b.z;}
V cross(V a,V b) {return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
V unit(V p) {return p*(1.f/sqrtf(max(1.e-13f,dot(p,p))));}
V low(V a,V b) {return {min(a.x,b.x),min(a.y,b.y),min(a.z,b.z)};}
V high(V a,V b) {return {max(a.x,b.x),max(a.y,b.y),max(a.z,b.z)};}
U word(ifstream& f){U i;f.read(reinterpret_cast<char*>(&i),4);return i;}
template<class T> void write(ofstream& f,const vector<T>& v){
    f.write(reinterpret_cast<const char*>(v.data()),sizeof(T)*v.size());
}
void word(ofstream& f,U i){f.write(reinterpret_cast<char*>(&i),4);}

struct Surface {
    vector<V> pos,normal;
    vector<UV> uv,energy;
    vector<Tint> color;
    vector<U> idx;
    void load(ifstream& f,U finish){
        U n=word(f), k=word(f), base=pos.size();
        if(n>3000000 || !n || k>12000000 || !k || k%3)throw runtime_error("bad surface");
        auto add=[&](auto& target,U count){
            auto begin=target.size();
            target.resize(begin+count);
            f.read(reinterpret_cast<char*>(target.data()+begin),sizeof(target[0])*count);
        };
        add(pos,n);add(normal,n);add(uv,n);add(color,n);add(idx,k);
        for(U i=idx.size()-k;i<idx.size();i++) {
            if(idx[i]>=n)throw runtime_error("bad index");
            idx[i]+=base;
        }
        for(U i=base;i<pos.size();i++)color[i][3]=finish/255.f;
        energy.resize(pos.size(),{1.f,0.f});
    }
    void put(ofstream& f,U mat) const {
        if(idx.empty())return;
        word(f,mat);word(f,pos.size());word(f,idx.size());
        write(f,pos);write(f,normal);write(f,uv);write(f,color);write(f,energy);write(f,idx);
    }
};
struct Piece {
    fs::path name;
    Surface metal,glass;
    explicit Piece(const fs::path& path):name(path.filename()){
        ifstream in(path,ios::binary);
        in.exceptions(ios::failbit|ios::badbit);
        if(word(in)!=0x334b4344)throw runtime_error("expected forge mesh");
        U count=word(in);
        for(U i=0;i<count;i++){
            U mat=word(in);
            (mat==GLASS?glass:metal).load(in,mat);
        }
    }
    void save(const fs::path& dst) const {
        fs::create_directories(dst);
        ofstream out(dst/name,ios::binary);
        out.exceptions(ios::failbit|ios::badbit);
        word(out,0x4c414e54);word(out,U(!metal.idx.empty())+U(!glass.idx.empty()));
        metal.put(out,0);glass.put(out,GLASS);
    }
};
struct Tri {
    V p,u,v,mid,ink;
    float lum;
};
struct Box {
    V lo{1e6,1e6,1e6},hi{-1e6,-1e6,-1e6};
    U start=0,end=0,left=0,right=0;
};
struct Hit {float distance; const Tri* face=nullptr;};
struct Scene {
    vector<Tri> faces;
    vector<Box> boxes;
    void add(const Surface& s) {
        for(U i=0;i<s.idx.size();i+=3){
            U k=s.idx[i];
            V a=s.pos[k],b=s.pos[s.idx[i+1]],c=s.pos[s.idx[i+2]];
            Tint t=s.color[k];
            U m=lroundf(t[3]*255);
            faces.push_back({a,b-a,c-a,(a+b+c)*(1.f/3.f),{t[0],t[1],t[2]},
                             m==LIGHT?1.f:(m==LIT?.36f:0.f)});
        }
    }
    U build(U start,U end) {
        Box b;
        for(U i=start;i<end;i++) {
            const auto& f=faces[i];
            b.lo=low(b.lo,low(f.p,low(f.p+f.u,f.p+f.v)));
            b.hi=high(b.hi,high(f.p,high(f.p+f.u,f.p+f.v)));
        }
        U id=boxes.size();
        boxes.push_back(b);
        if(end-start>6) {
            V d=b.hi-b.lo;
            int axis=d.x>d.y?0:1;
            if(d.z>d[axis])axis=2;
            U m=(start+end)/2;
            nth_element(faces.begin()+start,faces.begin()+m,faces.begin()+end,
                [axis](const Tri& a,const Tri& b){return a.mid[axis]<b.mid[axis];});
            boxes[id].left=build(start,m);
            boxes[id].right=build(m,end);
        } else {boxes[id].start=start;boxes[id].end=end;}
        return id;
    }
    Hit cast(V p,V d,float range) const {
        auto inv=[](float k){return abs(k)<1.e-8f?1.e12f:1.f/k;};
        V r{inv(d.x),inv(d.y),inv(d.z)};
        Hit h{range};
        U stack[48]={0},n=1;
        while(n){
            const auto& b=boxes[stack[--n]];
            V a=(b.lo-p)*r, c=(b.hi-p)*r;
            V u=low(a,c),v=high(a,c);
            if(max({.0005f,u.x,u.y,u.z})>min({h.distance,v.x,v.y,v.z}))continue;
            if(b.right) {stack[n++]=b.left;stack[n++]=b.right;continue;}
            for(U i=b.start;i<b.end;i++) {
                const Tri& t=faces[i];
                V q=cross(d,t.v),s=p-t.p;
                float det=dot(t.u,q);
                if(abs(det)<1.e-11f)continue;
                float x=dot(s,q)/det;
                if(x<0.f || x>1.f)continue;
                V w=cross(s,t.u);
                float y=dot(d,w)/det;
                if(y<0.f || x+y>1.f)continue;
                float length=dot(t.v,w)/det;
                if(length>.0005f && length<h.distance)h={length,&t};
            }
        }
        return h;
    }
    UV shade(V p,V n) const {
        V s=unit(cross(n,abs(n.y)>.8f?V{1,0,0}:V{0,1,0})),t=cross(s,n);
        float shadow=0,glow=0;
        constexpr int samples=14;
        for(int i=0;i<samples;i++){
            float k=(i+.5f)/samples,a=i*2.39996323f;
            auto h=cast(p+n*.004f,(s*cosf(a)+t*sinf(a))*sqrtf(k)+n*sqrtf(1.f-k),1.45f);
            if(!h.face)continue;
            float w=(1.f-h.distance/1.45f)/(1.f+4.f*h.distance);
            shadow+=w*(1.f-h.face->lum);
            glow+=w*h.face->lum;
        }
        return {max(.14f,1.f-shadow/samples),min(1.f,glow/samples)};
    }
    void illuminate(Surface& s) const {
        for(U i=0;i<s.pos.size();i++){
            U m=lroundf(s.color[i][3]*255);
            if(m!=LIGHT && m!=LIT)s.energy[i]=shade(s.pos[i],unit(s.normal[i]));
        }
    }
    void maps(const fs::path& dst,bool quay=false) const {
        auto pixel=[](float x){return uint8_t(lroundf(clamp(x,0.f,1.f)*255.f));};
        ofstream deck(dst/"contacts.raw",ios::binary), probes(dst/"radiance.raw",ios::binary);
        probes.exceptions(ios::failbit|ios::badbit);
        deck.exceptions(ios::failbit|ios::badbit);
        const V origin=quay?V{12,.029f,-5.6f}:V{-5,.029f,8};
        for(int y=0;y<(quay?448:640);y++)for(int x=0;x<320;x++){
            auto val=shade(origin+V{(x+.5f)/32,0,(y+.5f)/32},{0,1,0});
            deck.put(pixel(val[0]));
            deck.put(pixel(val[1]));
        }
        using Row=array<V,4>;
        const Row ship{V{0,1.47f,1.7f},V{0,1.2f,11.17f},V{0,1.25f,16.85f},V{0,1.12f,23.25f}};
        const Row passenger{V{0,1.47f,0},V{14.91f,1.19f,1.4f},V{18.99f,1.29f,1.4f},V{18.2f,1.12f,5.01f}};
        const auto& cameras=quay?passenger:ship;
        for(auto at:cameras)for(int y=0;y<128;y++)for(int x=0;x<256;x++){
            float a=((x+.5f)/256-.5f)*6.28318531f,b=((y+.5f)/128-.5f)*3.14159265f;
            auto h=cast(at,{cosf(a)*cosf(b),sinf(b),sinf(a)*cosf(b)},52.f);
            V col{.022f,.034f,.072f};
            if(h.face){
                const auto& f=*h.face;
                col=f.ink*f.ink*(f.lum>0?f.lum*5.f:.22f);
            }
            for(int i=0;i<3;i++)probes.put(pixel(sqrtf(col[i]*.2f)));
        }
    }
};
int main(int argc,char** argv) {
    if(argc!=3)return 2;
    fs::path src=argv[1],dst=argv[2];
    Scene base;
    for(auto key:{"common","prism","cinder","sounding","cruise","distant","quay"}){
        const bool quay=string(key)=="quay", distant=string(key)=="distant" || string(key)=="cruise";
        Scene world=(quay || distant)?Scene{}:base;
        vector<Piece> parts;
        vector<fs::path> paths;
        for(const auto& file:fs::directory_iterator(src/key))
            if(file.path().extension()==".bin")paths.push_back(file.path());
        sort(paths.begin(),paths.end());
        for(const auto& path:paths){
            auto& part=parts.emplace_back(path);
            if(!distant)world.add(part.metal);
        }
        if(string(key)=="common")base=world;
        if(!distant)world.build(0,world.faces.size());
        for(auto& part:parts){
            if(!distant)world.illuminate(part.metal);
            part.save(dst/key);
            cout<<"Lit "<<key<<"/"<<part.name<<endl;
        }
        if(string(key)=="common")world.maps(dst);
        if(quay)world.maps(dst/key,true);
    }
    return 0; // Also included as a named helper by the workshop tracers.
}
