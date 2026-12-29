// SPDX-License-Identifier: GPL-3.0-or-later
// Test-only console client. Always run with a temporary signing key and loopback TLS.
#include "../engine.h"
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkProxy>
#include <QSslConfiguration>
#include <QSslSocket>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <cstdio>

using Egregore::Engine;
using State = Engine::State;

static QString name(State state) {
    switch (state) {
    case State::Idle: return "Idle";
    case State::Checking: return "Checking";
    case State::Verifying: return "Verifying";
    case State::Available: return "Available";
    case State::Current: return "Current";
    case State::Downloading: return "Downloading";
    case State::Installing: return "Installing";
    case State::Ready: return "Ready";
    case State::Offline: return "Offline";
    case State::Paused: return "Paused";
    case State::Error: return "Error";
    }
    qFatal("Invalid state");
}

static QByteArray load(const QString &path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) qFatal("Cannot read test key/cert");
    return file.readAll();
}

int main(int argc, char *argv[]) {
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    if (args.size() < 6 || QUrl(args[4]).host() != "127.0.0.1" || !args[4].endsWith('/')
        || QUrl(args[4]).scheme() != "https" || !QSslSocket::supportsSsl()) return 2;
    QNetworkProxy::setApplicationProxy(QNetworkProxy::NoProxy);
    auto tls = QSslConfiguration::defaultConfiguration();
    tls.setCaCertificates(QSslCertificate::fromData(load(args[3]), QSsl::Pem));
    QSslConfiguration::setDefaultConfiguration(tls);
    const auto publicKey = load(args[2]);
    Engine::OfflineGame bundle;
    QByteArray previous;
#ifdef EGREGORE_TEST_ARMADA
    // Simulate an installer's two compile-time pins, confined to this test
    // executable. The production launcher never reads a pin from disk.
    if (QFile::exists(args[1] + "/test.pub"))
        bundle = {load(args[1] + "/test.pub"), load(args[1] + "/test.sha")};
#else
    if (QFile::exists(args[1] + "/previous.pub"))
        previous = load(args[1] + "/previous.pub");
#endif
    Engine launcher(args[1], publicKey, nullptr, bundle, previous), contender(args[1], publicKey);
    launcher.setTestOrigin(args[4]);
    contender.setTestOrigin(args[4]);
    auto commands = args.mid(5);
    QJsonArray steps;
    QString command;
    Engine *active = &launcher;
    QTimer deadline;
    deadline.setSingleShot(true);
    QObject::connect(&deadline, &QTimer::timeout, &app, [&] { app.exit(3); });
    auto next = [&] {
        if (commands.isEmpty()) { app.quit(); return; }
        steps = {};
        command = commands.takeFirst();
        active = command == "contender" ? &contender : &launcher;
        if (command == "check" || command == "contender") active->check();
        else if (command == "repair") active->repair();
        else if (command == "uninstall") active->uninstall();
        else active->install();
        if (!active->status().busy) qFatal("Operation not started");
        if (command == "double") active->uninstall();
        deadline.start(300000);
    };
    auto observe = [&](const Engine::Status &s) {
        if (QThread::currentThread() != app.thread() || active->status().state != s.state ||
            s.doneBytes < 0 || s.doneBytes > s.progressBytes || (s.canCancel && !s.busy) ||
            (s.canCancel && command == "uninstall") ||
            (s.playable && (active->directory().isEmpty() || active->executable().isEmpty())) ||
            (!s.playable && (!active->directory().isEmpty() || !active->executable().isEmpty())))
            qFatal("Engine callback invariant");
        if (steps.isEmpty() || steps.last().toString() != name(s.state)) steps.append(name(s.state));
        if (s.busy) {
            if (s.state == State::Downloading && command == "pause" &&
                !QDir(s.path + "/runtime/objects").entryList(QDir::Files).isEmpty()) active->cancel();
            if (s.state == State::Installing && command == "pause-write") active->cancel();
            if (s.state == State::Downloading && command == "close") app.quit();
            return;
        }
        deadline.stop();
        QJsonObject record{{"state", name(s.state)}, {"code", s.code}, {"message", s.error},
                           {"installed", s.installedBuild}, {"offered", s.offeredBuild},
                           {"executable", active->executable()}, {"directory", active->directory()},
                           {"total", s.totalBytes}, {"download", s.downloadBytes},
                           {"needed", s.requiredFreeBytes}, {"free", s.freeBytes},
                           {"playable", s.playable}, {"steps", steps}};
        const auto line = QJsonDocument(record).toJson(QJsonDocument::Compact);
        std::puts(line.constData());
        std::fflush(stdout);
        QTimer::singleShot(0, &app, next);
    };
    launcher.changed = observe;
    contender.changed = observe;
    QTimer::singleShot(0, &app, next);
    return app.exec();
}
