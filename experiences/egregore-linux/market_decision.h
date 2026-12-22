// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QJsonObject>
#include <QUuid>
#include <QVariantMap>
#include <functional>

namespace Egregore {
// An answer is valid only for the exact host view presented in this game.
// SDK callers cannot submit decisions. No item IDs or inventory cursors are
// needed by the renderer, even for a paged selection.
template<class Account>
class MarketDecision {
    Account &account;
    std::function<void(QJsonObject)> publish;
    QVariantMap view;
    QString ticket, pilot;
public:
    MarketDecision(Account &a, std::function<void(QJsonObject)> out)
        : account(a), publish(std::move(out)) {}

    void show(const QVariantMap &current,const QString &owner) {
        const bool active=!owner.isEmpty() && !current.value("loading").toBool() &&
            (current.value("picker").toBool() || current.value("ready").toBool() ||
             current.value("inventory").toBool());
        if(!active){
            if(!ticket.isEmpty())publish({});
            view.clear();ticket.clear();pilot.clear();
            return;
        }
        if(current==view && owner==pilot && !ticket.isEmpty())return;
        view=current;pilot=owner;
        ticket=QUuid::createUuid().toString(QUuid::WithoutBraces);
        auto display=view;
        display.remove("revision");display.remove("art");
        display.insert("next",!view.value("next").toString().isEmpty());
        auto rows=view.value("items").toList();
        for(auto &item:rows){
            auto row=item.toMap();
            row.remove("id");row.remove("art");
            item=row;
        }
        display.insert("items",rows);
        display.insert("ticket",ticket);
        publish(QJsonObject::fromVariantMap(display));
    }

    void answer(const QJsonObject &message,const QString &owner) {
        if(ticket.isEmpty() || message["ticket"]!=ticket || owner!=pilot ||
           view!=account.marketReview() || !account.inventoryConnected())return;
        const auto op=message["op"].toString();
        const auto action=view.value("action").toString();
        const bool picker=view.value("picker").toBool();
        const bool asking=!view.value("retry").toBool() &&
            (action=="list" || action=="reprice" || action=="weekly");
        const int index=message["index"].toInt(-1);
        const int price=message["price"].toInt();
        const bool select=picker && op=="pick" && index>=0 &&
                          index<view.value("items").toList().size();
        const bool more=picker && op=="more" && !view.value("next").toString().isEmpty();
        const bool confirm=view.value("ready").toBool() && !picker &&
            (asking ? op=="price" && price>0 : op=="confirm");
        if(op!="back" && !select && !more && !confirm)return;
        show({},{}); // invalidate first, even for a synchronous backend reply
        if(select)account.chooseMarketItem(index);
        else if(more)account.moreMarketItems();
        else if(confirm && asking)account.confirmMarketListing(price);
        else account.answerMarketReview(confirm);
    }
};
}
