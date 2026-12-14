// SPDX-License-Identifier: GPL-3.0-or-later
// No shell, desktop session or shared login required. The only window is Godot.
#include "features/accounts/BackendAccount.h"
#include "features/device/ControlsDashboard.h"
#include "features/trainer/AvatarAssets.h"
#include "features/trainer/OutfitController.h"
#include "features/trainer/TrainerController.h"
#include "platform/sdk/PlatformHost.h"
#include <QGuiApplication>
#include <QDir>
#include <QCryptographicHash>
#include <QJsonDocument>
#include <QLockFile>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QUuid>

using namespace trainer;
namespace {
// The authoritative owner and appearance come from /me/profile on each launch.
// Wardrobe changes go back through BackendAccount, never to a shell profile.
class Pilot final : public TrainerRepository {
public:
    std::optional<TrainerProfile> current;
    std::optional<TrainerProfile> load() const override { return current; }
    void saveAsync(const TrainerProfile& value, QObject*, std::function<void(ProfileWriteResult)> done) override {
        if (!current || value.id != current->id) { done({false,"Pilot changed"}); return; }
        current=value;
        done({true,{}});
    }
};
}

int main(int argc,char** argv) {
    QGuiApplication app(argc,argv);
    app.setApplicationName("Egregore");
    app.setDesktopFileName("art.abysstail.Egregore");
    app.setQuitOnLastWindowClosed(false);
    const auto root=app.applicationDirPath();
    qputenv("TRAINEROS_AVATAR_PACK",QFile::encodeName(root+"/avatar"));
    const auto data=QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    QTemporaryDir session;
    QLockFile lock(data+"/session.lock");
    if(!session.isValid() || !QDir().mkpath(data) || !lock.tryLock()) {
        qCritical("Cannot open Egregore. Check for another running instance.");return 1;
    }
    Pilot repo;
    TrainerController pilot(repo);
    BackendAccount account;
    OutfitController outfits(account,pilot);
    ControlsDashboard controls;
    PlatformHost host(controls);
    host.setBackend(&account);
    host.refreshShipGarments=[&](auto done){outfits.refreshGarments(std::move(done));};
    host.shipLooks=[&]{return outfits.shipLooks();};
    host.shipParts=[&](const auto& recipe,const auto& field){return outfits.shipParts(recipe,field);};
    host.wearShipLook=[&](const auto& slot,const auto& recipe,const auto& field,const auto& item,auto done){
        outfits.wearShipLook(slot,recipe,field,item,std::move(done));
    };
    host.saveShipPhoto=[&](QString owner,QString capture,QByteArray jpeg,auto done){
        const auto dir=data+"/photos/"+owner;
        QSaveFile photo(dir+"/"+capture+".jpg");
        const bool ok=QDir().mkpath(dir) && photo.open(QIODevice::WriteOnly)
            && photo.write(jpeg)==jpeg.size() && photo.commit();
        done(ok?QString():QString("photo_save_failed"));
    };
    const auto endpoint=session.filePath("sdk.json");
    QString error;
    if(!host.start(endpoint,&error)){qCritical().noquote()<<error;return 1;}
    const auto owner=[&]{return account.snapshot()["player_id"].toString();};
    account.restoreProfile=[&](QJsonObject profile,auto done){
        const auto id=owner();
        const auto avatar=profile["avatar"].toObject()["appearance"].toObject();
        if(QUuid(id).isNull() || (!avatar.isEmpty()&&!AvatarAssets::valid(avatar))){done(false);return;}
        if(!repo.current || repo.current->id!=id) {
            TrainerProfile fresh;
            fresh.id=id;
            fresh.name=profile["display_name"].toString();
            fresh.avatar=avatar.isEmpty()?AvatarAssets::defaults():AvatarAssets::normalized(avatar);
            repo.current=fresh;
            pilot.reload();
            done(true);
        } else pilot.restoreOnlineProfile(profile["display_name"].toString(),avatar,std::move(done));
    };
    QObject::connect(&pilot,&TrainerController::appearanceSaved,&app,[&](QJsonObject appearance){
        auto recipe=pilot.avatarDescriptor()["recipe"].toObject();
        if(!recipe.isEmpty()){recipe["appearance"]=appearance;account.publishSelectedAvatar(recipe);}
    });
    // The private status file carries presentation data and the rendered preview.
    // Short action verbs arrive through the direct child stdout
    // command pipe. Neither refresh tokens nor browser callbacks enter Godot.
    QProcess game;
    const auto statusFile=session.filePath("title.json");
    const auto key=QUuid::createUuid().toString(QUuid::WithoutBraces);
    QString granted;
    bool consumed=false;
    host.takeShipLaunchKey=[&](const QString& candidate){
        if(consumed || candidate!=key || granted.isEmpty() || granted!=owner() || !account.inventoryConnected())return false;
        consumed=true;return true;
    };
    const auto ready=[&]{
        return account.inventoryConnected() && account.onlineProfile()["ready"].toBool()
            && repo.current && repo.current->id==owner() && !pilot.avatarDescriptor().isEmpty();
    };
    const auto canPlay=[&]{
        const auto info=account.onlineProfile();
        return ready() && !pilot.editing() && !pilot.avatarBusy() && !account.avatarPending()
            && !info["busy"].toBool() && !info["needsName"].toBool() && !info["needsAvatar"].toBool();
    };
    const auto sync=[&]{
        const auto id=owner();
        host.setContext({{"profile",id},{"account",account.snapshot()}});
        if(!id.isEmpty() && repo.current && repo.current->id==id) {
            auto avatar=pilot.avatarDescriptor();
            if(!avatar.isEmpty())avatar["profile"]=id;
            host.setAvatar(avatar,pilot.avatarAvailable());
        }
        if(consumed)return;
        const auto state=account.loginState();
        const auto profile=account.onlineProfile();
        QJsonObject view{{"state",state},{"ready",ready()},{"detail",account.detail()},
            {"name",account.inventoryConnected()?account.onlineProfile()["name"].toString():QString()},
            {"play",canPlay() && granted==id},{"canPlay",canPlay()},
            {"needsName",profile["needsName"].toBool()},{"needsAvatar",profile["needsAvatar"].toBool()},
            {"busy",profile["busy"].toBool() || account.avatarPending()},
            {"editing",pilot.avatarEditing()},{"rendering",pilot.avatarBusy()}};
        if (ready()) {
            view["settingsKey"]=QString::fromLatin1(QCryptographicHash::hash(id.toUtf8(),QCryptographicHash::Sha256).toHex());
        }
        if(ready() && pilot.avatarEditing()){
            view["preview"]=pilot.previewDescriptor();
            view["rows"]=QJsonArray::fromVariantList(pilot.avatarRows().mid(0,AvatarAssets::keys().size()));
            if(!pilot.error().isEmpty())view["detail"]=pilot.error();
        }
        if(state=="connected" && (!pilot.avatarAvailable() || !pilot.avatarError().isEmpty()))
            view["detail"]="Avatar data unavailable. Reinstall the game.";
        QSaveFile file(statusFile);
        auto bytes=QJsonDocument(view).toJson(QJsonDocument::Compact);
        if(!file.open(QIODevice::WriteOnly) || file.write(bytes)!=bytes.size() || !file.commit())
            qWarning("Could not refresh Egregore title");
    };
    QObject::connect(&account,&BackendAccount::changed,&app,sync);
    QObject::connect(&pilot,&TrainerController::changed,&app,sync);
    QObject::connect(&game,&QProcess::readyReadStandardOutput,&app,[&]{
        while(game.canReadLine()){
            const auto line=game.readLine().trimmed();
            if(consumed || !granted.isEmpty())continue;
            const auto state=account.loginState();
            if(line=="egregore/play" && canPlay()){granted=owner();sync();}
            if(ready() && !account.onlineProfile()["busy"].toBool() && !account.avatarPending()){
                if(line=="egregore/name" && !pilot.editing()){
                    QFile file(session.filePath("name"));
                    if(file.open(QIODevice::ReadOnly)){
                        const auto name=QString::fromUtf8(file.read(256)).trimmed();
                        file.remove();
                        if(!name.isEmpty() && name.size()<=TrainerController::NameLimit){
                            account.editNickname();account.saveNickname(name);sync();
                        }
                    }
                }
                if(line=="egregore/edit" && !account.onlineProfile()["needsName"].toBool())pilot.beginAvatarEdit();
                if(pilot.avatarEditing()){
                    if(line=="egregore/save" && !pilot.avatarBusy() && pilot.avatarError().isEmpty())pilot.finishAvatar(true);
                    if(line=="egregore/discard")pilot.finishAvatar(false);
                    if(line.startsWith("egregore/choose ")){
                        const auto fields=line.split(' ');
                        bool ok=false;
                        const int index=fields.value(1).toInt(&ok);
                        if(ok && fields.size()==3)pilot.chooseAvatar(index,QString::fromUtf8(fields.at(2)));
                    }
                }
            }
            if(line=="egregore/login" && (state=="signed_out" || state=="error" || state=="reconnecting"))account.activate();
            if(line=="egregore/cancel" && (state=="waiting" || state=="opening"))account.cancel();
            if(line=="egregore/logout" && state=="connected" && !account.avatarPending()){
                if(pilot.avatarEditing())pilot.finishAvatar(false);
                account.activate();
            }
        }
    });
    QObject::connect(&game,&QProcess::finished,&app,[&](int code,QProcess::ExitStatus status){app.exit(status==QProcess::CrashExit?1:code);});
    account.configure("egregore-linux-v1");
    sync();
    auto env=QProcessEnvironment::systemEnvironment();
    env.insert("TRAINEROS_SDK_ENDPOINT",endpoint);
    env.insert("OCTOFOX_SHIP_LAUNCH",key);
    env.insert("EGREGORE_TITLE",statusFile);
    for(const auto& name:{"LD_LIBRARY_PATH","QT_PLUGIN_PATH","QT_QPA_PLATFORM_PLUGIN_PATH","TRAINEROS_AVATAR_PACK"})env.remove(name);
    game.setProcessEnvironment(env);
    game.setProcessChannelMode(QProcess::ForwardedErrorChannel);
#ifdef Q_OS_WIN
    const auto engine=root+"/godot.exe";
#else
    const auto engine=root+"/godot";
#endif
    game.start(engine,{"--path",root+"/game","--fullscreen"});
    if(!game.waitForStarted()){qCritical("Cannot start the game runtime.");return 1;}
    return app.exec();
}
