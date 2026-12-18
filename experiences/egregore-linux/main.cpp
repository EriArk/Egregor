// SPDX-License-Identifier: GPL-3.0-or-later
// The desktop bridge owns the account, SDK and runtime recovery dialogs.
#include "features/accounts/BackendAccount.h"
#include "features/device/ControlsDashboard.h"
#include "features/trainer/AvatarAssets.h"
#include "features/trainer/OutfitController.h"
#include "features/trainer/TrainerController.h"
#include "platform/sdk/PlatformHost.h"
#include "updates/notice.h"
#include "fluxer_pass.h"
#include "title_state.h"
#include "store_cart.h"
#include <QApplication>
#include <cstdio>
#include <QUrl>
#include <QMessageBox>
#include <QInputDialog>
#include <QTimer>
#include <QPushButton>
#include <QFileInfo>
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
    QApplication app(argc,argv);
    app.setApplicationName("Egregore");
    app.setDesktopFileName("art.abysstail.Egregore");
    app.setQuitOnLastWindowClosed(false);
    const auto root=app.applicationDirPath();
    const bool compatibility=app.arguments().contains("--compatibility");
    const auto failure=[](const QString& text) {
        QMessageBox::critical(nullptr,"Egregore",text);
        return 1;
    };
#ifdef Q_OS_WIN
    const auto engine=root+"/godot.exe";
#else
    const auto engine=root+"/godot";
#endif
    if(!QFileInfo(engine).isExecutable() || !QFileInfo::exists(root+"/game/project.godot")
       || !QFileInfo::exists(root+"/game/title/main.tscn"))
        return failure("Some game files are missing. Reinstall Egregore to restore them. Your pilot and saves are stored separately.");
    qputenv("TRAINEROS_AVATAR_PACK",QFile::encodeName(root+"/avatar"));
    const auto data=QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    QTemporaryDir session;
    QLockFile lock(data+"/session.lock");
    if(!session.isValid() || !QDir().mkpath(data) || !lock.tryLock()) {
        return failure(lock.error()==QLockFile::LockFailedError
            ? "Egregore is already running. Switch to its window to continue."
            : "Could not open local storage. Check available space and write access to your profile folder.");
    }
    Pilot repo;
    TrainerController pilot(repo);
    pilot.useNeutralDrafts();
    BackendAccount account;
    FluxerPass pass(account);
    OutfitController outfits(account,pilot);
    ControlsDashboard controls;
    PlatformHost host(controls);
    host.setBackend(&account);
    host.worldFriends=[&]{return pass.worldFriends();};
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
    if(!host.start(endpoint,&error))
        return failure("The local game service could not start. Close other sessions and try again.");
    const auto owner=[&]{return account.snapshot()["player_id"].toString();};
    account.restoreProfile=[&](QJsonObject profile,auto done){
        const auto id=owner();
        const auto avatar=profile["avatar"].toObject()["appearance"].toObject();
        if(QUuid(id).isNull() || (!avatar.isEmpty()&&!AvatarAssets::valid(avatar))){done(false);return;}
        if(!repo.current || repo.current->id!=id) {
            TrainerProfile fresh;
            fresh.id=id;
            fresh.name=profile["display_name"].toString();
            fresh.avatar=avatar.isEmpty()?AvatarAssets::starter():AvatarAssets::normalized(avatar);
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
    Egregore::TitleState titleState(statusFile);
    int previewRequest=0;
    Daily::Notice updates(root, session.filePath("daily.json"));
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
            {"savingAvatar",account.avatarPending()},{"retryAvatar",account.avatarRetryWaiting()},
            {"editing",pilot.avatarEditing()},{"rendering",pilot.avatarBusy()}};
        if (ready()) {
            view["settingsKey"]=QString::fromLatin1(QCryptographicHash::hash(id.toUtf8(),QCryptographicHash::Sha256).toHex());
            const auto socialId=account.profileIdentity({},{}).value("subject").toString();
            if(!socialId.isEmpty())view["commsOwner"]=QString::fromLatin1(QCryptographicHash::hash(socialId.toUtf8(),QCryptographicHash::Sha256).toHex());
        }
        // Overlap model import with the flight screen. Keep account identity
        // and launch authority on the existing SDK connection.
        if(view["play"].toBool()) {
            const auto descriptor=pilot.avatarDescriptor();
            QJsonObject warm;
            for(const auto field:{"schema","rig","revision","glb","format","sha256","actions","eyeHeight"})
                warm[field]=descriptor.value(field);
            view["boardingModel"]=warm;
        }
        if(ready() && pilot.avatarEditing()){
            view["previewRequest"]=previewRequest;
            view["previewError"]=!pilot.avatarBusy() && !pilot.avatarError().isEmpty();
            view["preview"]=pilot.previewDescriptor();
            view["rows"]=QJsonArray::fromVariantList(pilot.avatarRows().mid(0,AvatarAssets::keys().size()));
            if(!pilot.error().isEmpty())view["detail"]=pilot.error();
        }
        if(state=="connected" && !pilot.avatarEditing() && !pilot.avatarBusy() && (!pilot.avatarAvailable() || !pilot.avatarError().isEmpty())) {
            view["brokenAvatar"]=true;
            view["detail"]="Avatar data unavailable. Restart to try again. If the problem persists, reinstall the game.";
        }
        titleState.submit(view);
    };
    // The game may request checkout, but only this trusted host may approve
    // a server-priced quote. A stale dialog must never approve a later offer.
    const auto cartFile=session.filePath("basket.json");
    Egregore::TitleState cartState(cartFile);
    Egregore::StoreCart<BackendAccount> cart(account,[&](auto state){cartState.submit(state);});
    bool reviewing=false;
    quint64 reviewGeneration=0;
    auto lastReview=account.marketReview();
    std::function<void()> review=[&]{
        const auto view=account.marketReview();
        if(cart.ownsReview(view))return;
        if(view!=lastReview){lastReview=view;++reviewGeneration;}
        if(reviewing || !consumed || view.isEmpty() || view.value("loading").toBool())return;
        if(!view.value("picker").toBool() && !view.value("ready").toBool() && !view.value("inventory").toBool())return;
        reviewing=true;
        const auto generation=reviewGeneration;
        QTimer::singleShot(0,&app,[&,view,generation]{
            auto valid=[&]{return generation==reviewGeneration && view==account.marketReview() && owner()==granted;};
            const auto text=view.value("text").toString();
            const auto action=view.value("action").toString();
            if(valid() && view.value("picker").toBool()){
                QStringList items;
                for(const auto &item:view.value("items").toList()){
                    const auto row=item.toMap();
                    items<<QString("%1. %2 · %3").arg(items.size()+1).arg(row.value("title").toString(),row.value("state").toString());
                }
                if(!view.value("next").toString().isEmpty())items<<"Next page";
                bool ok=false;
                QString choice;
                if(items.isEmpty())QMessageBox::information(nullptr,"Bazaar","No items available.");
                else choice=QInputDialog::getItem(nullptr,"Bazaar",text,items,0,false,&ok,Qt::WindowStaysOnTopHint);
                if(valid()){
                    if(!ok)account.answerMarketReview(false);
                    else if(choice=="Next page")account.moreMarketItems();
                    else account.chooseMarketItem(items.indexOf(choice));
                }
            }else if(valid() && !view.value("retry").toBool() && (action=="list" || action=="reprice" || action=="weekly")){
                bool ok=false;
                const int price=QInputDialog::getInt(nullptr,"Bazaar · Sparks",text,1,1,2147483647,1,&ok,Qt::WindowStaysOnTopHint);
                if(valid()){
                    if(ok)account.confirmMarketListing(price);
                    else account.answerMarketReview(false);
                }
            }else if(valid()){
                const bool reply=view.value("ready").toBool();
                QMessageBox box(QMessageBox::Question,"Egregore · Bazaar",text,
                    reply?QMessageBox::Yes|QMessageBox::Cancel:QMessageBox::Ok);
                box.setTextFormat(Qt::PlainText);
                box.setWindowFlag(Qt::WindowStaysOnTopHint);
                box.setDefaultButton(reply?QMessageBox::Cancel:QMessageBox::Ok);
                box.show();box.raise();box.activateWindow();
                const bool approved=box.exec()==QMessageBox::Yes;
                if(valid())account.answerMarketReview(approved);
            }
            reviewing=false;
            if(generation!=reviewGeneration && !account.marketReview().isEmpty())review();
        });
    };
    QObject::connect(&account,&BackendAccount::changed,&app,review);
    QObject::connect(&account,&BackendAccount::changed,&app,sync);
    QObject::connect(&pilot,&TrainerController::changed,&app,sync);
#ifdef EGREGORE_ARMADA
    const bool managed=qEnvironmentVariableIsSet("EGREGORE_MANAGED_LAUNCH");
#endif
    QObject::connect(&game,&QProcess::readyReadStandardOutput,&app,[&]{
        while(game.canReadLine()){
            const auto line=game.readLine().trimmed();
#ifdef EGREGORE_ARMADA
            if(managed && line=="egregore/first-frame"){
                std::puts("egregore/first-frame");
                std::fflush(stdout);
                continue;
            }
#endif
            if(consumed && !granted.isEmpty() && granted==owner() && line.startsWith("egregore/basket ") && line.size()<16384)
                cart.command(QJsonDocument::fromJson(line.mid(16)).object());
            if(consumed || !granted.isEmpty())continue;
            const auto state=account.loginState();
            if(line=="egregore/retry-avatar" && state=="connected") account.retrySelectedAvatar();
            if(line=="egregore/play" && canPlay()){granted=owner();sync();}
            if(ready() && !account.onlineProfile()["busy"].toBool() && !account.avatarPending()){
                if(line=="egregore/name" && !pilot.editing()){
                    QFile file(session.filePath("name"));
                    if(file.open(QIODevice::ReadOnly)){
                        const auto name=QString::fromUtf8(file.read(256)).trimmed();
                        file.remove();
                        if(!name.isEmpty() && name.toUcs4().size()<=TrainerController::NameLimit){
                            account.editNickname();account.saveNickname(name);sync();
                        }
                    }
                }
                if(line=="egregore/edit" && !account.onlineProfile()["needsName"].toBool())pilot.beginAvatarEdit();
                if(pilot.avatarEditing()){
                    if(line=="egregore/retry-preview") {
                        if(pilot.avatarBusy())sync();
                        else pilot.retryPreview();
                    }
                    if(line=="egregore/save" && !pilot.avatarBusy() && pilot.avatarError().isEmpty())pilot.finishAvatar(true);
                    if(line=="egregore/discard")pilot.finishAvatar(false);
                    if(line.startsWith("egregore/choose ")){
                        const auto fields=line.split(' ');
                        bool ok=false;
                        const int index=fields.value(1).toInt(&ok);
                        if(ok && fields.size()==4) {
                            const int request=fields.at(3).toInt(&ok);
                            if(ok && request>0) {
                                previewRequest=request;
                                pilot.chooseAvatar(index,QString::fromUtf8(fields.at(2)));
                            }
                        }
                    }
                }
            }
            if(line=="egregore/browser" && state=="waiting"){
                // Browser tickets are single use. Retire the old listener and verifier.
                account.cancel();
                account.activate();
            }
            if(line=="egregore/login" && (state=="signed_out" || state=="error" || state=="reconnecting"))account.activate();
            if(line=="egregore/cancel" && (state=="waiting" || state=="opening"))account.cancel();
            if(line=="egregore/logout" && state=="connected" && !account.avatarPending()){
                pass.forget();
                if(pilot.avatarEditing())pilot.finishAvatar(false);
                account.activate();
            }
        }
    });
    QObject::connect(&game,&QProcess::finished,&app,[&](int code,QProcess::ExitStatus status){
        if(status==QProcess::NormalExit && code==0){app.exit(0);return;}
        if(status==QProcess::NormalExit && code==73 && updates.available()) {
            // The game explicitly requested this after a successful save and
            // orderly SDK shutdown. The launcher always verifies a fresh feed.
            lock.unlock();
#ifdef EGREGORE_ARMADA
            if(managed){app.exit(73);return;}
#endif
            const auto launcher=root+"/egregore-launcher"
#ifdef Q_OS_WIN
                ".exe"
#endif
                ;
            if(!QProcess::startDetached(launcher,{},root))
                failure("Cannot start the updater. Open the Egregore shortcut to retry.");
            app.exit(0);return;
        }
        if(status==QProcess::NormalExit && code==72 && !consumed){
            lock.unlock();
#ifdef EGREGORE_ARMADA
            if(managed){app.exit(72);return;}
#endif
            if(!QProcess::startDetached(app.applicationFilePath(),app.arguments().mid(1),root))
                failure("Cannot restart the game. Open the Egregore shortcut to try again.");
            app.exit(0);return;
        }
        QMessageBox box(QMessageBox::Warning,"Egregore","The game stopped unexpectedly.",QMessageBox::Close);
        box.setInformativeText(compatibility
            ? "Compatibility mode could not continue. Check your graphics driver and game installation."
            : "Try compatibility mode. It uses OpenGL, a smaller window and lower graphics for this session only.");
        box.setDetailedText(QString("Runtime exit %1 · %2").arg(code).arg(compatibility?"OpenGL":"Default renderer"));
        auto retry=box.addButton(compatibility?"Try again":"Start in compatibility mode",QMessageBox::AcceptRole);
        box.exec();
        if(box.clickedButton()==retry){
            lock.unlock();
#ifdef EGREGORE_ARMADA
            if(managed){app.exit(74);return;}
#endif
            if(!QProcess::startDetached(app.applicationFilePath(),{"--compatibility"},root))
                failure("Cannot restart the game. Open the Egregore shortcut to try again.");
        }
        app.exit(1);
    });
    account.configure("egregore-linux-v1");
    sync();
    auto env=QProcessEnvironment::systemEnvironment();
    env.insert("TRAINEROS_SDK_ENDPOINT",endpoint);
    env.insert("OCTOFOX_SHIP_LAUNCH",key);
    env.insert("EGREGORE_TITLE",statusFile);
    env.insert("EGREGORE_CART",cartFile);
    env.insert("EGREGORE_FIELD",pass.start());
    env.insert("EGREGORE_DAILY",updates.path);
    for(const auto& name:{"LD_LIBRARY_PATH","QT_PLUGIN_PATH","QT_QPA_PLATFORM_PLUGIN_PATH","TRAINEROS_AVATAR_PACK"})env.remove(name);
    game.setProcessEnvironment(env);
    game.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    QStringList args{"--path",root+"/game"};
    if (compatibility)
        args << "--windowed" << "--resolution" << "1152x648" << "--rendering-method" << "gl_compatibility"
             << "--rendering-driver" << "opengl3" << "--" << "--compatibility";
    else args << "--fullscreen";
    game.start(engine,args);
    if(!game.waitForStarted())return failure("Cannot start the game runtime. Check file permissions or reinstall Egregore.");
    return app.exec();
}
