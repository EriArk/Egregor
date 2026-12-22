#pragma once
#include <QObject>
#include <QJsonObject>
#include <QJsonArray>
#include <QTcpServer>
#include <QHash>
#include <QPointer>
#include <memory>
#include <functional>

class QLockFile;
class QTcpSocket;
class QTemporaryDir;
namespace trainer {
class ControlsDashboard;
class SdkNetworkPort;
class BackendAccount;
struct LegacyAvatarCache;

// Local, optional app-to-host API. This bridge exposes only the services that
// are actually bound here; it owns neither game execution nor application data.
class PlatformHost final : public QObject {
    Q_OBJECT
public:
    explicit PlatformHost(ControlsDashboard&, QObject* parent = nullptr);
    ~PlatformHost() override;
    static QString defaultEndpoint();
    bool start(const QString& endpointFile, QString* error = nullptr);
    void stop();
    void setContext(const QJsonObject& context);
    void notifyLifecycle(const QString& event);
    void setNetwork(SdkNetworkPort*);
    void setBackend(BackendAccount*);
    void setAvatar(const QJsonObject& descriptor, bool available);
    QJsonObject context() const { return context_; }
    // Returns an SDK error code, or empty on selection. Unbound hosts omit capability.
    std::function<QString(const QString& app,const QString& widget)> selectHomeWidget;
    std::function<bool(const QString&)> takeShipLaunchKey;
    std::function<void(QString,QString,QByteArray,std::function<void(QString)>)> saveShipPhoto;
    std::function<bool(const QString& app)> permitsStartWidgets;
    std::function<QJsonArray()> worldFriends;
    std::function<QJsonArray()> shipLooks;
    std::function<void(std::function<void()>)> refreshShipGarments;
    std::function<QJsonArray(const QJsonObject&,const QString&)> shipParts;
    std::function<void(const QString&,const QJsonObject&,const QString&,const QString&,std::function<void(QString)>)> wearShipLook;
    void refreshWidgetPolicy();
private:
    struct Peer {
        QByteArray input;
        QString app;
        bool authenticated = false, subscribed = false;
        bool avatarSubscribed = false;
        bool avatarResource = false;
        std::shared_ptr<LegacyAvatarCache> legacyAvatarCache, legacyRecipeCache;
        bool avatarResolving = false;
        bool photoPending = false;
        bool shipWorkshop = false;
        bool playBusy = false;
        bool storeBusy = false;
        bool inventoryBusy = false;
        bool voyageBusy = false;
        bool dispatchBusy = false;
        bool trophyBusy = false;
        QString playChannel;
        std::shared_ptr<QTemporaryDir> avatarCache;
        QJsonObject widgets;
    };
    ControlsDashboard& dashboard_;
    QTcpServer server_;
    QHash<QTcpSocket*, Peer> peers_;
    std::unique_ptr<QLockFile> lock_;
    QString endpoint_, token_, instance_;
    QString onlineCupEntry_;
    QJsonObject context_;
    QJsonObject avatar_;
    bool avatarAvailable_ = false;
    QPointer<SdkNetworkPort> network_;
    QPointer<BackendAccount> backend_;
    quint64 revision_ = 0;
    int avatarJobs_ = 0;
    void accept();
    void read(QTcpSocket*);
    void request(QTcpSocket*, const QJsonObject&);
    void send(QTcpSocket*, const QJsonObject&);
    void release(QTcpSocket*);
    void publishWidgets();
    void activate(const QString&);
    QJsonObject snapshot() const;
};
}
