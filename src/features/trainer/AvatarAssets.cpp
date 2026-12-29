#include "AvatarAssets.h"
#include "AvatarWearables.h"
#include "../../../sdk/qt/AvatarResource.h"
#include "../../../sdk/qt/AvatarSkin.h"
#include <QBuffer>
#include <QCoreApplication>
#include <QColor>
#include <QCryptographicHash>
#include <QDir>
#include <QDateTime>
#include <QMutex>
#include <QMutexLocker>
#include <QFile>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QtEndian>
#include <cmath>
#include <algorithm>
#include <cstring>

namespace trainer {
QJsonObject AvatarAssets::defaults() {
    return {{"schema",3},{"pack","trainer-avatar-1"},{"hair","swept"},{"eyes","round"},
        {"socksColor","#f4f0df"},{"shoesColor","#699598"},{"headwearColor","#234f43"},
        {"hairColor","#62402c"},{"eyeColor","#98602d"},{"skinColor","#f0c4a5"},{"shirtColor","#ec9e8d"},{"shortsColor","#577c87"},{"top","tank"},{"bottom","base-shorts"},{"socks","none"},{"shoes","sandals"},{"headwear","none"}};
}
// A new pilot gets ordinary, freely re-equippable pieces. Keep defaults()
// as the base layer for old recipes, unequipping and returned workshop goods.
QJsonObject AvatarAssets::starter() {
    auto look=defaults();
    look["top"]="everyday-tee";look["shirtColor"]="#a8c9bc";
    look["bottom"]="denim-breeches";look["shortsColor"]="#536274";
    look["socks"]="ankle-socks";look["shoes"]="canvas-shoes";look["shoesColor"]="#f4eee6";
    return look;
}
QStringList AvatarAssets::keys(){return {"hair","eyes","top","bottom","socks","shoes","headwear","hairColor","eyeColor","skinColor","shirtColor","shortsColor","socksColor","shoesColor","headwearColor"};}
QStringList AvatarAssets::choices(const QString& key) {
    if(key=="top")return {"tank","polo-short-sleeve","polo-sleeveless","everyday-tee","sundress","racing-suit","rose-racing-suit","racing-jacket","rose-racing-jacket","sundress-top","reef-top","reef-suit","aloha-shorts","sunset-shorts"};
    if(key=="bottom")return {"base-shorts","golf-shorts","pleated-skirt","denim-breeches","denim-breeches-womens","racing-trousers","rose-racing-trousers","sundress-skirt","reef-shorts"};
    if(key=="gloves")return {"none","racing-gloves","rose-racing-gloves"};
    if(key=="socks")return {"none","ankle-socks","crew-socks"};
    if(key=="shoes")return {"sandals","golf-shoes-classic","golf-shoes-sport","canvas-shoes","racing-boots","rose-racing-boots"};
    if(key=="headwear")return {"none","golf-cap","golf-visor","racing-helmet","rose-racing-helmet"};
    if(key=="hair")return {"swept","ponytail","crop","bob","buns","waves","braid"};
    if(key=="eyes")return {"round","almond","rogue-base","rogue-feminine",
        "innocent-base","innocent-feminine","sly-base","sly-feminine",
        "calm-base","calm-feminine","sleepy-base","sleepy-feminine",
        "determined-base","determined-feminine"};
    if(key=="hairColor")return {"#302a2d","#62402c","#975743","#d1ab68","#e9dcd0","#a35a69","#64888c"};
    if(key=="eyeColor")return {"#98602d","#779486","#547d9a","#9794ae","#bb8b47","#6b6269"};
    if(key=="skinColor")return {"#f7d8bf","#f0c4a5","#d9ab86","#ba8764","#8c5e43","#614132"};
    if(key=="shirtColor")return {"#ec9e8d","#a8c9bc","#aabddd","#d4b5d6","#f0d58d","#f4eee6","#f4f0df","#234f43","#efa58b"};
    if(key=="shortsColor")return {"#577c87","#aebdd5","#8d799f","#b98e7c","#536274","#e0cba9","#f4f0df","#234f43","#efa58b"};
    if(key=="shoesColor"){auto values=choices("shirtColor");values[0]="#699598";return values;}
    if(key=="socksColor"||key=="headwearColor")return choices("shirtColor");
    return {};
}
QString AvatarAssets::workshopSlot(const QString& sku) {
    const auto pieces=sku.split('.');
    if(pieces.size()!=2 || !QStringList{"traveller","mage","merchant","captain","botanist","polar"}.contains(pieces[0]))return {};
    static const QMap<QString,QString> slotsByPart{{"top","top"},{"bottom","bottom"},{"hat","headwear"},{"boots","shoes"}};
    return slotsByPart.value(pieces[1]);
}
QJsonObject AvatarAssets::withClothes(const QJsonObject& saved,const QJsonObject& person) {
    auto result=normalized(saved);
    if(result.isEmpty())return {};
    for(const auto key:{"hair","eyes","hairColor","eyeColor","skinColor"})result[key]=person[key];
    return result;
}
QString AvatarAssets::gloves(const QJsonObject& a) {
    if(a.contains("gloves"))return a["gloves"].toString();
    if(a["top"]=="racing-suit")return "racing-gloves";
    if(a["top"]=="rose-racing-suit")return "rose-racing-gloves";
    return "none";
}
static void splitSuit(QJsonObject& a) {
    const auto top=a["top"].toString();
    if(!AvatarAssets::onePiece(top))return;
    if(top=="sundress")a["top"]="sundress-top";
    else if(top=="reef-suit")a["top"]="reef-top";
    else if(top=="aloha-shorts"||top=="sunset-shorts")a["top"]="tank";
    else {
        a["gloves"]=AvatarAssets::gloves(a);
        a["top"]=QString(top).replace("-suit","-jacket");
    }
}
QJsonObject AvatarAssets::withGarment(const QJsonObject& input,const QJsonObject& item) {
    auto a=normalized(input);
    const auto sku=item["sku"].toString(), slot=workshopSlot(sku);
    if(a.isEmpty() || slot.isEmpty())return {};
    auto equipment=a["equipment"].toObject();
    equipment[slot]=QJsonObject{{"id",item["id"]},{"colors",item["colors"].toObject()}};
    if(slot=="bottom")splitSuit(a);
    a["schema"]=4;a[slot]=sku;a["equipment"]=equipment;
    return valid(a)?a:QJsonObject{};
}
bool AvatarAssets::onePiece(const QString& id) {
    return id=="aloha-shorts"||id=="sunset-shorts"||id=="reef-suit"||id=="sundress"||id=="racing-suit"||id=="rose-racing-suit";
}
QJsonObject AvatarAssets::equipped(const QJsonObject& input,const QString& key,const QString& value) {
    if(key=="top" && value=="reef-set")
        return equipped(equipped(input,"top","reef-top"),"bottom","reef-shorts");
    auto a=normalized(input);if(a.isEmpty()||!choices(key).contains(value))return {};
    auto equipment=a["equipment"].toObject();
    equipment.remove(key);
    if(equipment.isEmpty()){a.remove("equipment");a["schema"]=3;}
    else a["equipment"]=equipment;
    a[key]=value;
    // A full garment covers the stored bottom; selecting a bottom replaces it.
    if(key=="bottom")splitSuit(a);
    const QMap<QString,QString> roles{{"top","shirtColor"},{"bottom","shortsColor"},{"shoes","shoesColor"},{"headwear","headwearColor"}};
    const auto role=roles.value(key);
    if(!role.isEmpty()) {
        QFile file(packRoot()+"/manifest.json");
        if(file.open(QIODevice::ReadOnly)) {
            const auto entry=QJsonDocument::fromJson(file.readAll()).object()["wearables"].toObject()[value].toObject();
            if(entry["defaultColor"].isString())a[role]=entry["defaultColor"];
            else if(QJsonValue(value)==defaults().value(key))a[role]=defaults()[role];
        }
    }
    return a;
}
bool AvatarAssets::valid(const QJsonObject& a) {
    const bool legacy=a["schema"]==1;
    const bool inventory=a["schema"]==4;
    const bool current=a["schema"]==3 || inventory;
    const auto equipment=a["equipment"].toObject();
    if(inventory){
        if(equipment.isEmpty()||equipment.size()>4)return false;
        static const QRegularExpression uuid("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$");
        for(auto i=equipment.begin();i!=equipment.end();++i){
            const auto item=i.value().toObject();
            if(workshopSlot(a[i.key()].toString())!=i.key() || i.key().isEmpty() || item.size()!=2 ||
               !uuid.match(item["id"].toString()).hasMatch() || !item["colors"].isObject())return false;
            const auto colors=item["colors"].toObject();
            for(auto c=colors.begin();c!=colors.end();++c)
                if(!QStringList{"primary","secondary","trim","accent"}.contains(c.key()) ||
                   !QStringList{"sea-glass","rose-gold","aurora","oxide","saffron","moonstone"}.contains(c.value().toString()))return false;
        }
    }
    const bool glovesOverride=a.contains("gloves");
    if(glovesOverride && (!current || !choices("gloves").contains(a["gloves"].toString())))return false;
    if((!legacy && a["schema"]!=2 && !current) || a["pack"]!="trainer-avatar-1" || a.size()-int(glovesOverride)!=(legacy?9:inventory?18:current?17:14))return false;
    static const QRegularExpression color("^#[0-9a-fA-F]{6}$");
    for(const auto& key:keys()) {
        if(!current && QStringList{"socksColor","shoesColor","headwearColor"}.contains(key))continue;
        if(legacy && QStringList{"top","bottom","socks","shoes","headwear"}.contains(key))continue;
        if(!a[key].isString())return false;
        if(key.endsWith("Color")){if(!color.match(a[key].toString()).hasMatch())return false;}
        else if(!equipment.contains(key) && !choices(key).contains(a[key].toString()))return false;
    }
    return true;
}
QJsonObject AvatarAssets::normalized(const QJsonObject& a) {
    if(!valid(a))return {};
    auto result=defaults();for(auto it=a.begin();it!=a.end();++it)result[it.key()]=it.value();
    if(!a.contains("shoesColor")&&result["shoes"]!="sandals")result["shoesColor"]="#f4f0df";
    result["schema"]=result.contains("equipment")?4:3;return result;
}
QString AvatarAssets::packRoot(){
    const auto override=qEnvironmentVariable("TRAINEROS_AVATAR_PACK");if(!override.isEmpty())return override;
    QStringList candidates{QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)+"/traineros/avatar/packs/trainer-avatar-1",
        QCoreApplication::applicationDirPath()+"/../share/traineros/avatar/packs/trainer-avatar-1"};
    for(const auto& location:QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation))candidates.append(location+"/traineros/avatar/packs/trainer-avatar-1");
#ifdef TRAINER_AVATAR_SOURCE_PACK
    candidates.append(QString::fromUtf8(TRAINER_AVATAR_SOURCE_PACK));
#endif
    for(const auto& path:candidates)if(QFile::exists(path+"/manifest.json"))return QDir::cleanPath(path);
    return candidates.first();
}
bool AvatarAssets::available(){return QFile::exists(packRoot()+"/manifest.json")&&(QFile::exists(packRoot()+"/template.glb.tav")||QFile::exists(packRoot()+"/template.glb"));}
namespace {
QByteArray read(const QString& p,qint64 max=64*1024*1024){return AvatarResource::read(p,max);}
bool write(const QString& p,const QByteArray& b){return AvatarResource::write(p,b);}
void u32(QByteArray& b,quint32 v){char raw[4];qToLittleEndian(v,reinterpret_cast<uchar*>(raw));b.append(raw,4);}
QByteArray glb(QJsonObject g,QByteArray binary){
    while(binary.size()%4)binary.append('\0');
    g["buffers"]=QJsonArray{QJsonObject{{"byteLength",binary.size()}}};
    auto json=QJsonDocument(g).toJson(QJsonDocument::Compact);while(json.size()%4)json.append(' ');
    QByteArray out;u32(out,0x46546c67);u32(out,2);u32(out,28+json.size()+binary.size());u32(out,json.size());u32(out,0x4e4f534a);out+=json;u32(out,binary.size());u32(out,0x004e4942);out+=binary;return out;
}
float linear(float c){return c<=.04045f?c/12.92f:std::pow((c+.055f)/1.055f,2.4f);}
int srgb(float c){c=std::clamp(c,0.f,1.f);return qRound(255*(c<=.0031308f?12.92f*c:1.055f*std::pow(c,1.f/2.4f)-.055f));}
// The default directory contains derived resources. A revision owns both its
// game model and its neutral preview; callers with private caches manage those.
void trimAvatarCache(const QDir& cache,const QString& current) {
    static const QRegularExpression generated("^([0-9a-f]{64})(?:-preview)?\\.tav$");
    struct Entry { QString revision; QStringList paths; QDateTime used; };
    QMap<QString,Entry> entries;
    qint64 bytes=0;
    for(const auto& file:cache.entryInfoList({"*.tav"},QDir::Files|QDir::NoSymLinks)) {
        const auto match=generated.match(file.fileName());
        if(!match.hasMatch())continue;
        const auto revision=match.captured(1);
        auto& entry=entries[revision];
        entry.revision=revision;
        entry.paths.append(file.absoluteFilePath());
        entry.used=std::max(entry.used,file.lastModified());
        bytes+=file.size();
    }
    constexpr qint64 budget=384LL*1024*1024;
    if(bytes<=budget)return;
    auto oldest=entries.values();
    std::sort(oldest.begin(),oldest.end(),[](const Entry& a,const Entry& b){return a.used<b.used;});
    for(const auto& entry:oldest) {
        if(bytes<=budget)break;
        if(entry.revision==current)continue;
        for(const auto& path:entry.paths) {
            const auto size=QFileInfo(path).size();
            if(QFile::remove(path))bytes-=size;
        }
    }
}

}
QJsonObject AvatarAssets::resolve(const QJsonObject& input,const QString& explicitRoot,const QString& explicitCache, AvatarDraft* draft) {
    auto fail=[](const QString& s){return QJsonObject{{"error",s}};};
    const auto a=normalized(input);
    if(a.isEmpty())return fail("invalid_appearance");
    const auto root=explicitRoot.isEmpty()?packRoot():explicitRoot;
    const auto manifestBytes=read(root+"/manifest.json",65536);
    auto m=QJsonDocument::fromJson(manifestBytes).object();
    if(m["schema"]!=1 || m["pack"]!=a["pack"])return fail("avatar_pack_unavailable");
    if(draft) {
        if(explicitCache.isEmpty())return fail("avatar_cache_unavailable");
        const auto identity=QCryptographicHash::hash(manifestBytes,QCryptographicHash::Sha256);
        if(draft->manifestHash!=identity) {
            *draft={};
            draft->manifestHash=identity;
        }
    }
    const auto variant=draft?"pilot-fitting-v1":"wardrobe-compact-preview-v7";
    auto revision=QString::fromLatin1(QCryptographicHash::hash(manifestBytes+variant+AvatarSkin::revision()+QJsonDocument(a).toJson(QJsonDocument::Compact),QCryptographicHash::Sha256).toHex());
    const auto cache=explicitCache.isEmpty()?QStandardPaths::writableLocation(QStandardPaths::CacheLocation)+"/avatars":explicitCache;
    if(!QDir().mkpath(cache))return fail("avatar_cache_unavailable");
    const auto path=QDir(cache).absoluteFilePath(revision+".tav"),preview=QDir(cache).absoluteFilePath(revision+"-preview.tav");
    static QMutex sharedCacheMutex;
    QMutexLocker lock(explicitCache.isEmpty()?&sharedCacheMutex:nullptr);
    QByteArray digest;
    {
        const auto model=read(path);
        if(!model.isEmpty())digest=QCryptographicHash::hash(model,QCryptographicHash::Sha256);
    }
    if(digest.isEmpty()||(!draft && read(preview).isEmpty())) {
        const auto data=draft && !draft->source.isEmpty()?draft->source:read(root+"/template.glb");
        if(data.size()<28||qFromLittleEndian<quint32>(data.constData())!=0x46546c67)return fail("invalid_avatar_pack");
        const auto size=qFromLittleEndian<quint32>(data.constData()+12);
        if(size>quint32(data.size()-28))return fail("invalid_avatar_pack");
        if(draft)draft->source=data;
        auto g=QJsonDocument::fromJson(data.mid(20,size)).object();auto binary=data.mid(28+size);
        if(a["eyes"]=="almond")for(const auto& entry:m["almondPatches"].toArray()) {
            const auto p=entry.toObject();const auto bytes=read(root+"/"+p["file"].toString());
            const int offset=p["offset"].toInt(-1),length=p["length"].toInt(-1);
            if(offset<0||length!=bytes.size()||offset>binary.size()-length)return fail("invalid_avatar_patch");
            binary.replace(offset,length,bytes);
        }
        const auto eyeNodes=m["eyeNodes"].toObject();
        const auto eyeStyle=a["eyes"].toString();
        const bool modularEyes=eyeNodes.contains(eyeStyle);
        if(eyeStyle!="round" && eyeStyle!="almond" && !modularEyes)return fail("avatar_pack_mismatch");
        const auto textureStyle=modularEyes?QStringLiteral("round"):eyeStyle;
        auto paintImage=[&](const QString& file,const QString& maskFile,int imageIndex)->bool {
            // A haircut or garment change preserves both palette layers.
            // Cache only the latest palette of each image.
            const auto key=file+"/"+maskFile;
            const auto colors=a["skinColor"].toString()+a["shortsColor"].toString()+a["eyeColor"].toString();
            const auto cached=draft?draft->textures.value(key):AvatarDraft::Texture{};
            QByteArray image=cached.colors==colors?cached.bytes:QByteArray{};
            if(image.isEmpty()) {
                QImage face(root+"/"+file),mask(root+"/"+maskFile);
                if(face.isNull()||mask.size()!=face.size()||face.width()>4096||face.height()>4096)return false;
                // The fitting viewport is 526 x 504. The live game always gets
                // the full textures, animations, corrective shapes and expressions.
                if(draft && face.width()>1024) {
                    face=face.scaledToWidth(1024,Qt::SmoothTransformation);
                    mask=mask.scaledToWidth(1024,Qt::SmoothTransformation);
                }
                face=face.convertToFormat(QImage::Format_RGB32);mask=mask.convertToFormat(QImage::Format_RGB32);
                const QColor skin(a["skinColor"].toString()),shorts(a["shortsColor"].toString()),eye(a["eyeColor"].toString());
                const float skinBase[]={.87137f,.55201f,.37626f};float tones[3][3];
                int k=0;for(const auto& c:{skin,shorts,eye}){tones[k][0]=linear(c.redF());tones[k][1]=linear(c.greenF());tones[k++][2]=linear(c.blueF());}
                float lut[256];for(int i=0;i<256;++i)lut[i]=linear(i/255.f);
                for(int y=0;y<face.height();++y){auto* pixels=reinterpret_cast<QRgb*>(face.scanLine(y));const auto* masks=reinterpret_cast<const QRgb*>(mask.constScanLine(y));
                    for(int x=0;x<face.width();++x){if(draft && !(masks[x]&0xffffff))continue;float c[]={lut[qRed(pixels[x])],lut[qGreen(pixels[x])],lut[qBlue(pixels[x])]};const float weight[]={qRed(masks[x])/255.f,qGreen(masks[x])/255.f,qBlue(masks[x])/255.f};
                        const float lum=c[0]*.2126f+c[1]*.7152f+c[2]*.0722f;int result[3];
                        for(int ch=0;ch<3;++ch){float v=c[ch]*(1-weight[0])+c[ch]*tones[0][ch]/skinBase[ch]*weight[0];v=v*(1-weight[1])+tones[1][ch]*std::clamp(lum/.20f,.35f,1.30f)*weight[1];v=v*(1-weight[2])+tones[2][ch]*std::clamp(lum/.10f,.18f,1.65f)*weight[2];result[ch]=srgb(v);}
                        pixels[x]=qRgb(result[0],result[1],result[2]);
                    }
                }
                QBuffer buffer(&image);buffer.open(QIODevice::WriteOnly);if(!face.save(&buffer,"PNG"))return false;
                if(draft)draft->textures.insert(key,{colors,image});
            }
            while(binary.size()%4)binary.append('\0');
            auto views=g["bufferViews"].toArray();const int view=views.size();views.append(QJsonObject{{"buffer",0},{"byteOffset",binary.size()},{"byteLength",image.size()}});binary+=image;g["bufferViews"]=views;
            auto images=g["images"].toArray();if(imageIndex<0||imageIndex>=images.size())return false;
            auto im=images[imageIndex].toObject();im["bufferView"]=view;images[imageIndex]=im;g["images"]=images;
            return true;
        };
        if(!paintImage("face-"+textureStyle+".png","mask-"+textureStyle+".png",m["bodyImage"].toInt()))return fail("invalid_avatar_texture");
        if(modularEyes)for(const auto& entry:m["extraPaletteImages"].toArray()){
            const auto p=entry.toObject();
            if(!paintImage(p["file"].toString(),p["mask"].toString(),p["image"].toInt(-1)))return fail("invalid_avatar_texture");
        }
        // The prepared eye surface carries the original skin shading in COLOR_0.
        // Recolour it with the same linear-space ratio as the body texture.
        if(modularEyes)for(const auto& entry:m["vertexPalette"].toArray()){
            const auto p=entry.toObject();const auto accessors=g["accessors"].toArray();
            const int index=p["accessor"].toInt(-1);if(index<0||index>=accessors.size())return fail("invalid_avatar_palette");
            const auto acc=accessors[index].toObject();const auto views=g["bufferViews"].toArray();
            const int vi=acc["bufferView"].toInt(-1);if(vi<0||vi>=views.size()||acc["componentType"]!=5126||acc.contains("sparse"))return fail("invalid_avatar_palette");
            const auto v=views[vi].toObject();const int components=acc["type"]=="VEC4"?4:acc["type"]=="VEC3"?3:0;
            const qint64 offset=qint64(v["byteOffset"].toInt())+acc["byteOffset"].toInt();
            const int count=acc["count"].toInt(),stride=v["byteStride"].toInt(components*4);
            const auto base=p["base"].toArray();const QColor colour(a[p["role"].toString()].toString());
            if(!components||count<1||stride<components*4||offset<0||offset+qint64(count-1)*stride+components*4>binary.size()||base.size()!=3)return fail("invalid_avatar_palette");
            const float tones[]={linear(colour.redF()),linear(colour.greenF()),linear(colour.blueF())};
            for(int i=0;i<count;++i)for(int ch=0;ch<3;++ch){
                char* dest=binary.data()+offset+qint64(i)*stride+ch*4;
                const auto bits=qFromLittleEndian<quint32>(dest);float value;std::memcpy(&value,&bits,4);
                const double denominator=base[ch].toDouble();if(denominator<=0)return fail("invalid_avatar_palette");
                value=std::clamp(float(value*tones[ch]/denominator),0.f,1.f);
                quint32 result;std::memcpy(&result,&value,4);qToLittleEndian(result,dest);
            }
        }
        auto materials=g["materials"].toArray();auto roles=m["materialRoles"].toObject();
        if(a["shoes"]=="sandals"&&a["shoesColor"]!=defaults()["shoesColor"])
            for(int i=0;i<materials.size();++i)if(materials[i].toObject()["name"]=="SandalStrap")roles[QString::number(i)]="shoesColor";
        for(auto i=roles.begin();i!=roles.end();++i){const int index=i.key().toInt();auto mat=materials[index].toObject();auto pbr=mat["pbrMetallicRoughness"].toObject();QColor c(a[i.value().toString()].toString());pbr["baseColorFactor"]=QJsonArray{linear(c.redF()),linear(c.greenF()),linear(c.blueF()),1};mat["pbrMetallicRoughness"]=pbr;materials[index]=mat;}
        // Keep facial lines readable on darker skin, including light-haired looks.
        // Scale in linear colour space; hue, alpha and the approved geometry stay intact.
        auto luminance=[](const QColor& c){return .2126f*linear(c.redF())+.7152f*linear(c.greenF())+.0722f*linear(c.blueF());};
        const float faceContrast=std::clamp(std::sqrt(luminance(QColor(a["skinColor"].toString()))/luminance(QColor("#f7d8bf"))),.12f,1.f);
        for(int i=0;i<materials.size();++i){
            auto mat=materials[i].toObject();const auto name=mat["name"].toString();
            if(name!="Warm brown eyebrow"&&name!="Soft warm eyelid"&&name!="Mouth Contour")continue;
            auto pbr=mat["pbrMetallicRoughness"].toObject();auto colour=pbr["baseColorFactor"].toArray();
            if(colour.size()!=4)return fail("invalid_avatar_face_material");
            for(int ch=0;ch<3;++ch)colour[ch]=colour[ch].toDouble()*faceContrast;
            pbr["baseColorFactor"]=colour;mat["pbrMetallicRoughness"]=pbr;materials[i]=mat;
        }
        g["materials"]=materials;
        auto scenes=g["scenes"].toArray();int scene=g["scene"].toInt();auto sc=scenes[scene].toObject();QJsonArray roots;const auto hairs=m["hairNodes"].toObject();
        if(!hairs.contains(a["hair"].toString()))return fail("avatar_pack_mismatch");
        auto nodes=g["nodes"].toArray();
        if(!eyeNodes.isEmpty()){
            const auto bodyMeshes=m["eyeBodyMeshes"].toObject();
            const int body=m["bodyNode"].toInt(-1),mesh=bodyMeshes.contains(eyeStyle)
                ?bodyMeshes[eyeStyle].toInt(-1):m[modularEyes?"preparedBodyMesh":"legacyBodyMesh"].toInt(-1);
            if(body<0||body>=nodes.size()||mesh<0||mesh>=g["meshes"].toArray().size())return fail("invalid_avatar_pack");
            auto node=nodes[body].toObject();node["mesh"]=mesh;nodes[body]=node;
            for(auto it=eyeNodes.begin();it!=eyeNodes.end();++it)if(it.key()!=eyeStyle)
                for(const auto& id:it.value().toArray()){
                    const int index=id.toInt(-1);if(index<0||index>=nodes.size())return fail("invalid_avatar_pack");
                    auto hidden=nodes[index].toObject();hidden.remove("mesh");hidden.remove("skin");nodes[index]=hidden;
                }
        }
        for(auto i=hairs.begin();i!=hairs.end();++i)if(i.key()!=a["hair"].toString()){
            auto node=nodes[i.value().toInt()].toObject();node.remove("mesh");node.remove("skin");nodes[i.value().toInt()]=node;
        }
        g["nodes"]=nodes;
        for(const auto& n:sc["nodes"].toArray()){bool keep=true;for(auto i=hairs.begin();i!=hairs.end();++i)if(n==i.value()&&i.key()!=a["hair"].toString())keep=false;if(keep)roots.append(n);}sc["nodes"]=roots;scenes[scene]=sc;g["scenes"]=scenes;
        if(!applyAvatarWearables(g,binary,m,a,root))return fail("invalid_avatar_wearable");
        if(!compactAvatar(g,binary))return fail("invalid_avatar_buffer");
        if(m["rig"]=="trainer-humanoid-54-v1" && !AvatarSkin::apply(g,binary))
            return fail("invalid_avatar_skin");
        if(!draft) {
            const auto model=glb(g,binary);
            if(model.size()>64*1024*1024)return fail("avatar_too_large");
            if(!write(path,model))return fail("avatar_cache_write_failed");
            digest=QCryptographicHash::hash(model,QCryptographicHash::Sha256);
        }
        // Qt profile preview needs the neutral surface only; full game GLB retains all clips.
        g.remove("animations");auto meshes=g["meshes"].toArray();for(int i=0;i<meshes.size();++i){auto mesh=meshes[i].toObject();mesh.remove("weights");auto ps=mesh["primitives"].toArray();for(int j=0;j<ps.size();++j){auto p=ps[j].toObject();p.remove("targets");ps[j]=p;}mesh["primitives"]=ps;meshes[i]=mesh;}g["meshes"]=meshes;
        if(!compactAvatar(g,binary))return fail("invalid_avatar_buffer");
        g.remove("animations");
        const auto neutral=glb(g,binary);
        if(!write(draft?path:preview,neutral))return fail("avatar_cache_write_failed");
        if(draft)digest=QCryptographicHash::hash(neutral,QCryptographicHash::Sha256);
    }
    if(explicitCache.isEmpty()) {
        QFile model(path);
        if(model.open(QIODevice::ReadOnly))model.setFileTime(QDateTime::currentDateTimeUtc(),QFileDevice::FileModificationTime);
        trimAvatarCache(QDir(cache),revision);
        // Only disposable, host-generated cache entries. Never touch source/user packs.
        static const QRegularExpression legacy("^[0-9a-f]{64}(-preview)?\\.glb$");
        for(const auto& file:QDir(cache).entryInfoList({"*.glb"},QDir::Files))
            if(!file.isSymLink()&&legacy.match(file.fileName()).hasMatch())QFile::remove(file.absoluteFilePath());
    }
    if(draft) {
        // Preview descriptors are never accepted as live recipes.
        return {{"schema",1},{"format","tav1"},{"revision",revision},{"rig",m["rig"]},
                {"glb",path},{"sha256",QString::fromLatin1(digest.toHex())}};
    }
    const QJsonObject recipe{{"schema",1},{"packRevision",QString::fromLatin1(QCryptographicHash::hash(manifestBytes,QCryptographicHash::Sha256).toHex())},{"appearance",a}};
    return {{"schema",1},{"format","tav1"},{"recipe",recipe},{"pack",m["pack"]},{"revision",revision},{"appearance",a},{"glb",path},{"preview",preview},
        {"sha256",QString::fromLatin1(digest.toHex())},{"rig",m["rig"]},{"units","metres"},{"forward","+Z"},{"eyeHeight",m["eyeHeight"]},{"actions",m["actions"]}};
}
QJsonObject AvatarAssets::resolveRecipe(const QJsonObject& recipe,const QString& cache) {
    if(recipe.size()!=3||recipe["schema"]!=1||!valid(recipe["appearance"].toObject()))
        return {{"error","invalid_avatar_recipe"}};
    const auto manifest=read(packRoot()+"/manifest.json",65536);
    const auto revision=QString::fromLatin1(QCryptographicHash::hash(manifest,QCryptographicHash::Sha256).toHex());
    if(manifest.isEmpty()||recipe["packRevision"]!=revision)return {{"error","avatar_pack_mismatch"}};
    return resolve(recipe["appearance"].toObject(),{},cache);
}
}
