// SPDX-License-Identifier: GPL-3.0-or-later
#include <QApplication>
#include <QBuffer>
#include <QImageReader>
#include <QJsonArray>
#include <QPixmap>
#include <QCryptographicHash>
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLabel>
#include <QLockFile>
#include <QMessageBox>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QProcess>
#include <QProgressBar>
#include <QPushButton>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTimer>
#include <QVBoxLayout>
#include "channel.h"
#include "launch_text.h"
#ifdef EGREGORE_ARMADA
#include <unistd.h>
#endif
#include <memory>

namespace {
constexpr int build = EGREGORE_BUILD;
using namespace Daily;
class Launcher final : public QWidget {
    const QString root=QCoreApplication::applicationDirPath();
    const Egregore::LaunchText &local;
    QNetworkAccessManager net;
    QTimer deadline;
    QLabel status;
    QPushButton play{local("Play now")};
    QProgressBar bar;
    QByteArray envelope,expected;
    QCryptographicHash sha{QCryptographicHash::Sha256};
    QSaveFile file;
    QString package;
    int targetBuild=0;
    qint64 received=0,total=0;
    bool done=false, fallbackPending=false;
    QNetworkReply *reply=nullptr;
    QLabel picture, edition, headline;
    QLabel *rows[3];
    void showPicture(const QJsonObject &news, const QByteArray &data) {
        if (data.size()!=news["size"].toInt() ||
            QCryptographicHash::hash(data,QCryptographicHash::Sha256).toHex()!=news["sha256"].toString().toLatin1()) return;
        QBuffer buffer;
        buffer.setData(data);
        buffer.open(QIODevice::ReadOnly);
        QImageReader reader(&buffer,"jpeg");
        const auto size=reader.size();
        if (!size.isValid() || size.width()>2048 || size.height()>1152) return;
        const auto image=reader.read();
        if (!image.isNull()) picture.setPixmap(QPixmap::fromImage(image).scaled(
            picture.size(),Qt::KeepAspectRatio,Qt::SmoothTransformation));
    }
    void showNews(const QJsonObject &news, int version, bool remote) {
        const auto lines=news["lines"].toArray();
        const auto title=news["title"].toString();
        const int length=news["size"].toInt();
        edition.setText(local(remote?"NEW IN DAILY  %1":"DAILY  %1").arg(version));
        picture.setText("✦     E G R E G O R E     ✦");
        headline.setText(local(remote?"Updating Egregore":"Welcome aboard"));
        for (auto row:rows) row->hide();
        if (news["build"].toInt()!=version || lines.size()<2 || lines.size()>3 ||
            title.isEmpty() || title.size()>68 || length<=0 || length>512*1024) return;
        QStringList original{title};
        for (const auto &line:lines) original.append(line.toString());
        const auto card=local.daily(version,original);
        headline.setText(card.first());
        for (int i=0;i<lines.size();++i) {
            rows[i]->setText(card.at(i+1).left(140));
            rows[i]->show();
        }
        if (!remote) {
            QFile image(root+"/game/title/news.jpg");
            if (image.open(QIODevice::ReadOnly)) showPicture(news,image.read(length+1));
            return;
        }
        // Artwork is optional. It has no access to the package stream or its timeout.
        QNetworkRequest request{QUrl(feed.left(feed.lastIndexOf('/')+1)+"news/"+QString::number(version)+".jpg")};
        request.setAttribute(QNetworkRequest::RedirectPolicyAttribute,QNetworkRequest::SameOriginRedirectPolicy);
        auto art=net.get(request);
        art->setReadBufferSize(length+1);
        QTimer::singleShot(6000,art,[art]{if (art->isRunning()) art->abort();});
        connect(art,&QNetworkReply::readyRead,art,[art,length]{
            if (art->bytesAvailable()>length) art->abort();
        });
        connect(art,&QNetworkReply::finished,this,[this,art,news,length]{
            art->deleteLater();
            if (!done && art->error()==QNetworkReply::NoError && art->bytesAvailable()==length)
                showPicture(news,art->read(length));
        });
    }
public:
    Launcher(const QString& storage, const Egregore::LaunchText &strings) : local(strings) {
        setWindowTitle("Egregore");
        setMinimumSize(760,398);
        setStyleSheet("QWidget{background:#091725;color:#faf6e9;font-size:14px}"
                      "QLabel{background:transparent}"
                      "QProgressBar{background:#213b49;border:0;border-radius:3px}"
                      "QProgressBar::chunk{background:#6ce4cd;border-radius:3px}"
                      "QPushButton{background:#83e3d1;color:#092434;border-radius:7px;font-weight:bold;padding:9px 19px}"
                      "QPushButton:hover{background:#bdfff2}");
        auto col=new QVBoxLayout(this);
        col->setContentsMargins(24,18,24,20);
        col->setSpacing(10);
        auto header=new QHBoxLayout;
        auto title=new QLabel("E G R E G O R E");
        title->setStyleSheet("font-size:26px;font-weight:bold");
        edition.setStyleSheet("color:#87e4d5;font-size:12px;font-weight:bold;letter-spacing:2px");
        header->addWidget(title);header->addStretch();header->addWidget(&edition);
        col->addLayout(header);
        auto card=new QHBoxLayout;
        card->setSpacing(20);
        picture.setFixedSize(352,198);
        picture.setAlignment(Qt::AlignCenter);
        picture.setStyleSheet("background:#10283a;color:#86dad1");
        card->addWidget(&picture);
        auto text=new QVBoxLayout;
        text->setSpacing(8);
        text->addStretch();
        headline.setStyleSheet("color:#ffd285;font-size:21px;font-weight:bold");
        headline.setTextFormat(Qt::PlainText);
        headline.setWordWrap(true);
        text->addWidget(&headline);
        for (auto &row:rows) {
            row=new QLabel;
            row->setStyleSheet("color:#d6e6eb;padding-left:10px;border-left:2px solid #317573");
            row->setTextFormat(Qt::PlainText);
            row->setWordWrap(true);
            text->addWidget(row);
        }
        text->addStretch();
        card->addLayout(text,1);
        col->addLayout(card);
        QFile story(root+"/game/title/news.json");
        if (story.open(QIODevice::ReadOnly))
            showNews(QJsonDocument::fromJson(story.read(8192)).object(), build, false);
        else showNews({},build,false);
        status.setStyleSheet("color:#a9d2df");
        status.setTextFormat(Qt::PlainText);
        status.setText(local("Checking for updates…"));
        col->addWidget(&status);
        bar.setFixedHeight(6);bar.setTextVisible(false);bar.setRange(0,0);
        col->addWidget(&bar);
        col->addSpacing(9);
        auto buttons=new QHBoxLayout();
        auto safe=new QPushButton(local("Compatibility mode"));
        safe->setStyleSheet("QPushButton{color:#a9e9e4;background:#193744} QPushButton:hover{background:#245366}");
        safe->setToolTip(local("Start this session in a smaller window with OpenGL and low detail"));
        buttons->addWidget(safe);buttons->addStretch();buttons->addWidget(&play);
        col->addLayout(buttons);
        connect(safe,&QPushButton::clicked,this,[this]{start(true);});
        connect(&play,&QPushButton::clicked,this,[this]{start();});
        deadline.setSingleShot(true);
        connect(&deadline,&QTimer::timeout,this,[this]{fallback("Network timeout");});
        package=storage+"/"+asset;
        QFile::remove(package);
        if (QCoreApplication::arguments().contains("--compatibility")) {
            status.setText(local("Starting in compatibility mode…"));
            QTimer::singleShot(0,this,[this]{start(true);});
        } else if (feed.isEmpty() || packages.isEmpty()) {
            bar.setRange(0,100);bar.setValue(100);
            status.setText(local("No newer release  ·  Starting installed build"));
            QTimer::singleShot(500,this,[this]{start();});
        } else fetch(indexUrl().toString());
    }
private:
    bool launch(const QString &path, const QStringList &args={}) {
#ifdef EGREGORE_ARMADA
        // Keep the game under the same Gamescope app supervisor.
        auto child=new QProcess(this);
        child->setWorkingDirectory(path);
        auto env=QProcessEnvironment::systemEnvironment();
        env.insert("EGREGORE_MANAGED_LAUNCH","1");
        child->setProcessEnvironment(env);
        child->setProcessChannelMode(QProcess::ForwardedErrorChannel);
        // Apps interprets an interval without any mapped window as Minimize.
        // Keep this one until Godot has actually drawn the title on the device.
        connect(child,&QProcess::readyReadStandardOutput,this,[this,child]{
            while(child->canReadLine())
                if(child->readLine().trimmed()=="egregore/first-frame") hide();
        });
        connect(child,&QProcess::finished,this,[this,child,path,args](int code,QProcess::ExitStatus result){
            child->deleteLater();
            if(result==QProcess::NormalExit && (code==72 || code==74)) {
                show();
                if(!launch(path,code==74 ? QStringList{"--compatibility"} : args))
                    QApplication::exit(1);
                return;
            }
            QApplication::exit(result==QProcess::NormalExit ? code : 1);
        });
        child->start(path+"/"+host,args);
        if (!child->waitForStarted(4000)) {child->deleteLater();return false;}
        QApplication::setQuitOnLastWindowClosed(false);
        for(auto button:findChildren<QPushButton*>())button->hide();
        status.setText(local("Opening Egregore…"));
        return true;
#else
        return QProcess::startDetached(path+"/"+host,args,path);
#endif
    }
    void start(bool compatibility=false) {
        if (done) return;
        done=true;
        deadline.stop();
        if (reply) reply->abort();
        QStringList args;
        if (compatibility) args << "--compatibility";
        if (launch(root,args)) {
#ifndef EGREGORE_ARMADA
            QApplication::quit();
#endif
        }
        else {
            status.setText(local("Game files missing. Reinstall Egregore."));
            for(auto button:findChildren<QPushButton*>())button->hide();
        }
    }
    void fallback(const QString &reason) {
        if (done || fallbackPending) return;
        fallbackPending=true;
        deadline.stop();
        if (reply) reply->abort();
        if (file.isOpen()) file.cancelWriting();
        bar.setRange(0,100);bar.setValue(0);
        status.setText(local("%1  ·  Starting installed version").arg(local(reason)));
        QTimer::singleShot(1400,this,[this]{start();});
    }
    void fetch(const QString &url) {
        QNetworkRequest req{QUrl(url)};
        req.setAttribute(QNetworkRequest::RedirectPolicyAttribute,QNetworkRequest::NoLessSafeRedirectPolicy);
        req.setMaximumRedirectsAllowed(5);
        reply=net.get(req);
        reply->setReadBufferSize(256*1024);
        deadline.start(total ? 30000 : 5000);
        connect(reply,&QNetworkReply::readyRead,this,[this]{
            auto chunk=reply->readAll();
            const auto statusCode=reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            if (statusCode>=300 && statusCode<400) return;
            if (!total) {
                if (envelope.size()+chunk.size()>16384) {reply->abort();return;}
                envelope+=chunk;
            } else {
                if (received+chunk.size()>total || file.write(chunk)!=chunk.size()) {reply->abort();return;}
                sha.addData(chunk);received+=chunk.size();
                bar.setValue(int(received*100/total));
                status.setText(local("Downloading  ·  %1 / %2 MB").arg(received/1000000).arg(total/1000000));
                deadline.start(30000);
            }
        });
        connect(reply,&QNetworkReply::finished,this,[this]{
            auto r=reply;reply=nullptr;r->deleteLater();deadline.stop();
            if (done || fallbackPending) return;
            if (r->error()!=QNetworkReply::NoError || r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt()!=200) {
                fallback("Update service unavailable");return;
            }
            if (total) {
                if (received!=total || sha.result().toHex()!=expected || !file.commit()) {
                    fallback("Package verification failed");return;
                }
                install();return;
            }
            auto release=verified(envelope);
            if (release.isEmpty()) {fallback("Invalid update signature");return;}
            int next=release["build"].toInt();
            bar.setRange(0,100);
            if (next<=build) {
                bar.setValue(100);
                status.setText(local(next==build ? "Up to date  ·  Starting game" : "No newer release  ·  Starting installed build"));
                QTimer::singleShot(500,this,[this]{start();});return;
            }
            targetBuild=next;
            showNews(release["news"].toObject(),next,true);
            auto item=release[platform].toObject();
            expected=item["sha256"].toString().toLatin1();total=item["size"].toInteger();
            file.setFileName(package);
            if (total<1 || total>2147483648LL || expected.size()!=64 || !file.open(QIODevice::WriteOnly)) {
                fallback("Update unavailable");return;
            }
            status.setText(local("Preparing update %1").arg(next));
            play.setText(local("Skip update"));
            fetch(packages+asset);
        });
    }
    void install() {
        status.setText(local("Updating Egregore…"));
        for(auto button:findChildren<QPushButton*>())button->hide();
#ifdef Q_OS_WIN
        if (!QProcess::startDetached(package,{"/S","/UPDATE"},QFileInfo(package).absolutePath())) {
            fallback("Could not run installer");return;
        }
        done=true;QApplication::quit();
#else
        // Extract on the same filesystem. No changes to the active tree before success.
        if(!QFileInfo(root+"/.egregore-bundle").isFile() || !QFileInfo(root+"/game/project.godot").isFile()) {
            fallback("Unmanaged install folder");return;
        }
        const auto parent=QFileInfo(root).absolutePath();
        auto stage=std::make_shared<QTemporaryDir>(parent+"/.egregore-XXXXXX");
        if (!stage->isValid()) {fallback("Install folder is read-only");return;}
        auto process=new QProcess(this);
        auto timeout=new QTimer(process);
        timeout->setSingleShot(true);
        connect(timeout,&QTimer::timeout,process,[process]{
            if (process->state()!=QProcess::NotRunning) process->kill();
        });
        timeout->start(180000);
        connect(process,&QProcess::errorOccurred,this,[this](auto error){
            if(error==QProcess::FailedToStart) fallback("Could not extract update");
        });
        connect(process,&QProcess::finished,this,[this,stage](int code,QProcess::ExitStatus result){
            const auto fresh=stage->filePath("Egregore"), old=stage->filePath("previous");
            QDir dir;
            QFile marker(fresh+"/.egregore-bundle");
#ifdef EGREGORE_ARMADA
            // Keep the device's ARM runtime and record helper local. Only the
            // signed game tree is replaced. Never follow arbitrary package links.
            for (const auto &name : {QString("godot"),QString("records")}) {
                auto target=QFileInfo(root+"/"+name).canonicalFilePath();
                if (target.isEmpty() || !QFile::link(target,fresh+"/"+name)) {
                    fallback("Armada runtime missing");return;
                }
            }
            if(!QFileInfo(fresh+"/launch").isExecutable() ||
               !QFileInfo(fresh+"/records/venv/bin/python").isExecutable()) {
                fallback("Armada package incomplete");return;
            }
#endif
            if (code!=0 || result!=QProcess::NormalExit || !marker.open(QIODevice::ReadOnly)
                || marker.read(32).trimmed()!=QByteArray::number(targetBuild)
                || !QFileInfo(fresh+"/game/title/main.tscn").isFile()
                || !QFileInfo(fresh+"/game/title/main.gd").isFile()
                || !QFileInfo(fresh+"/game/transit.tscn").isFile()
                || !QFileInfo(fresh+"/egregore").isExecutable()
#ifndef EGREGORE_ARMADA
                || !QFileInfo(fresh+"/Egregore").isExecutable()
#endif
                || !QFileInfo(fresh+"/egregore-launcher").isExecutable()
                || !QFileInfo(fresh+"/.egregore-bundle").isFile() || !QFileInfo(fresh+"/godot").isExecutable() || !QFileInfo(fresh+"/game/project.godot").isFile()
                || !dir.rename(root,old)) {fallback("Cannot install update");return;}
            const bool moved=dir.rename(fresh,root);
            if (!moved || !launch(root)) {
                if (moved) dir.rename(root,fresh);
                if (!dir.rename(old,root)) {stage->setAutoRemove(false);status.setText(local("Restore previous game from %1").arg(old));return;}
                fallback("Restored previous version");return;
            }
            QFile::remove(package);done=true;
#ifndef EGREGORE_ARMADA
            QApplication::quit();
#endif
        });
        process->start("/usr/bin/tar",{"-xzf",package,"-C",stage->path()});
#endif
    }
};
}
int main(int argc,char**argv) {
    QApplication app(argc,argv);
    app.setApplicationName("Egregore");
    const Egregore::LaunchText local;
    const auto data=QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    if(!QDir().mkpath(data)){
        QMessageBox::critical(nullptr,"Egregore",local("Cannot create game storage. Check your account permissions."));
        return 1;
    }
    QLockFile lock(data+"/launcher.lock");
    if(!lock.tryLock())return 1;
    QLockFile game(data+"/session.lock");
    if(!game.tryLock()){
        QMessageBox::information(nullptr,"Egregore",local("Egregore is already running or its storage is busy. Check the existing game window."));
        return 1;
    }
    game.unlock();
    Launcher ui(data,local);
    ui.show();
    const int result=app.exec();
#ifdef EGREGORE_ARMADA
    // Save & update must release the parent lock and keep the Apps process ID.
    if(result==73) {
        const auto path=QFile::encodeName(QCoreApplication::applicationDirPath()+"/egregore-launcher");
        lock.unlock();
        ::execl(path.constData(),path.constData(),static_cast<char*>(nullptr));
        QMessageBox::warning(nullptr,"Egregore",local("Reopen Egregore from Apps to update."));
        return 1;
    }
#endif
    return result;
}
