// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QElapsedTimer>
#include <QJsonArray>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSet>

// Only the private child bridge can refresh this short-lived allowlist.
// The general SDK still discards any caller-supplied "friends" property.
class FieldFriends {
    QString subject;
    QJsonArray ids;
    QElapsedTimer age;
    qint64 serial=0;
public:
    void clear() { subject.clear(); ids={}; age.invalidate(); }

    bool accept(const QString &owner,const QJsonObject &request) {
        const auto tick=request.value("serial").toInteger();
        if(owner.isEmpty() || request.value("subject")!=owner || tick<=serial)return false;
        serial=tick;
        clear();
        const auto peers=request.value("friends");
        if(!peers.isArray() || peers.toArray().size()>512)return false;
        static const QRegularExpression valid("\\A[0-9]{1,32}\\z");
        QSet<QString> seen;
        for(const auto &item:peers.toArray()){
            const auto id=item.toString();
            if(!valid.match(id).hasMatch() || id==owner || seen.contains(id))return false;
            seen.insert(id);
        }
        ids=peers.toArray();
        subject=owner;
        age.start();
        return true;
    }

    QJsonArray current(const QString &owner) const {
        if(!age.isValid() || age.elapsed()>=25000 || owner!=subject)return {};
        return ids;
    }
};
