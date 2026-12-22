// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "channel.h"
#include <QFile>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QSaveFile>
#include <QTimer>

namespace Daily {
// A notification is advisory only. No download, replacement or restart from
// a timer. The session directory is private and removed when the host exits.
class Notice final {
    QNetworkAccessManager net;
    QTimer timer;
    int installed=0;
    int offered=0;
public:
    const QString path;
    Notice(const QString& root, const QString& file) : path(file) {
#if defined(Q_OS_LINUX) && defined(Q_PROCESSOR_ARM_64)
        // The desktop feed only offers x86-64. Local Armada builds launch directly.
        if (!QFile::exists(root+"/egregore-launcher")) return;
#endif
        QFile news(root+"/game/title/news.json");
        if (!news.open(QIODevice::ReadOnly)) return;
        installed=QJsonDocument::fromJson(news.read(4096)).object()["build"].toInt();
        if (installed<=0 || feed.isEmpty() || packages.isEmpty()) return;
        QObject::connect(&timer,&QTimer::timeout,&net,[this]{
            auto reply=net.get(QNetworkRequest(indexUrl()));
            reply->setReadBufferSize(16385);
            QTimer::singleShot(12000,reply,[reply]{if(reply->isRunning()) reply->abort();});
            QObject::connect(reply,&QNetworkReply::readyRead,reply,[reply]{
                if(reply->bytesAvailable()>16384) reply->abort();
            });
            QObject::connect(reply,&QNetworkReply::finished,&net,[this,reply]{
                reply->deleteLater();
                if(reply->error()==QNetworkReply::NoError &&
                   reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt()==200)
                    accept(verified(reply->read(16384)));
            });
        });
        timer.start(120000);
    }
    bool available() const {return offered>installed;}
    void accept(const QJsonObject& record) {
        int build=record["build"].toInt();
        auto item=record[platform].toObject();
        auto size=item["size"].toInteger();
        if(build<=installed || build<=offered || size<=0 || size>2147483648LL ||
           item["sha256"].toString().size()!=64) return;
        auto news=record["news"].toObject();
        auto title=news["build"].toInt()==build ? news["title"].toString().left(34) : QString();
        auto bytes=QJsonDocument(QJsonObject{{"build",build},{"title",title}}).toJson(QJsonDocument::Compact);
        QSaveFile file(path);
        if(file.open(QIODevice::WriteOnly) && file.write(bytes)==bytes.size() && file.commit())
            offered=build;
    }
};
}
