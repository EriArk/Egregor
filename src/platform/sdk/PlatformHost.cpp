#include "PlatformHost.h"
#include "AvatarLegacy.h"
#include "SdkNetworkPort.h"
#include "features/accounts/BackendAccount.h"
#include "features/trainer/AvatarAssets.h"
#include <QFutureWatcher>
#include <QtConcurrent/QtConcurrentRun>
#include <QTemporaryDir>
#include "features/device/ControlsDashboard.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLockFile>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTcpSocket>
#include <QTimer>
#include <QUuid>
#include <algorithm>

namespace trainer {
namespace {
constexpr int MaxFrame = 64 * 1024, MaxQueued = 256 * 1024;
bool identifier(const QString& value) {
    static const QRegularExpression valid("^[a-z][a-z0-9_.-]{0,63}$");
    return valid.match(value).hasMatch();
}
QString widgetKey(const QString& app, const QString& id) { return "sdk:" + app + ":" + id; }
QJsonObject capabilities() {
    return {{"context", 1}, {"lifecycle", 1}, {"ui.start.widget", 1}, {"account.identity",1}};
}
}
PlatformHost::PlatformHost(ControlsDashboard& dashboard, QObject* parent)
    : QObject(parent), dashboard_(dashboard) {
    connect(&server_, &QTcpServer::newConnection, this, &PlatformHost::accept);
    connect(&dashboard_, &ControlsDashboard::contributionActivated, this, &PlatformHost::activate);
}
PlatformHost::~PlatformHost() { stop(); }
void PlatformHost::setBackend(BackendAccount* service) { backend_=service; }
void PlatformHost::setAvatar(const QJsonObject& descriptor,bool available) {
    avatarAvailable_=available;
    if(backend_)backend_->setPublicAvatar(context_["profile"].toString(),descriptor["recipe"].toObject());
    if(descriptor==avatar_)return;
    avatar_=descriptor;
    for(auto* socket:peers_.keys())if(peers_.value(socket).authenticated&&peers_.value(socket).avatarSubscribed)
        {
            auto& peer=peers_[socket];
            const auto value=peer.avatarResource?avatar_:legacyAvatar(avatar_,peer.legacyAvatarCache);
            send(socket,{{"event","avatar.changed"},{"avatar",value.contains("error")?QJsonObject():value},{"error",value["error"]}});
        }
}
void PlatformHost::setNetwork(SdkNetworkPort* service) {
    if(network_)disconnect(network_,nullptr,this,nullptr);
    network_=service;
    if(service)connect(service,&SdkNetworkPort::event,this,[this](const QString& app,const QJsonObject& packet){
        for(auto* socket:peers_.keys())if(peers_.value(socket).authenticated&&peers_.value(socket).app==app)send(socket,packet);
    });
}
QString PlatformHost::defaultEndpoint() {
    const auto explicitPath = qEnvironmentVariable("TRAINEROS_SDK_ENDPOINT");
    if (!explicitPath.isEmpty()) return explicitPath;
    return QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation))
        .filePath("traineros/platform-v1/endpoint.json");
}
bool PlatformHost::start(const QString& endpointFile, QString* error) {
    if (server_.isListening()) { if (error) *error = "SDK host is already running"; return false; }
    const QFileInfo info(endpointFile);
    const auto directory = info.absolutePath();
    auto fail = [&](const QString& message) { if (error) *error = message; stop(); return false; };
    if (info.isSymLink() || QFileInfo(directory).isSymLink() || !QDir().mkpath(directory))
        return fail("Cannot create the private SDK endpoint directory");
#ifdef Q_OS_UNIX
    if (QFileInfo(directory).ownerId() != QFileInfo(QDir::homePath()).ownerId()
        || !QFile::setPermissions(directory, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner))
        return fail("SDK endpoint directory must belong to the current user");
#endif
    lock_ = std::make_unique<QLockFile>(info.absoluteFilePath() + ".lock");
    lock_->setStaleLockTime(0);
    if (!lock_->tryLock()) return fail("Another OctoFox OS instance owns this SDK endpoint");
    if (!server_.listen(QHostAddress::LocalHost, 0)) return fail(server_.errorString());
    instance_ = QUuid::createUuid().toString(QUuid::WithoutBraces);
    token_ = QUuid::createUuid().toString(QUuid::Id128) + QUuid::createUuid().toString(QUuid::Id128);
    QSaveFile file(info.absoluteFilePath());
    if (!file.open(QIODevice::WriteOnly)) return fail(file.errorString());
    file.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    const auto bytes = QJsonDocument(QJsonObject{{"protocol", 1}, {"host", "127.0.0.1"},
        {"port", server_.serverPort()}, {"token", token_}, {"instance", instance_}}).toJson(QJsonDocument::Compact);
    if (file.write(bytes) != bytes.size() || !file.commit()) return fail(file.errorString());
    endpoint_ = info.absoluteFilePath();
    return true;
}
void PlatformHost::stop() {
    server_.close();
    const auto sockets = peers_.keys();
    for (auto* socket : sockets) {
        send(socket, {{"event", "host.stopping"}});
        release(socket);
    }
    // Never remove the discovery file of a different host.
    if (!endpoint_.isEmpty()) {
        QFile file(endpoint_);
        if (file.open(QIODevice::ReadOnly)
            && QJsonDocument::fromJson(file.read(MaxFrame)).object()["instance"] == instance_) {
            file.close(); QFile::remove(endpoint_);
        }
    }
    endpoint_.clear(); token_.clear(); lock_.reset();
}
QJsonObject PlatformHost::snapshot() const {
    auto value = context_;
    value["revision"] = QString::number(revision_);
    value["instance"] = instance_;
    return value;
}
void PlatformHost::setContext(const QJsonObject& value) {
    if (value == context_) return;
    const bool ownerChanged = value["profile"] != context_["profile"];
    const bool accountChanged = value["account"].toObject()["player_id"] != context_["account"].toObject()["player_id"];
    context_ = value; ++revision_;
    if (ownerChanged||accountChanged) {
        onlineCupEntry_.clear();
        if(network_)network_->clearCup();
        avatar_={};
        // An old process must not automatically adopt the next player's context.
        // Clear all contributions together: releasing peers one by one must not
        // republish another old owner's widget into the new profile's layout.
        for (auto& peer : peers_) peer.widgets = {};
        const auto sockets = peers_.keys();
        for (auto* socket : sockets) {
            send(socket, {{"event", "context.revoked"}, {"reason", ownerChanged?"profile_changed":"account_changed"}});
            release(socket);
        }
    } else {
        for (auto* socket : peers_.keys()) if (peers_.value(socket).subscribed)
            send(socket, {{"event", "context.changed"}, {"context", snapshot()}});
    }
}
void PlatformHost::notifyLifecycle(const QString& event) {
    for (auto* socket : peers_.keys()) if (peers_.value(socket).subscribed)
        send(socket, {{"event", "lifecycle"}, {"name", event}, {"context", snapshot()}});
}
void PlatformHost::accept() {
    while (auto* socket = server_.nextPendingConnection()) {
        if (peers_.size() >= 16) { socket->abort(); socket->deleteLater(); continue; }
        peers_.insert(socket, {});
        socket->setReadBufferSize(MaxFrame + 1);
        connect(socket, &QTcpSocket::readyRead, this, [this, socket] { read(socket); });
        connect(socket, &QTcpSocket::disconnected, this, [this, socket] { release(socket); });
        QTimer::singleShot(5000, socket, [this, socket] {
            if (peers_.contains(socket) && !peers_.value(socket).authenticated) release(socket);
        });
    }
}
void PlatformHost::read(QTcpSocket* socket) {
    if (!peers_.contains(socket)) return;
    peers_[socket].input += socket->readAll();
    // Bound each read turn as well as individual frames; do not let a local
    // stalled/malformed client occupy the GUI event loop with unbounded input.
    if (peers_[socket].input.size() > MaxQueued) { release(socket); return; }
    int count = 0;
    while (peers_.contains(socket)) {
        auto& bytes = peers_[socket].input;
        const auto end = bytes.indexOf('\n');
        if (end < 0) {
            if (bytes.size() >= MaxFrame) release(socket);
            return;
        }
        if (end + 1 > MaxFrame) { release(socket); return; }
        const auto line = bytes.left(end); bytes.remove(0, end + 1);
        QJsonParseError error;
        const auto document = QJsonDocument::fromJson(line, &error);
        if (error.error != QJsonParseError::NoError || !document.isObject()) { release(socket); return; }
        request(socket, document.object());
        if (++count == 32 && peers_.contains(socket) && !peers_[socket].input.isEmpty()) {
            QTimer::singleShot(0, socket, [this, socket] { read(socket); }); return;
        }
    }
}
void PlatformHost::send(QTcpSocket* socket, const QJsonObject& packet) {
    if (!peers_.contains(socket)) return;
    if (socket->bytesToWrite() > MaxQueued) { release(socket); return; }
    socket->write(QJsonDocument(packet).toJson(QJsonDocument::Compact) + '\n');
}
void PlatformHost::release(QTcpSocket* socket) {
    if (!peers_.contains(socket)) return;
    const auto peer=peers_.take(socket);
    if(backend_&&!peer.playChannel.isEmpty()){backend_->closePlay(peer.playChannel);backend_->closeMarketReview(peer.playChannel);}
    if(network_&&peer.authenticated)network_->disconnected(peer.app);
    disconnect(socket, nullptr, this, nullptr);
    publishWidgets();
    socket->disconnectFromHost();
    connect(socket, &QTcpSocket::disconnected, socket, &QObject::deleteLater);
    if (socket->state() == QAbstractSocket::UnconnectedState) socket->deleteLater();
    else QTimer::singleShot(1000, socket, [socket] { socket->abort(); socket->deleteLater(); });
}
void PlatformHost::request(QTcpSocket* socket, const QJsonObject& packet) {
    if (!peers_.contains(socket)) return;
    const auto id = packet["id"].toString();
    if (id.isEmpty() || id.size() > 64) { release(socket); return; }
    const auto method = packet["method"].toString();
    const auto args = packet["params"].toObject();
    auto ok = [&](const QJsonObject& result) { send(socket, {{"id", id}, {"result", result}}); };
    auto fail = [&](const QString& code) { send(socket, {{"id", id}, {"error", QJsonObject{{"code", code}}}}); };
    auto& peer = peers_[socket];
    if (!peer.authenticated) {
        if (method != "hello" || args["token"].toString() != token_) { fail("unauthorized"); release(socket); return; }
        if (args["protocol"].toInt() != 1) { fail("unsupported_version"); release(socket); return; }
        const auto app = args["app"].toString();
        if (!identifier(app)) { fail("invalid_app"); return; }
        for (const auto& other : peers_) if (other.authenticated && other.app == app) { fail("app_in_use"); return; }
        peer.avatarResource=args["avatarFormats"].toArray().contains("tav1");
        peer.authenticated = true; peer.app = app;peer.playChannel=QUuid::createUuid().toString(QUuid::WithoutBraces);
        auto caps=capabilities();
        // The standalone title can bind a verified local save without binding
        // either online service. The same one-use launch key is still required.
        const auto account=context_["account"].toObject();
        const bool local=!backend_ && !network_ && account["state"]=="offline" &&
            account["player_id"].toString().isEmpty() && !QUuid(context_["profile"].toString()).isNull() &&
            avatarAvailable_ && avatar_["profile"]==context_["profile"];
        const bool boarding=(backend_ || local) && app=="art.abysstail.octofox.ship-home" &&
            takeShipLaunchKey && takeShipLaunchKey(args["ship_key"].toString());
        peer.shipWorkshop=backend_ && boarding;
        if(local && boarding)caps["ship.local"]=1;
        if(peer.shipWorkshop){caps["ship.workshop"]=1;caps["ship.dispatch"]=1;caps["ship.voyage"]=2;caps["ship.flight"]=1;caps["ship.radio"]=1;caps["ship.service"]=1;caps["ship.timed_prints"]=1;caps["ship.fishing"]=1;caps["ship.fishing.owner"]=1;caps["ship.specimen.shelf"]=1;caps["ship.supplies"]=1;}
        if(peer.shipWorkshop&&shipLooks&&wearShipLook){caps["ship.looks"]=1;caps["ship.parts.paged"]=1;}
        if(permitsStartWidgets&&!permitsStartWidgets(app))caps.remove("ui.start.widget");
        if(avatarAvailable_){caps["avatar.local"]=1;caps["avatar.recipe"]=1;caps["avatar.resource"]=1;}
        if(network_&&network_->available()){caps["lobby.activity"]=1;caps["network.records"]=1;caps["network.group"]=1;caps["bazaar.cup"]=1;}
        if(peer.shipWorkshop && saveShipPhoto)caps["ship.photo"]=1;
        if(peer.shipWorkshop)caps["trophies.collection"]=1;
        if(backend_){caps["world.visit"]=1;caps["trophies.game"]=1;caps["play.scorecards"]=1;caps["bazaar.read"]=1;caps["bazaar.clan"]=1;caps["bazaar.checkout"]=1;caps["bazaar.festival"]=1;caps["bazaar.counter"]=1;}
        if(selectHomeWidget)caps["ui.home.widget"]=1;
        ok({{"protocol", 1}, {"capabilities", caps}, {"context", snapshot()}});
        return;
    }
    if (method == "context.get") { ok({{"context", snapshot()}}); return; }
    if (method == "account.get") {
        const auto account=context_["account"].toObject();
        ok({{"account",QJsonObject{{"state",account["state"].toString("signed_out")},{"player_id",account["player_id"].toString()}}}});return;
    }
    if(method=="ship.photo"){
        if(!peer.shipWorkshop || !saveShipPhoto){fail("permission_denied");return;}
        const auto owner=context_["profile"].toString(),capture=args["capture"].toString();
        if(owner.isEmpty() || args["profile"]!=context_["profile"]){fail("profile_changed");return;}
        static const QRegularExpression captureId("^[0-9a-f]{32}$");
        const auto encoded=args["jpeg"].toString().toLatin1();
        if(!captureId.match(capture).hasMatch() || encoded.isEmpty() || encoded.size()>60000){fail("invalid_photo");return;}
        const auto jpeg=QByteArray::fromBase64(encoded,QByteArray::AbortOnBase64DecodingErrors);
        if(jpeg.isEmpty()){fail("invalid_photo");return;}
        if(peer.photoPending){fail("busy");return;}
        peer.photoPending=true;
        saveShipPhoto(owner,capture,jpeg,[this,socket,id,owner,channel=peer.playChannel](const QString& error){
            auto current=peers_.find(socket);
            if(current==peers_.end() || current->playChannel!=channel)return;
            current->photoPending=false;
            if(error.isEmpty() && context_["profile"]==owner)send(socket,{{"id",id},{"result",QJsonObject{{"saved",true}}}});
            else send(socket,{{"id",id},{"error",QJsonObject{{"code",error.isEmpty()?"profile_changed":"save_failed"}}}});
        });
        return;
    }
    if(method=="ship.looks"||method=="ship.wear"||method=="ship.parts") {
        if(!peer.shipWorkshop||!shipLooks||!wearShipLook){fail("wardrobe_unavailable");return;}
        if(context_["profile"].toString().isEmpty()||args["profile"]!=context_["profile"]){fail("profile_changed");return;}
        if(method=="ship.looks"){
            const int offset=args["offset"].toInt(-1);
            if(args.size()!=2||offset<0){fail("invalid_page");return;}
            const auto looks=shipLooks();QJsonArray page;
            for(qsizetype i=offset;i<looks.size()&&page.size()<16;++i)page.append(looks[i]);
            const auto end=qsizetype(offset)+page.size();
            ok({{"items",page},{"next",end<looks.size()?int(end):-1}});return;
        }
        if(method=="ship.parts"){
            const int offset=args.contains("offset")?args["offset"].toInt(-1):0;
            if(!shipParts || args.size()!=(args.contains("offset")?4:3) || offset<0 || !args["recipe"].isObject() || !args["field"].isString()){fail("invalid_piece");return;}
            const QPointer<PlatformHost> host(this);const QPointer<QTcpSocket> target(socket);
            const auto channel=peer.playChannel;
            auto reply=[host,target,channel,args,id,offset]{
                if(!host || !target || !host->peers_.contains(target) || host->peers_[target].playChannel!=channel)return;
                const auto rows=host->shipParts(args["recipe"].toObject(),args["field"].toString());
                QJsonArray page;int end=offset;
                while(end<rows.size() && page.size()<24)page.append(rows[end++]);
                host->send(target,{{"id",id},{"result",QJsonObject{{"items",page},{"next",end<rows.size()?end:-1}}}});
            };
            if(offset==0 && refreshShipGarments)refreshShipGarments(reply);else reply();
            return;
        }
        const bool editing=args.contains("field")||args.contains("item");
        if((editing&&(!args["field"].isString()||!args["item"].isString()||args["field"].toString().isEmpty()))||
           args.size()!=(editing?5:3)||!args["id"].isString()||!args["recipe"].isObject()){fail("invalid_look");return;}
        const QPointer<PlatformHost> host(this);const QPointer<QTcpSocket> target(socket);
        wearShipLook(args["id"].toString(),args["recipe"].toObject(),args["field"].toString(),args["item"].toString(),[host,target,id](const QString& error){
            if(!host||!target)return;
            if(error.isEmpty())host->send(target,{{"id",id},{"result",QJsonObject{}}});
            else host->send(target,{{"id",id},{"error",QJsonObject{{"code",error}}}});
        });
        return;
    }
    if((method=="world.visit"||method.startsWith("bazaar.")||method.startsWith("workshop."))&&backend_) {
        const bool workshop=method.startsWith("workshop.");
        if(workshop&&!peer.shipWorkshop){fail("workshop_unavailable");return;}
        if(method=="bazaar.festival.attempt" && args["game"]=="golf_online"){fail("unsupported_method");return;}
        const bool dispatch = method=="workshop.corridor" || method=="workshop.spend" || method=="workshop.exchange" || method=="workshop.service" || method=="workshop.hail" || method=="workshop.flight" || method=="workshop.manifest" || method=="workshop.berth" || method=="workshop.freight";
        auto busy = method=="workshop.voyage" ? &Peer::voyageBusy : (dispatch ? &Peer::dispatchBusy : &Peer::playBusy);
        // A tailor opens the catalogue and the captain's wardrobe in the same frame.
        // Keep reads bounded independently of each other and of the write lock.
        if(peer.shipWorkshop && method=="bazaar.store")busy=&Peer::storeBusy;
        if(peer.shipWorkshop && (method=="workshop.get" || method=="workshop.garments"))busy=&Peer::inventoryBusy;
        if(peer.*busy){fail("service_busy");return;}
        peer.*busy=true;
        const QPointer<QTcpSocket> target(socket);const auto channel=peer.playChannel;const QPointer<PlatformHost> guard(this);
        auto reply=[this,guard,target,channel,id,busy](int status,QJsonObject result){
            if(!guard||!target||!peers_.contains(target)||peers_[target].playChannel!=channel)return;
            peers_[target].*busy=false;
            if(status>=200&&status<300)send(target,{{"id",id},{"result",result}});
            else send(target,{{"id",id},{"error",QJsonObject{{"code",result["code"].toString("backend_unavailable")}}}});
        };
        if(method=="world.visit") {
            // Only the shell supplies the friend list. No graph or token goes to a game.
            auto visit=args;
            visit.remove("friends");
            if(args["visibility"]=="friends" && worldFriends)visit["friends"]=worldFriends();
            backend_->bazaarRead(method,visit,std::move(reply));
        }
        else if(workshop)backend_->workshopRequest(method,args,std::move(reply));
        else if(method=="bazaar.checkout")backend_->marketCheckout(channel,args,std::move(reply));
        else backend_->bazaarRead(method,args,std::move(reply));
        return;
    }
    if((method=="trophies.list" || method=="trophies.collection") && backend_) {
        const bool collection=method=="trophies.collection";
        if(collection && !peer.shipWorkshop){fail("permission_denied");return;}
        if(peer.trophyBusy){fail("service_busy");return;}
        peer.trophyBusy=true;
        const QPointer<QTcpSocket> target(socket);
        const QPointer<PlatformHost> guard(this);
        const auto channel=peer.playChannel;
        backend_->readTrophies(collection?QString():peer.app,args,[this,guard,target,channel,id](int status,QJsonObject result){
            if(!guard || !target || !peers_.contains(target) || peers_[target].playChannel!=channel)return;
            peers_[target].trophyBusy=false;
            if(status==200)send(target,{{"id",id},{"result",result}});
            else send(target,{{"id",id},{"error",QJsonObject{{"code",result["code"].toString("trophies_unavailable")}}}});
        });return;
    }
    if(method.startsWith("play.")&&backend_) {
        if(peer.playBusy){fail("play_busy");return;}
        peer.playBusy=true;const QPointer<QTcpSocket> target(socket);const auto channel=peer.playChannel;const QPointer<PlatformHost> guard(this);
        const auto ticket=network_?network_->cupTicket():QString();
        backend_->playRequest(channel,peer.app,method,args,[this,guard,target,channel,id,ticket,method](int status,QJsonObject result){
            if(!guard||!target||!peers_.contains(target)||peers_[target].playChannel!=channel)return;
            peers_[target].playBusy=false;
            if(status>=200&&status<300){
                if(network_)network_->observeCupScore(peers_[target].app,ticket,method,result);
                send(target,{{"id",id},{"result",result}});
            }
            else send(target,{{"id",id},{"error",QJsonObject{{"code",result["code"].toString("backend_unavailable")}}}});
        });return;
    }
    if (method == "context.subscribe") { peer.subscribed = true; ok({{"context", snapshot()}}); return; }
    if (method == "context.unsubscribe") { peer.subscribed = false; ok({}); return; }
    if(method=="avatar.get"||method=="avatar.subscribe"||method=="avatar.unsubscribe") {
        if(!avatarAvailable_){fail("unsupported_method");return;}
        if(context_["profile"].toString().isEmpty()){fail("no_profile");return;}
        if(method=="avatar.unsubscribe"){peer.avatarSubscribed=false;ok({});return;}
        if(method=="avatar.subscribe")peer.avatarSubscribed=true;
        if(avatar_.isEmpty()){fail("avatar_not_ready");return;}
        auto descriptor=peer.avatarResource?avatar_:legacyAvatar(avatar_,peer.legacyAvatarCache);
        if(descriptor.contains("error")){fail(descriptor["error"].toString());return;}
        descriptor["profile"]=context_["profile"];
        ok({{"avatar",descriptor}});return;
    }
    if(method=="avatar.resolve") {
        if(!avatarAvailable_){fail("unsupported_method");return;}
        if(context_["profile"].toString().isEmpty()){fail("no_profile");return;}
        if(peer.avatarResolving||avatarJobs_>=4){fail("avatar_busy");return;}
        if(args.size()!=1||!args["recipe"].isObject()){fail("invalid_avatar_recipe");return;}
        auto cache=std::make_shared<QTemporaryDir>(QDir::tempPath()+"/trainer-avatar-peer-XXXXXX");
        if(!cache->isValid()){fail("avatar_cache_unavailable");return;}
        peer.avatarResolving=true;++avatarJobs_;
        auto* watcher=new QFutureWatcher<QJsonObject>(this);
        const QPointer<QTcpSocket> target(socket);
        connect(watcher,&QFutureWatcher<QJsonObject>::finished,this,[this,watcher,target,id,cache]{
            --avatarJobs_;
            const auto result=watcher->result();watcher->deleteLater();
            if(!target||!peers_.contains(target))return;
            auto& current=peers_[target];current.avatarResolving=false;
            if(result.contains("error"))send(target,{{"id",id},{"error",QJsonObject{{"code",result["error"]}}}});
            else {
                current.avatarCache=cache;
                // A renderable recipe is not an authenticated account/profile.
                const auto value=current.avatarResource?result:legacyAvatar(result,current.legacyRecipeCache);
                if(value.contains("error"))send(target,{{"id",id},{"error",QJsonObject{{"code",value["error"]}}}});
                else send(target,{{"id",id},{"result",QJsonObject{{"avatar",value}}}});
            }
        });
        const auto recipe=args["recipe"].toObject();
        watcher->setFuture(QtConcurrent::run([recipe,cache]{return AvatarAssets::resolveRecipe(recipe,cache->path());}));
        return;
    }
    if(network_&&(method.startsWith("activity.")||method.startsWith("network."))) {
        if(context_["profile"].toString().isEmpty()){fail("no_profile");return;}
        const bool joining=method=="activity.cup.join";
        const bool golfStatus=method=="activity.cup.status" && peer.app=="art.abysstail.pocket-golf";
        QJsonObject result;
        if(joining || golfStatus){
            if(golfStatus){
                const auto error=network_->request(peer.app,method,args,result);
                if(!error.isEmpty()){fail(error);return;}
                if(!result["entered"].toBool()){ok(result);return;}
            }
            if(!backend_ || (golfStatus && onlineCupEntry_.isEmpty())){fail("festival_ticket_required");return;}
            if(peer.playBusy){fail("service_busy");return;}
            peer.playBusy=true;
            const QPointer<QTcpSocket> target(socket);
            const QPointer<PlatformHost> guard(this);
            const auto channel=peer.playChannel;
            const auto match=network_->cupTicket();
            QJsonObject query{{"game","golf_online"}};
            if(golfStatus){query["ticket"]=onlineCupEntry_;query["index"]=0;query["x"]=0;query["y"]=0;}
            backend_->bazaarRead(joining?"bazaar.festival":"bazaar.festival.attempt",query,
                [this,guard,target,channel,id,joining,method,args,result,match](int status,QJsonObject offer) mutable {
                    if(!guard || !target || !peers_.contains(target) || peers_[target].playChannel!=channel)return;
                    auto& current=peers_[target];
                    current.playBusy=false;
                    QString error;
                    const auto round=offer["round"].toObject();
                    if(status!=200 || !network_ || round["id"].toString().isEmpty())error="festival_ticket_required";
                    else if(joining){
                        if(round["complete"].toBool())error="festival_ticket_required";
                        else {
                            error=network_->request(current.app,method,args,result);
                            if(error.isEmpty())onlineCupEntry_=round["id"].toString();
                        }
                    }else if(match!=network_->cupTicket() || !round["complete"].toBool())error="cup_closed";
                    if(error.isEmpty())send(target,{{"id",id},{"result",result}});
                    else send(target,{{"id",id},{"error",QJsonObject{{"code",error}}}});
                });
            return;
        }
        const auto error=network_->request(peer.app,method,args,result);
        if(error.isEmpty())ok(result);else fail(error);
        return;
    }
    if (method == "home.widget.select" && selectHomeWidget) {
        if(context_["profile"].toString().isEmpty()){fail("no_profile");return;}
        if(args["revision"].toString()!=QString::number(revision_)){fail("stale_context");return;}
        const auto widget=args["id"].toString();
        if(!identifier(widget)){fail("invalid_widget");return;}
        const auto error=selectHomeWidget(peer.app,widget);
        if(error.isEmpty())ok({{"id",widget}});else fail(error);
        return;
    }
    if (method == "widget.put") {
        if(permitsStartWidgets&&!permitsStartWidgets(peer.app)){fail("home_only_app");return;}
        if (context_["profile"].toString().isEmpty()) { fail("no_profile"); return; }
        if (args["revision"].toString() != QString::number(revision_)) { fail("stale_context"); return; }
        const auto widget = args["id"].toString();
        if (!identifier(widget) || args["title"].toString().trimmed().isEmpty()
            || args["title"].toString().size() > 64 || args["text"].toString().size() > 240) { fail("invalid_widget"); return; }
        if (!peer.widgets.contains(widget) && peer.widgets.size() >= 8) { fail("limit_reached"); return; }
        // Only declarative text + one activation, rendered by existing host UI.
        peer.widgets[widget] = QJsonObject{{"id", widgetKey(peer.app, widget)},
            {"title", args["title"].toString()}, {"text", args["text"].toString()}, {"external", true}};
        publishWidgets(); ok({{"id", widget}}); return;
    }
    if (method == "widget.remove") {
        peer.widgets.remove(args["id"].toString()); publishWidgets(); ok({}); return;
    }
    if (method == "goodbye") { ok({}); release(socket); return; }
    // Unbound services never return fixture success or launch a second stack.
    fail("unsupported_method");
}
void PlatformHost::publishWidgets() {
    QVariantList widgets;
    for (const auto& peer : peers_) for (auto i = peer.widgets.begin(); i != peer.widgets.end(); ++i)
        widgets.append(i.value().toObject().toVariantMap());
    std::sort(widgets.begin(), widgets.end(), [](const QVariant& a, const QVariant& b) {
        return a.toMap()["id"].toString() < b.toMap()["id"].toString();
    });
    dashboard_.setExternalWidgets(widgets);
}
void PlatformHost::refreshWidgetPolicy() {
    if(permitsStartWidgets)for(auto& peer:peers_)if(!permitsStartWidgets(peer.app))peer.widgets={};
    publishWidgets();
}
void PlatformHost::activate(const QString& key) {
    for (auto* socket : peers_.keys()) {
        const auto peer = peers_.value(socket);
        for (auto i = peer.widgets.begin(); i != peer.widgets.end(); ++i)
            if (widgetKey(peer.app, i.key()) == key) {
                send(socket, {{"event", "widget.activated"}, {"id", i.key()}, {"context", snapshot()}});
                return;
            }
    }
}
}
