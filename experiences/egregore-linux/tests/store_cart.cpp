// SPDX-License-Identifier: GPL-3.0-or-later
#include "../market_decision.h"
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

void testPlaza();
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    testPlaza();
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

// Cover private host decisions independently from the Godot layout fixtures.
struct Plaza {
    const QString place="00000000-0000-4000-8000-000000000003";
    const QString fruit="00000000-0000-4000-8000-000000000001";
    QString channel;
    int charged=0,selected=-1,asking=0,more=0;
    QVariantMap view;
    Reply pending;
    QJsonObject snapshot(){return {{"player_id","pilot"}};}
    bool inventoryConnected(){return true;}
    QVariantMap marketReview(){return view;}
    bool marketReviewOn(QString key){return key==channel;}
    void moreMarketItems(){++more;}
    void chooseMarketItem(int i){selected=i;}
    void confirmMarketListing(int price){asking=price;}
    void bazaarRead(QString name,QJsonObject args,Reply done){
        QJsonObject data{{"player_id","pilot"},{"payments_available",true}};
        if(name=="bazaar.world"){
            data["places"]=QJsonArray{QJsonObject{{"slot",2},{"id",place},{"tenant_id","seller"}}};
        }else{
            assert(name=="bazaar.listings" && args["place_id"]==place);
            data["items"]=QJsonArray{QJsonObject{{"id",fruit},{"revision","3"},{"seller_id","seller"},
                {"price",25},{"presentation",QJsonObject{{"title","Berry"}}}}};
        }
        done(200,data);
    }
    void marketCheckout(QString key,QJsonObject args,Reply done){
        assert(!pending && args["listing_id"]==fruit && args["slot"]==2 && args["revision"]=="3");
        assert(args["action"]=="buy" && args["price"]==25);
        pending=std::move(done);channel=key;
    }
    void answerMarketReview(bool ok){
        if(ok)++charged;
        if(!pending)return;
        auto done=std::move(pending);pending={};channel.clear();
        done(ok?200:409,{{"action","buy"},{"confirmed",ok}});
    }
};

void testPlaza(){
    Plaza p;
    QJsonObject state;
    Egregore::StoreCart<Plaza> order(p,[&](auto value){state=value;});
    QJsonObject line{{"kind","listing"},{"count",1},{"price",25},{"title","Berry"},{"offer",p.fruit},{"revision","3"}};
    QJsonObject quote{{"op","quote"},{"player","pilot"},{"id","berries"},{"slot",2}};
    auto ask=[&](QJsonArray items){quote["items"]=items;order.command(quote);};
    ask({line,line});assert(state["state"]=="failed");
    auto stale=line;stale["revision"]="2";ask({stale});assert(state["error"]=="offer_changed");
    stale=line;stale["price"]=5;ask({stale});assert(state["error"]=="offer_changed");
    auto pay=[&]{
        ask({line});assert(state["state"]=="ready" && state["total"]==25);
        order.command({{"id","berries"},{"op","buy"},{"token",state["token"]},{"total",25}});
    };
    pay();
    QVariantMap review{{"ready",true},{"action","buy"},{"subject","Berry"},{"price",25},{"slot",3}};
    assert(order.ownsReview(review) && !p.charged && state["state"]=="failed");
    pay();review["slot"]=2;
    assert(order.ownsReview(review));QCoreApplication::processEvents();
    assert(state["state"]=="done" && p.charged==1 && state["delivered"].toArray().first()==p.fruit);

    Egregore::MarketDecision<Plaza> desk(p,[&](auto value){state=value;});
    p.view={{"picker",true},{"action","list"},{"next","cursor"},{"items",QVariantList{QVariantMap{{"id","secret"},{"title","Berry"}}}}};
    desk.show(p.view,"pilot");
    assert(state["next"]==true && !state["items"].toArray().first().toObject().contains("id"));
    QJsonObject pick{{"ticket",state["ticket"]},{"op","pick"},{"index",1}};
    desk.answer(pick,"pilot");assert(p.selected==-1);
    pick["index"]=0;desk.answer(pick,"another");assert(p.selected==-1);
    desk.answer(pick,"pilot");assert(p.selected==0);
    p.view={{"ready",true},{"action","reprice"},{"subject","Berry"},{"price",25}};
    desk.show(p.view,"pilot");
    QJsonObject change{{"ticket",state["ticket"]},{"op","price"},{"price",0}};
    desk.answer(change,"pilot");assert(!p.asking);
    change["price"]=200;desk.answer(change,"pilot");assert(p.asking==200);
    change["price"]=300;desk.answer(change,"pilot");assert(p.asking==200);
    p.view=review;desk.show(review,"pilot");
    QJsonObject accept{{"ticket",state["ticket"]},{"op","confirm"}};
    p.view["price"]=26;desk.answer(accept,"pilot");assert(p.charged==1);
    desk.show(p.view,"pilot");desk.answer(accept,"pilot");assert(p.charged==1);
    accept["ticket"]=state["ticket"];desk.answer(accept,"pilot");desk.answer(accept,"pilot");
    assert(p.charged==2);
}
