// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QTimer>
#include <utility>

namespace Egregore {
// A reader or scanner can briefly lock the current file on Windows.
// Never lose the final frame of an edit or overwrite it with an older retry.
class TitleState {
public:
    explicit TitleState(QString path) : path_(std::move(path)) {
        retry_.setSingleShot(true);
        QObject::connect(&retry_,&QTimer::timeout,&retry_,[this]{flush();});
    }
    void submit(const QJsonObject& view) {
        pending_=QJsonDocument(view).toJson(QJsonDocument::Compact);
        flush();
    }
private:
    void flush() {
        QSaveFile file(path_);
        if(file.open(QIODevice::WriteOnly) && file.write(pending_)==pending_.size() && file.commit()) {
            retry_.stop();
            pending_.clear();
            return;
        }
        if(!retry_.isActive()) {
            if(retry_.interval()==0)qWarning("Retrying Egregore title update");
            retry_.start(150);
        }
    }
    const QString path_;
    QByteArray pending_;
    QTimer retry_;
};
}
