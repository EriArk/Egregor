// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "features/accounts/BackendAccount.h"
#include "field_friends.h"
#include "platform/storage/EncryptedCredentials.h"
#include "platform/storage/KeychainRequest.h"
#include <QCryptographicHash>
#include <QJsonDocument>
#include <QPointer>
#include <QRegularExpression>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTimer>
#include <QUuid>

// Only the standalone game's own approved Fluxer session can cross this
// private child channel. No OctoFox bearer, shell account or general SDK RPC.
class FluxerPass final : public QObject {
    using Reply=std::function<void(QJsonObject)>;
    using Vault=trainer::KeychainRequest;
    trainer::BackendAccount& account;
    QTcpServer server;
    FieldFriends friends;
    const QString challenge=QUuid::createUuid().toString(QUuid::WithoutBraces);
    trainer::EncryptedCredentials sealed;
    QByteArray pending;
    QString pendingId;
    bool busy=false;
    QString owner() const {
        return account.inventoryConnected()?account.profileIdentity({},{}).value("subject").toString():QString();
    }
    static QString key(const QString &id) {
        return QString::fromLatin1(QCryptographicHash::hash(("egregore-field-v1:"+id).toUtf8(),QCryptographicHash::Sha256).toHex());
    }
    void store(const QString &id,Vault::Operation action,QByteArray bytes,Reply reply) {
        if(id.isEmpty() || busy){reply({});return;}
        busy=true;
        auto finish=[this,action,id,reply](bool ok,QByteArray data){
            busy=false;
            QJsonObject value{{"ok",ok}};
            if(ok && action==Vault::Read && owner()==id && !data.isEmpty())
                value["session"]=QString::fromUtf8(data);
            reply(value);
        };
        const auto name=key(id);
        if(trainer::EncryptedCredentials::available()){
            if(action==Vault::Read)sealed.read(name,finish);
            else if(action==Vault::Write)sealed.write(name,bytes,finish);
            else finish(trainer::EncryptedCredentials::remove(name),{});
        } else Vault::run("Egregore.Field",name,action,bytes,this,
            [finish](int error,QByteArray data){finish(error==0,data);});
    }
    void dispatch(const QJsonObject& request,Reply reply) {
        if(request["proof"]!=challenge){reply({});return;}
        const auto id=owner(), action=request["action"].toString();
        if(action=="friends"){
            reply({{"ok",friends.accept(id,request)}});
            return;
        }
        if(action=="read" && !id.isEmpty()) {
            if(id==pendingId && !pending.isEmpty()){reply({{"session",QString::fromUtf8(pending)}});return;}
            store(id,Vault::Read,{},reply);return;
        }
        if(action=="forget" && !id.isEmpty()){forget();reply({{"ok",true}});return;}
        auto proposed=request["subject"].toString();
        auto ticket=request["session"].toString().toUtf8();
        static const QRegularExpression valid("^[1-9][0-9]{0,19}$");
        if(!valid.match(proposed).hasMatch() || ticket.isEmpty() || ticket.size()>4096 ||
           ticket.contains('\n') || ticket.contains('\r') || ticket.contains('\0')){reply({});return;}
        if(action=="link" && id==proposed) {
            pendingId=id;pending=ticket;
            store(id,Vault::Write,ticket,reply);return;
        }
        if(action!="login" || !id.isEmpty() || account.loginState()!="signed_out"){reply({});return;}
        pendingId=proposed;pending=ticket;
        account.socialCredential=[this](QString expected,auto done){
            done(expected==pendingId?pending:QByteArray{});
        };
        account.setSocialConnection(pendingId,true);
        reply({{"ok",true}});
    }
public:
    explicit FluxerPass(trainer::BackendAccount& backend):account(backend) {
        connect(&account,&trainer::BackendAccount::changed,this,[this]{
            if(!account.inventoryConnected())friends.clear();
            if(!account.socialCredential || pendingId.isEmpty() || owner()!=pendingId)return;
            // The backend verified the subject too. Persist only after that.
            account.socialCredential={};
            store(pendingId,Vault::Write,pending,[](auto){});
        });
        connect(&server,&QTcpServer::newConnection,this,[this]{
            while(auto socket=server.nextPendingConnection()) {
                socket->setReadBufferSize(20480); // 512 quoted IDs of up to 32 digits plus the envelope.
                connect(socket,&QTcpSocket::disconnected,socket,&QObject::deleteLater);
                QTimer::singleShot(10000,socket,&QTcpSocket::abort);
                connect(socket,&QTcpSocket::readyRead,this,[this,socket]{
                    if(!socket->canReadLine() || socket->property("handled").toBool())return;
                    socket->setProperty("handled",true);
                    auto request=QJsonDocument::fromJson(socket->readLine()).object();
                    dispatch(request,[s=QPointer<QTcpSocket>(socket)](QJsonObject reply){
                        if(!s)return;
                        s->write(QJsonDocument(reply).toJson(QJsonDocument::Compact)+"\n");
                        s->disconnectFromHost();
                    });
                });
            }
        });
    }
    QString start() {
        if(!server.listen(QHostAddress::LocalHost,0))return {};
        return QString::number(server.serverPort())+":"+challenge;
    }
    QJsonArray worldFriends() const { return friends.current(owner()); }
    void forget(){
        friends.clear();
        pending.clear();pendingId.clear();account.socialCredential={};
        account.setSocialConnection({},false);
        store(owner(),Vault::Remove,{},[](auto){});
    }
};
