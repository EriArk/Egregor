// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QByteArray>
#include <QObject>
#include <QString>
#include <functional>
#include <memory>

namespace Egregore {

// All methods and the changed callback run on the caller's Qt event thread.
// The launcher keeps the engine alive (and its install lock held) while playing.
class Engine final : public QObject {
public:
    enum class State {
        Idle, Checking, Verifying, Available, Current, Downloading, Installing,
        Ready, Offline, Paused, Error
    };
    struct Status {
        State state = State::Idle;
        int installedBuild = 0, offeredBuild = 0;
        qint64 totalBytes = 0, downloadBytes = 0;
        qint64 doneBytes = 0, progressBytes = 0;
        qint64 requiredFreeBytes = 0, freeBytes = 0;
        QString path, code, error;
        bool playable = false, busy = false, canCancel = false;
    };

    // Only an installer can supply these compile-time pins. No file or
    // network response can introduce a new key or change the update origin.
    struct OfflineGame { QByteArray publicKey, indexSha256; };
    explicit Engine(QString root, QByteArray publicKeyPem, QObject *parent = nullptr,
                    OfflineGame offline = {}, QByteArray legacyDesktopKey = {});
    ~Engine() override;
    std::function<void(const Status&)> changed;
    Status status() const;
    QString executable() const;
    QString directory() const;

    void check();       // Verify local payload, then check the signed remote index.
    void install();     // Fetch missing blocks, resume or retry and activate.
    void repair();      // Recheck both local files and remote index, then install.
    void cancel();      // Pauses work; verified blocks already stored are retained.
    void uninstall();   // Remove managed game data only; success returns to Idle.

#ifdef EGREGORE_ENGINE_TEST
    void setTestOrigin(QString origin);  // HTTPS loopback only.
#endif
private:
    struct Impl;
    std::unique_ptr<Impl> impl;
};

} // namespace Egregore
