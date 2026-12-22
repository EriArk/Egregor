// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
// Optional Linux child. No UI, SDK session, account, audio devices or
// external services. Only the game can play the PCM returned on stdout.
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLibrary>
#include <QtEndian>
#include <algorithm>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <functional>
#include <memory>
#include <sys/prctl.h>
#include <unistd.h>

namespace Egregore::LocalSpeech {
constexpr int maxBytes=2*1024*1024;
struct Audio {
    int rate=0;
    QByteArray samples;
    bool valid() const {
        return rate>=8000 && rate<=48000 && samples.size()>=rate/20 && samples.size()<=maxBytes
            && samples.size()%2==0 && std::any_of(samples.cbegin(),samples.cend(),[](char c){return c!=0;});
    }
};
struct Voice {
    QString code,id,name;
    std::function<Audio(const QByteArray&)> render;
};

// System packages only. No paths, library names or commands from callers,
// save data, user directories, the current directory or the game bundle.
inline QString library(const QString& filename) {
    for(const auto* dir:{"/usr/lib/x86_64-linux-gnu/","/usr/lib/aarch64-linux-gnu/","/usr/lib64/","/usr/lib/"}) {
        const QFileInfo file(QString::fromLatin1(dir)+filename);
        if(!file.isFile() || file.ownerId()!=0 || file.permission(QFileDevice::WriteOther)
           || file.permission(QFileDevice::WriteGroup))continue;
        const auto path=file.canonicalFilePath();
        if(path.startsWith(dir))return path;
    }
    return {};
}
template<class Fn> Fn entry(const QString& path,const char* name) {
    return path.isEmpty()?nullptr:reinterpret_cast<Fn>(QLibrary::resolve(path,name));
}

// Use Flite's own waveform writer, not a guessed layout of its private
// wave or voice structures. No audio or private text is written to disk.
inline void flite(QList<Voice>& voices) {
    const auto path=library("libflite.so.1");
    const auto init=entry<int(*)()>(path,"flite_init");
    const auto speak=entry<void*(*)(const char*,void*)>(path,"flite_text_to_wave");
    const auto save=entry<int(*)(const void*,FILE*)>(path,"cst_wave_save_riff_fd");
    const auto drop=entry<void(*)(void*)>(path,"delete_wave");
    if(!init || !speak || !save || !drop)return;
    init();
    for(const QByteArray name:{"slt","rms","awb","kal16"}) {
        const auto module=library("libflite_cmu_us_"+QString::fromLatin1(name)+".so.1");
        const auto make=entry<void*(*)(const char*)>(module,("register_cmu_us_"+name).constData());
        if(!make)continue;
        auto* voice=make(nullptr);
        if(!voice)continue;
        const auto render=[=](const QByteArray& text)->Audio {
            auto* wave=speak(text.constData(),voice);
            if(!wave)return {};
            char* bytes=nullptr;
            size_t size=0;
            auto* stream=::open_memstream(&bytes,&size);
            const bool saved=stream && !save(wave,stream);
            if(stream)std::fclose(stream);
            drop(wave);
            const std::unique_ptr<char,decltype(&std::free)> held(bytes,&std::free);
            if(!saved || !bytes || size<=44 || size>44+maxBytes)return {};
            const QByteArrayView data(bytes,qsizetype(size));
            if(!data.startsWith("RIFF") || data.sliced(8,8)!="WAVEfmt " || data.sliced(36,4)!="data"
               || qFromLittleEndian<quint32>(bytes+16)!=16 || qFromLittleEndian<quint16>(bytes+20)!=1
               || qFromLittleEndian<quint16>(bytes+22)!=1 || qFromLittleEndian<quint16>(bytes+34)!=16
               || qFromLittleEndian<quint32>(bytes+40)!=size-44)return {};
            return {int(qFromLittleEndian<quint32>(bytes+24)),QByteArray(bytes+44,qsizetype(size)-44)};
        };
        if(render("Ready.").valid())
            voices.append({"en","flite:"+QString::fromLatin1(name),"Flite "+QString::fromLatin1(name.toUpper()),render});
    }
}

// eSpeak NG SONAME 1. Synchronous retrieval is local to this child.
// Accept only literal UTF-8, with no SSML, files or engine options.
namespace Espeak {
struct VoiceInfo { const char* name; const char* languages; };
using Callback=int(*)(short*,int,void*);
inline QByteArray* capture=nullptr;
inline int receive(short* samples,int count,void*) {
    if(!capture || count<0 || count>(maxBytes-capture->size())/2)return 1;
    if(samples && count)capture->append(reinterpret_cast<const char*>(samples),2*count);
    return 0;
}
inline void append(QList<Voice>& voices) {
    const auto path=library("libespeak-ng.so.1");
    const auto init=entry<int(*)(int,int,const char*,int)>(path,"espeak_Initialize");
    const auto setCallback=entry<void(*)(Callback)>(path,"espeak_SetSynthCallback");
    const auto select=entry<int(*)(const char*)>(path,"espeak_SetVoiceByName");
    const auto current=entry<const VoiceInfo*(*)()>(path,"espeak_GetCurrentVoice");
    const auto synth=entry<int(*)(const void*,size_t,unsigned,int,unsigned,unsigned,unsigned*,void*)>(path,"espeak_Synth");
    if(!init || !setCallback || !select || !current || !synth)return;
    constexpr int synchronous=2,dontExit=0x8000;
    const int rate=init(synchronous,0,nullptr,dontExit);
    if(rate<8000 || rate>48000)return;
    setCallback(receive);
    struct Language { const char* code; const char* name; const char* sample; };
    constexpr Language languages[]={{"en","en-us","Ready."},{"ru","ru","Готово."},{"zh","cmn","准备好了。"},
                                    {"es","es","Listo."},{"pt","pt-br","Pronto."},{"ja","ja","準備完了。"}};
    for(const auto lang:languages) {
        const auto render=[=](const QByteArray& text)->Audio {
            if(select(lang.name)!=0)return {};
            const auto* info=current();
            // Each language tag in this API starts with a priority byte.
            if(!info || !info->languages || !*info->languages)return {};
            const auto code=QByteArray(info->languages+1).split('-').first();
            if(code!=lang.code && !(code=="cmn" && QByteArrayView(lang.code)=="zh"))return {};
            constexpr unsigned utf8=1;
            Audio audio{rate,{}};
            capture=&audio.samples;
            const auto error=synth(text.constData(),text.size()+1,0,1,0,utf8,nullptr,nullptr);
            capture=nullptr;
            return error==0?audio:Audio{};
        };
        if(render(lang.sample).valid())
            voices.append({lang.code,"espeak-ng:"+QString::fromLatin1(lang.name),"eSpeak NG "+QString::fromLatin1(lang.name),render});
    }
}
}

// One little-endian frame per request. Rate zero denotes the initial JSON
// voice list or an empty response. Otherwise signed, mono 16-bit audio.
inline bool writeFrame(int rate,const QByteArray& bytes) {
    const quint32 header[]={qToLittleEndian(quint32(bytes.size())),qToLittleEndian(quint32(rate))};
    return std::fwrite(header,1,sizeof header,stdout)==sizeof header
        && std::fwrite(bytes.constData(),1,bytes.size(),stdout)==size_t(bytes.size()) && !std::fflush(stdout);
}
inline int run() {
    ::prctl(PR_SET_PDEATHSIG,SIGKILL);
    ::clearenv();
    ::alarm(10);
    QList<Voice> voices;
#if Q_BYTE_ORDER == Q_LITTLE_ENDIAN
    flite(voices);
    Espeak::append(voices);
#endif
    QJsonArray catalog;
    for(const auto& v:voices)catalog.append(QJsonObject{{"code",v.code},{"id",v.id},{"name",v.name}});
    const QJsonObject response{{"abi",1},{"voices",catalog}};
    if(!writeFrame(0,QJsonDocument(response).toJson(QJsonDocument::Compact)))return 1;
    ::alarm(0);
    char line[4096];
    while(std::fgets(line,sizeof line,stdin)) {
        ::alarm(8);
        if(!QByteArrayView(line).endsWith('\n'))return 1;
        const auto request=QJsonDocument::fromJson(line).object();
        const auto text=request.value("text").toString().trimmed();
        Audio audio;
        if(!text.isEmpty() && text.size()<=700 && !text.contains(QChar::Null)) {
            for(const auto& v:voices) {
                if(request.value("code")!=v.code || request.value("id")!=v.id)continue;
                audio=v.render(text.toUtf8());
                break;
            }
        }
        if(!audio.valid())audio={};
        if(!writeFrame(audio.rate,audio.samples))return 1;
        ::alarm(0);
    }
    return 0;
}
}
