// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QJsonArray>
#include <QSet>
#include <QJsonObject>
#include <QVariantMap>
#include <QUuid>
#include <QTimer>
#include <functional>

namespace Egregore {
// Only the bundled game's private pipe may request or accept this quote.
// No SDK peer receives a capability to approve a checkout. Keep the existing
// account's per-item write-ahead record, receipt validation and recovery.
template<class Account>
class StoreCart : public QObject {
    Account &account;
    std::function<void(QJsonObject)> publish;
    QString owner, request, token;
    const QString channel=QUuid::createUuid().toString();
    QJsonArray lines, delivered;
    quint64 generation=0;
    bool sending=false;
    qint64 total=0;
    QString player() const {return account.snapshot()["player_id"].toString();}
    void emitState(QString state, QString error={}) {
        publish({{"id",request},{"state",state},{"token",token},{"total",total},
                 {"delivered",delivered},{"error",error},{"items",lines}});
    }
    void finish(QString error={}) {
        ++generation;
        sending=false;
        token.clear();
        emitState(error.isEmpty()?"done":"failed",error);
        lines={};
        request.clear();
    }
    bool collect(const QJsonArray &picks, const QJsonArray &stock) {
        QSet<QString> seen, clothing;
        for(auto pick:picks){
            const auto row=pick.toObject();
            const int count=row["count"].toInt();
            const auto id=row["offer"].toString();
            if(id.isEmpty() || id.size()>64 || seen.contains(id) || count<1 || count>9
               || lines.size()+count>24)return false;
            seen.insert(id);
            QJsonObject item;
            for(auto value:stock)if(value.toObject()["id"]==id){item=value.toObject();break;}
            const auto price=item["price"].toInt();
            const auto kind=item["kind"].toString();
            if(price<=0 || price!=row["price"].toInt() || item["owned"]==true ||
               item["title"]!=row["title"] || item.value("sku")!=row.value("sku") || item["kind"]!=row["kind"])return false;
            if(kind!="food" && kind!="upgrade" && kind!="material" && count!=1)return false;
            if(kind=="garment"){
                auto pieces=item["contents"].toArray();
                if(pieces.isEmpty())pieces.append(item["sku"]);
                for(auto piece:pieces){
                    const auto sku=piece.toString();
                    if(sku.isEmpty() || clothing.contains(sku))return false;
                    clothing.insert(sku);
                }
            }
            for(int n=0;n<count;++n){
                total+=price;
                lines.append(QJsonObject{{"offer",id},{"price",price},{"title",item["title"]}});
            }
        }
        return !lines.isEmpty() && total<=2147483647;
    }
    void next() {
        if(owner!=player() || !account.inventoryConnected()){finish("identity_changed");return;}
        if(delivered.size()==lines.size()){finish();return;}
        emitState("sending");
        const auto current=lines[delivered.size()].toObject();
        account.marketCheckout(channel,{{"action","store"},{"offer",current["offer"]},{"price",current["price"]}},
            [this,n=generation,current](int code,QJsonObject reply){
                if(n!=generation)return;
                if(code!=200 || reply["confirmed"]!=true || reply["action"]!="store"){
                    finish(reply["code"].toString("checkout_pending"));return;
                }
                delivered.append(current["offer"]);
                QTimer::singleShot(0,this,[this,n]{if(n==generation)next();});
            });
    }
public:
    StoreCart(Account &a,std::function<void(QJsonObject)> out):account(a),publish(std::move(out)){}
    void command(const QJsonObject &cmd){
        const auto id=cmd["id"].toString();
        if(id.isEmpty() || id.size()>64 || sending)return;
        if(cmd["op"]=="cancel" && id==request){finish("review_cancelled");return;}
        if(cmd["op"]=="buy"){
            if(token.isEmpty() || token!=cmd["token"].toString() || id!=request ||
               cmd["total"].toInteger()!=total)return;
            token.clear();sending=true;next();return;
        }
        if(cmd["op"]!="quote")return;
        const auto picks=cmd["items"].toArray();
        const auto n=++generation;
        owner=player();request=id;token.clear();total=0;lines={};delivered={};
        if(picks.isEmpty() || picks.size()>24 || owner.isEmpty() || owner!=cmd["player"].toString()){
            finish("invalid_offer");return;
        }
        account.bazaarRead("bazaar.store",{},[this,picks,n](int status,QJsonObject shop){
            if(generation!=n)return;
            if(status!=200 || owner!=player() || shop["player_id"]!=owner || shop["payments_available"]!=true){
                finish("market_closed");return;
            }
            if(shop["checkout_pending"]==true){finish("checkout_pending");return;}
            if(!collect(picks,shop["items"].toArray())){finish("offer_changed");return;}
            token=QUuid::createUuid().toString(QUuid::WithoutBraces);
            emitState("ready");
            QTimer::singleShot(90000,this,[this,n]{if(generation==n && !sending)finish("quote_expired");});
        });
    }
    bool ownsReview(const QVariantMap &view){
        if(!sending || !account.marketReviewOn(channel))return false;
        if(view.value("ready").toBool()){
            const auto line=lines[delivered.size()].toObject();
            const bool valid=owner==player() && view.value("action")=="store" && !view.value("retry").toBool()
                && view.value("price").toLongLong()==line["price"].toInteger()
                && view.value("subject").toString()==line["title"].toString();
            account.answerMarketReview(valid);
        }
        return true;
    }
};
}
