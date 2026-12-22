// SPDX-License-Identifier: GPL-3.0-or-later
// Supply the signed two-platform feed. No network or access to user data.
#include "../updates/notice.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <cassert>

int main(int argc,char** argv) {
    QCoreApplication app(argc,argv);
    QTemporaryDir root;
    assert(argc==2 && root.isValid());
    QFile feed(argv[1]);
    assert(feed.open(QFile::ReadOnly));
    auto data=feed.readAll();
    auto good=Daily::verified(data);
    auto build=good["build"].toInt();
    assert(build>1 && good.contains(Daily::platform));
    assert(QDir(root.path()).mkpath("game/title"));
    auto install=[&](int n){
        QFile f(root.filePath("game/title/news.json"));
        assert(f.open(QFile::WriteOnly));
        assert(f.write(QJsonDocument(QJsonObject{{"build",n}}).toJson())>0);
    };
    auto out=root.filePath("notice");
    install(build);
    Daily::Notice current(root.path(),out);
    current.accept(good);
    assert(!current.available() && !QFile::exists(out));
    install(build-1);
    Daily::Notice older(root.path(),out);
    auto broken=QJsonDocument::fromJson(data).object();
    broken["payload"]=QString::fromLatin1((Daily::decode(broken["payload"])+" ").toBase64());
    older.accept(Daily::verified(QJsonDocument(broken).toJson()));
    auto missing=good;
    missing.remove(Daily::platform);
    older.accept(missing);
    assert(!older.available() && !QFile::exists(out));
    older.accept(good);
    assert(older.available());
    QFile notice(out);
    assert(notice.open(QFile::ReadOnly));
    assert(QJsonDocument::fromJson(notice.readAll()).object()["build"].toInt()==build);
    notice.close();
    assert(notice.remove());
    older.accept(good);
    assert(!QFile::exists(out));
}
