// SPDX-License-Identifier: GPL-3.0-or-later
// Soft contact from a 32-direction sky. Orthographic depth only, one thread.
// Input is the private, little-endian, one-surface stream written by rib.py.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
struct V {
    float x,y,z;
    V operator-(V b) const {return {x-b.x,y-b.y,z-b.z};}
    V operator*(float k) const {return {x*k,y*k,z*k};}
};
float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
V cross(V a,V b){return {a.y*b.z-b.y*a.z,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
V unit(V a){return a*(1.0f/std::sqrt(dot(a,a)));}
struct RGBA {float r,g,b,tag;};
struct Mesh {
    std::vector<V> p,n;
    std::vector<uint32_t> indices;
    std::vector<RGBA> paint;
    std::streampos ink;
    explicit Mesh(std::fstream &s) {
        uint32_t h[5]{};
        s.read(reinterpret_cast<char*>(h),sizeof h);
        if (h[0]!=0x334b4344 || h[1]!=1 || h[2] || !h[3] || h[3]>65535 ||
            h[4]>800000 || h[4]%3) throw std::runtime_error("Invalid casting");
        p.resize(h[3]); n.resize(h[3]); paint.resize(h[3]); indices.resize(h[4]);
        s.read(reinterpret_cast<char*>(p.data()),12*p.size());
        s.read(reinterpret_cast<char*>(n.data()),12*n.size());
        s.seekg(p.size()*8,std::ios::cur);
        ink=s.tellg();
        s.read(reinterpret_cast<char*>(paint.data()),16*paint.size());
        s.read(reinterpret_cast<char*>(indices.data()),4*indices.size());
        if (!s) throw std::runtime_error("Short casting");
        for (auto i: indices) if(i>=p.size()) throw std::runtime_error("Face index");
    }
    int tag(size_t i)const{return int(paint[i].tag*255.f+.5f);}
};

constexpr int dim=416;
constexpr int directions=32;
struct LightField {
    std::vector<float> depth;
    std::vector<V> proj;
    explicit LightField(size_t n):depth(dim*dim),proj(n){}
    void face(V a,V b,V c) {
        V u=b-a,v=c-a;
        float det=u.x*v.y-u.y*v.x;
        if(std::abs(det)<.01f) return;
        float div=1/det;
        int x0=std::max(0,int(std::min({a.x,b.x,c.x})));
        int y0=std::max(0,int(std::min({a.y,b.y,c.y})));
        int x1=std::min(dim-1,int(std::max({a.x,b.x,c.x})));
        int y1=std::min(dim-1,int(std::max({a.y,b.y,c.y})));
        for(int y=y0;y<=y1;++y) {
            float dy=y+.5f-a.y;
            for(int x=x0;x<=x1;++x) {
                float dx=x+.5f-a.x;
                float s=(dx*v.y-dy*v.x)*div,t=(dy*u.x-dx*u.y)*div;
                if(s<0 || t<0 || s+t>1) continue;
                float &z=depth[y*dim+x];
                z=std::max(z,a.z+s*u.z+t*v.z);
            }
        }
    }
    float draw(const Mesh &m,V d) {
        std::fill(depth.begin(),depth.end(),-100.f);
        V x=unit(cross(d,{0,1,0})), y=cross(d,x);
        float loX=100,loY=100,hiX=-100,hiY=-100;
        for(size_t i=0;i<proj.size();++i) {
            auto a=m.p[i];
            proj[i]={dot(a,x),dot(a,y),dot(a,d)};
            loX=std::min(loX,proj[i].x); hiX=std::max(hiX,proj[i].x);
            loY=std::min(loY,proj[i].y); hiY=std::max(hiY,proj[i].y);
        }
        float k=(dim-5)/std::max(hiX-loX,hiY-loY);
        for(auto &p:proj){p.x=2+(p.x-loX)*k;p.y=2+(p.y-loY)*k;}
        for(size_t i=0;i<m.indices.size();i+=3) {
            auto a=m.indices[i];
            int group=m.tag(a)/16;
            // Open pressure lock. The folding boards may be anywhere on
            // their arc when the pilot walks up to the observation glass.
            if(group>=1 && group<=3) continue;
            face(proj[a],proj[m.indices[i+1]],proj[m.indices[i+2]]);
        }
        return 1/k;
    }
};
void bake(const std::string &file) {
    if(file.find("_glass.bin")!=std::string::npos) return;
    std::fstream s(file,std::ios::in|std::ios::out|std::ios::binary);
    Mesh m(s);
    LightField field(m.p.size());
    std::vector<float> sky(m.p.size()), occluded(m.p.size());
    for(int j=0;j<directions;++j) {
        float y=1-(j+.5f)*2/directions,xz=std::sqrt(1-y*y),a=j*2.3999632f;
        V d={std::cos(a)*xz,y,std::sin(a)*xz};
        float delta=field.draw(m,d);
        for(size_t i=0;i<m.p.size();++i) {
            float cosine=dot(m.n[i],d);
            if(cosine<.1f) continue;
            float weight=(.84f+.16f*y)*cosine;
            sky[i]+=weight;
            V p=field.proj[i];
            float dist=field.depth[int(p.y)*dim+int(p.x)]-p.z;
            float bias=.002f+.681f*delta/cosine;
            occluded[i]+=weight*std::clamp((dist-bias)*58.f,0.f,1.f);
        }
    }
    for(size_t i=0;i<m.p.size();++i) {
        int paint=m.tag(i)%16;
        if((paint>=6 && paint<=10) || paint==14) continue;
        float factor=1-.55f*occluded[i]/std::max(.001f,sky[i]);
        auto &t=m.paint[i];
        t.r*=factor;t.g*=factor;t.b*=factor+.048f*(1-factor);
    }
    s.seekp(m.ink);
    s.write(reinterpret_cast<const char*>(m.paint.data()),16*m.p.size());
    if(!s) throw std::runtime_error("Could not save shaded colours");
}
}
int main(int argc,char **argv) {
    for(int i=1;i<argc;++i) bake(argv[i]);
    std::cout<<"Contact shade complete. "<<directions<<" directions per casting.\n";
}
