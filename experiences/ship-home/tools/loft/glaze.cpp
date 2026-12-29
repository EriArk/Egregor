// SPDX-License-Identifier: GPL-3.0-or-later
// The same single-threaded AO and warm spill tracer used on the actual
// transfer deck. Exclude moving assemblies when sampling the fixed floor.
// Like Copper Drive, import only the tracer. Renaming the unused original
// main removes C++'s implicit return, so guard that inclusion in isolation.
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wreturn-type"
#define main anchorage_main
#include "../anchorages/light.cpp"
#undef main
#pragma GCC diagnostic pop

void closed(const Scene& shell) {
    int count=0;
    for(int i=0;i<9;++i) for(int j=0;j<40;++j) for(int k=0;k<64;++k){
        float a=(k+.5f)*6.2831853f/64.f,b=(j+.5f)*3.14159265f/40.f;
        V eye={3.41f*(i%3-1),1.32f+.36f*(i%2),1.18f+2.37f*(i/3)};
        V d={cosf(a)*sinf(b),cosf(b),sinf(a)*sinf(b)};
        if(shell.cast(eye,d,24.f).face)continue;
        V pane=eye-d*(eye.z/d.z);
        if(d.z>0 || abs(pane.x)>3.811f || pane.y<.573f || pane.y>3.902f)
            throw runtime_error("Unsealed gallery");
        count++;
    }
    cout<<"Loft envelope: 23040 rays, "<<count<<" through port only\n";
}

void deck(const Scene& scene,const fs::path& dst) {
    ofstream f(dst/"shade.raw",ios::binary);
    f.exceptions(ios::failbit|ios::badbit);
    for(int z=0;z<144;++z) for(int x=0;x<208;++x){
        UV ao=scene.shade({(x+.5f)*10.f/208.f-5.f,.015f,(z+.5f)*7.f/144.f},{0,1,0});
        f.put(uint8_t(lroundf(ao[0]*255.f)));
    }
}

int main(int argc,char** argv) {
    if(argc<3)return 2;
    vector<string> selected(argv+3,argv+argc);
    auto wanted=[&](const string& name){
        return selected.empty() || find(selected.begin(),selected.end(),name)!=selected.end();
    };
    fs::path raw=argv[1],dst=argv[2];
    vector<fs::path> files;
    for(const auto& f:fs::directory_iterator(raw))
        if(f.path().extension()==".bin")files.push_back(f.path());
    sort(files.begin(),files.end());
    Scene base;
    for(auto key:{"deck","hull"})base.add(Piece(raw/(string(key)+".bin")).metal);
    Scene check=base;
    check.build(0,check.faces.size());
    closed(check);
    const vector<string> shared={"deck","hull","bracket","sill","west","east","overhead",
                                 "lift","aft","gimbal"};
    bool all=true;
    for(auto key:shared){
        if(key=="deck" || key=="hull")continue;
        auto file=raw/(key+".bin");
        if(fs::exists(file))base.add(Piece(file).metal);
        else all=false;
    }
    Scene world=base;
    world.build(0,world.faces.size());
    if(all && wanted("deck"))deck(world,dst);
    for(const auto& file:files){
        string name=file.stem().string();
        if(!wanted(name))continue;
        Piece piece(file);
        if(name!="laminate" && name!="relief" && name!="deck"){
            if(find(shared.begin(),shared.end(),name)!=shared.end()){
                world.illuminate(piece.metal);
            }else{
                Scene local=base;
                local.add(piece.metal);
                local.build(0,local.faces.size());
                local.illuminate(piece.metal);
            }
        }
        piece.save(dst);
    }
    return 0;
}
