// SPDX-License-Identifier: GPL-3.0-or-later
#include "../store_cart.h"
#include <QCoreApplication>
#include <cassert>

using Reply=std::function<void(int,QJsonObject)>;
struct Counter {
    int charges=0;
    QString channel,player="pilot";
    Reply reply;
    QJsonObject offer{{"id","plate"},{"price",10},{"sku","steak"},{"kind","food"},{"title","Lunch"}};
    QJsonObject snapshot(){return {{"player_id",player}};}
    bool inventoryConnected(){return true;}
    void bazaarRead(QString,QJsonObject,Reply answer){
        answer(200,{{"player_id",player},{"payments_available",true},{"items",QJsonArray{offer}}});
    }
    bool marketReviewOn(QString key){return key==channel;}
    void marketCheckout(QString key,QJsonObject args,Reply done){
        assert(args["offer"]=="plate" && args["price"]==10 && !reply);
        channel=key;
        reply=std::move(done);
    }
    void answerMarketReview(bool ok){
        if(ok)++charges;
        channel.clear();
        auto done=std::move(reply);
        reply={};
        done(ok?200:409,{{"action","store"},{"confirmed",ok},{"code","offer_changed"}});
    }
};

int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    Counter counter;
    QJsonObject state;
    Egregore::StoreCart<Counter> cart(counter,[&](auto message){state=message;});
    auto plate=counter.offer;
    plate["offer"]=plate.take("id");plate["count"]=2;
    QJsonObject quote{{"op","quote"},{"id","test"},{"player","pilot"},{"items",QJsonArray{plate}}};
    QJsonObject pay{{"op","buy"},{"id","test"},{"total",20},{"token","wrong"}};
    QVariantMap view{{"action","store"},{"subject","Lunch"},{"price",10},{"ready",true}};
    cart.command(quote);
    assert(state["state"]=="ready" && !counter.reply);
    cart.command(pay);
    assert(!counter.reply);
    pay["token"]=state["token"];
    cart.command({{"op","cancel"},{"id","test"}});
    cart.command(pay);
    assert(!counter.reply);
    counter.offer["price"]=11;
    cart.command(quote);
    assert(state["state"]=="failed" && !counter.reply);
    counter.offer["price"]=10;
    cart.command(quote);
    pay["token"]=state["token"];
    cart.command(pay);cart.command(pay);
    auto channel=counter.channel;
    counter.channel="other SDK caller";
    assert(!cart.ownsReview(view) && !counter.charges);
    counter.channel=channel;
    assert(cart.ownsReview(view));
    QCoreApplication::processEvents();
    view["price"]=12;
    assert(cart.ownsReview(view) && counter.charges==1);
    assert(state["state"]=="failed" && state["delivered"].toArray().size()==1);
    cart.command(pay);
    assert(!counter.reply);
    view["price"]=10;
    cart.command(quote);pay["token"]=state["token"];cart.command(pay);
    counter.player="other";
    assert(cart.ownsReview(view) && counter.charges==1);
    counter.player="pilot";
    cart.command(quote);pay["token"]=state["token"];cart.command(pay);
    for(int i=0;i<2;i++){
        assert(cart.ownsReview(view));
        QCoreApplication::processEvents();
    }
    assert(state["state"]=="done" && counter.charges==3);
    cart.command(pay);
    assert(!counter.reply);
}
