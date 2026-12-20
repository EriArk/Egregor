// SPDX-License-Identifier: GPL-3.0-or-later
// Build with -DBUILD_TESTING=ON. All account, vault and API data are fixtures.
#include "features/accounts/BackendAccount.h"
#include "features/device/ControlsDashboard.h"
#include "platform/sdk/PlatformHost.h"
#include <QCoreApplication>
#include <QElapsedTimer>
#include <QFile>
#include <QJsonDocument>
#include <QTcpSocket>
#include <QTemporaryDir>
#include <QThread>

using namespace trainer;
namespace {
const QString player="11111111-1111-4111-8111-111111111111";
const QString other="22222222-2222-4222-8222-222222222222";
const QString game="egregore-linux-v1";
const QString appId="art.abysstail.octofox.ship-home";
void check(bool ok,const char* label) {
    if(!ok)qFatal("Offline pilot: %s",label);
}
struct PilotFixture {
    QJsonObject vault{{"identity",QJsonObject{{"player_id",player},{"fluxer_subject","12345"}}},
                      {"refresh_token",QString(43,'r')}};
    QJsonObject cache,local;
    QJsonObject profile{{"player_id",player},{"display_name","Mika"},{"needs_name",false},{"needs_avatar",false},
                        {"avatar",QJsonObject{{"appearance",QJsonObject{{"schema",1}}}}}};
    int refreshStatus=200,profileStatus=200;
    bool writable=true;
    QStringList requests;
    BackendAccount::Services services() {
        BackendAccount::Services s;
        s.read=[this](QString,auto done){done(true,QJsonDocument(vault).toJson());};
        s.write=[this](QString,QByteArray data,auto done){
            if(writable)vault=QJsonDocument::fromJson(data).object();
            done(writable);
        };
        s.readCommerce=[this](QString){return QJsonDocument(cache).toJson();};
        s.writeCommerce=[this](QString,QByteArray data){cache=QJsonDocument::fromJson(data).object();return true;};
        s.request=[this](QByteArray method,QString path,QJsonObject body,QByteArray,BackendAccount::Reply done){
            requests.append(path);
            if(path=="/v1/auth/refresh"){
                check(vault["pending"].toBool() && body["recovery_proof"]==vault["recovery_proof"],"durable refresh");
                auto result=vault["identity"].toObject();
                result["access_token"]=QString(43,'x');result["refresh_token"]=QString(43,'s');
                result["expires_at"]=QDateTime::currentDateTimeUtc().addSecs(900).toString(Qt::ISODateWithMs);
                result["session_id"]="33333333-3333-4333-8333-333333333333";
                done(refreshStatus,result);
            }else if(path=="/v1/me/profile")done(profileStatus,profile);
            else if(method=="PUT" && path=="/v1/me/profile/avatar"){
                profile["avatar"]=body["avatar"];profile["needs_avatar"]=false;
                done(200,profile);
            }
            else if(method=="DELETE")done(204,{});
            else done(503,{});
        };
        return s;
    }
    void open(BackendAccount& a,QString owner=game) {
        local={};requests.clear();
        a.setServices(services());
        a.restoreLocalPilot=[this](QJsonObject pilot){local=pilot;return true;};
        a.configure(owner);
    }
    void expect(bool allowed,QString owner=game) {
        BackendAccount a;open(a,owner);
        check(allowed==(a.loginState()=="offline") && allowed==!local.isEmpty(),"local admission");
        if(!allowed)return;
        check(!a.inventoryConnected() && a.snapshot()["player_id"].toString().isEmpty(),"no online account");
        check(local.size()==3 && local["player_id"]==profile["player_id"] && local["display_name"]==profile["display_name"] &&
              local["avatar"]==profile["avatar"],"only the last confirmed pilot");
    }
};

void handshake(QString app,QString key,bool allowed) {
    QTemporaryDir files;
    ControlsDashboard board;
    PlatformHost host(board);
    const auto endpoint=files.filePath("bridge.json");
    host.setContext({{"profile",player},{"account",QJsonObject{{"state","offline"}}}});
    host.setAvatar({{"profile",player}},true);
    host.takeShipLaunchKey=[](const QString& candidate){return candidate=="fixture";};
    check(files.isValid() && host.start(endpoint),"local SDK");
    QFile file(endpoint);check(file.open(QIODevice::ReadOnly),"SDK manifest");
    const auto info=QJsonDocument::fromJson(file.readAll()).object();
    QTcpSocket peer;peer.connectToHost(QHostAddress::LocalHost,info["port"].toInt());
    check(peer.waitForConnected(2000),"SDK connect");
    auto send=[&](QString method,QJsonObject args=QJsonObject{}){
        const QJsonObject msg{{"id","1"},{"method",method},{"params",args}};
        peer.write(QJsonDocument(msg).toJson(QJsonDocument::Compact)+'\n');peer.flush();
        QElapsedTimer t;t.start();
        while(!peer.canReadLine() && t.elapsed()<2000){QCoreApplication::processEvents();QThread::msleep(1);}
        check(peer.canReadLine(),"SDK reply");
        return QJsonDocument::fromJson(peer.readLine()).object();
    };
    auto hello=send("hello",{{"protocol",1},{"token",info["token"]},{"app",app},{"ship_key",key},
                             {"avatarFormats",QJsonArray{"tav1"}}})["result"].toObject();
    const auto caps=hello["capabilities"].toObject();
    check(caps.contains("ship.local")==allowed,"title key and app");
    for(const auto& cap:{"ship.workshop","ship.dispatch","ship.voyage","ship.fishing","world.visit","bazaar.checkout","play.scorecards"})
        check(!caps.contains(cap),"no online capability");
    for(const auto& method:{"workshop.spend","workshop.fish","world.visit","bazaar.checkout","play.submit"})
        check(send(method).contains("error"),"online method denied");
    if(allowed)check(send("avatar.subscribe")["result"].toObject()["avatar"].toObject()["profile"]==player,"same avatar");
}
}

int main(int argc,char** argv) {
    QTemporaryDir root;check(root.isValid(),"isolated storage");
    qputenv("XDG_DATA_HOME",root.path().toUtf8());
    QCoreApplication app(argc,argv);
    PilotFixture f;
    {BackendAccount a;f.open(a);check(a.onlineProfile()["ready"].toBool(),"verified online");}
    f.refreshStatus=0;
    f.expect(true);
    check(f.requests==QStringList{"/v1/auth/refresh"},"offline starts no further requests");
    const auto pending=f.vault;
    f.expect(true);check(f.vault==pending,"retry preserves pending operation");
    f.expect(false,"another-app");
    auto invalid=f;invalid.vault={};invalid.expect(false);
    invalid=f;invalid.vault.remove("recovery_proof");invalid.expect(false);
    invalid=f;invalid.vault["identity"]=QJsonObject{{"player_id",other},{"fluxer_subject","12345"}};invalid.expect(false);
    invalid.profile["player_id"]=other;invalid.profile["display_name"]="Ren";
    invalid.refreshStatus=200;invalid.expect(false);invalid.refreshStatus=0;invalid.expect(true);
    invalid=f;invalid.vault["identity"]=QJsonObject{{"player_id",player},{"fluxer_subject","12346"}};invalid.expect(false);
    invalid=f;invalid.writable=false;invalid.expect(false);
    invalid=f;invalid.refreshStatus=401;invalid.expect(false);invalid.refreshStatus=0;invalid.expect(false);
    invalid=f;invalid.refreshStatus=200;invalid.profileStatus=403;invalid.expect(false);
    invalid.refreshStatus=0;invalid.expect(false);
    invalid=f;invalid.refreshStatus=200;invalid.profile["player_id"]=other;invalid.expect(false);
    invalid.refreshStatus=0;invalid.expect(false);
    invalid=f;auto damaged=invalid.cache["profile"].toObject();damaged.remove("avatar");
    invalid.cache["profile"]=damaged;invalid.expect(false);
    auto old=f;
    auto saved=old.cache["profile"].toObject();saved.remove("pilotSubject");old.cache["profile"]=saved;old.expect(true);
    saved.remove("avatar");old.cache["profile"]=saved;old.expect(false);
    f.refreshStatus=200;f.profileStatus=503;f.expect(true);
    f.profileStatus=200;
    {BackendAccount a;f.open(a);check(a.inventoryConnected() && a.onlineProfile()["ready"].toBool(),"reconnected");
     a.activate();check(a.loginState()=="signed_out","sign out");}
    f.vault=pending;f.refreshStatus=0;f.expect(false);
    PilotFixture setup;setup.profile["needs_avatar"]=true;
    {BackendAccount a;setup.open(a);}
    setup.refreshStatus=0;setup.expect(false);
    setup.refreshStatus=200;
    {BackendAccount a;setup.open(a);a.publishSelectedAvatar({{"appearance",QJsonObject{{"schema",3}}}});}
    setup.refreshStatus=0;setup.expect(true);
    handshake(appId,"fixture",true);
    handshake("org.example.other","fixture",false);
    handshake(appId,"wrong",false);
    qInfo("PASS: verified pilot, retry, legacy, missing/changed/revoked account, logout and local SDK isolation");
    return 0;
}
