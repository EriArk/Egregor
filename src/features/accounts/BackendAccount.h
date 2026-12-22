#pragma once
#include "platform/storage/EncryptedCredentials.h"
#include <QJsonObject>
#include <QJsonArray>
#include <QDateTime>
#include <QNetworkAccessManager>
#include <QTcpServer>
#include <QTimer>
#include <QUrl>
#include <QLockFile>
#include <memory>

namespace trainer {
// Owns backend credentials. QML and SDK receive presentation/identity only.
class BackendAccount final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString loginState READ loginState NOTIFY changed)
    Q_PROPERTY(QVariantMap marketReview READ marketReview NOTIFY changed)
    Q_PROPERTY(QString actionLabel READ actionLabel NOTIFY changed)
    Q_PROPERTY(QString detail READ detail NOTIFY changed)
    Q_PROPERTY(QVariantMap onlineProfile READ onlineProfile NOTIFY changed)
    Q_PROPERTY(QVariantMap progression READ progression NOTIFY changed)
    Q_PROPERTY(QString rewardStatus READ rewardStatus NOTIFY changed)
    Q_PROPERTY(QString rewardActionLabel READ rewardActionLabel NOTIFY changed)
    Q_PROPERTY(QVariantMap shop READ shop NOTIFY changed)
    Q_PROPERTY(QVariantMap outfits READ outfits NOTIFY changed)
    Q_PROPERTY(QVariantMap prizes READ prizes NOTIFY changed)
    Q_PROPERTY(QString profileAppearance READ profileAppearance NOTIFY changed)
    Q_PROPERTY(QVariantMap support READ support NOTIFY changed)
public:
    using Reply = std::function<void(int,QJsonObject)>;
    struct Services {
        std::function<void(QByteArray,QString,QJsonObject,QByteArray,Reply)> request;
        std::function<void(QString,std::function<void(bool,QByteArray)>)> read;
        std::function<void(QString,QByteArray,std::function<void(bool)>)> write;
        std::function<bool(QUrl)> openBrowser;
        std::function<QByteArray(QString)> readCommerce;
        std::function<bool(QString,QByteArray)> writeCommerce;
        bool bazaarDevelopmentPayments=false; // Isolated fixtures only; never enabled by production.
    };
    explicit BackendAccount(QObject* parent=nullptr);
    ~BackendAccount() override;
    // Test seams set before configure; production origin is fixed, never SDK-supplied.
    void setServices(Services value) { services_=std::move(value); }
    void setBrowserOpener(std::function<bool(QUrl)> open) { services_.openBrowser=std::move(open); }
    void browserFailed(const QString& message) { if(supportPending_)finishSupport(message);else if(state_=="waiting")fail(message); }
    std::function<QString()> loginGuard;
    void configure(const QString& owner);
    void setSocialSubject(const QString& subject);
    void setSocialConnection(const QString& subject,bool connected);
    std::function<void(QString,std::function<void(QByteArray)>)> socialCredential;
    std::function<void(QJsonObject,std::function<void(bool)>)> restoreProfile;
    // Standalone Egregore only. A local pilot gets no online identity or grants.
    std::function<bool(QJsonObject)> restoreLocalPilot;
    QVariantMap onlineProfile() const;
    Q_INVOKABLE void editNickname();
    void saveNickname(const QString& name);
    void publishSelectedAvatar(const QJsonObject& recipe);
    bool avatarRetryWaiting() const { return avatarIntent_ && avatarRetry_.isActive(); }
    void retrySelectedAvatar();
    bool avatarPending() const { return avatarIntent_ && (avatarBusy_ || avatarRetry_.isActive() || needsAvatar_ || publicAvatar_!=publishedAvatar_); }
    QJsonObject snapshot() const;
    QVariantMap profileIdentity(const QVariantMap& social, const QString& localName) const;
    QString loginState() const { return state_; }
    QString actionLabel() const;
    QString detail() const { return detail_; }
    Q_INVOKABLE void activate();
    void cancel();
    // Fixed, host-mediated game API. No caller-supplied URL or credential export.
    void readTrophies(const QString& game,const QJsonObject& args,Reply done);
    void playRequest(const QString& channel,const QString& app,const QString& method,QJsonObject args,Reply done);
    void closePlay(const QString& channel);
    // Composition supplies the current owner's saved SDK recipe; games cannot write it.
    void setPublicAvatar(const QString& owner,const QJsonObject& recipe);
    // Shell-only public projection. Never gives a credential or arbitrary URL to QML/SDK.
    void viewProfile(QString player,QString subject,QString before,Reply done);
    void profileSharing(QJsonObject update,Reply done);
    void publishProfileFavorites(QJsonArray games,QString revision,Reply done);
    // Private read-only collectible projection; no caller-chosen URL or owner.
    void readInventory(QString before,QString revision,Reply done);
    QString verifiedSocialPlayer() const {
        return inventoryConnected() && socialConnected_ && !subject_.isEmpty() && subject_==socialSubject_ ? player_ : QString();
    }
    bool inventoryConnected() const { return state_=="connected" && !player_.isEmpty(); }
    QVariantMap progression() const;
    QString rewardStatus() const { return rewardStatus_; }
    QString rewardActionLabel() const;
    // Current owner's credential and game locators, never stored in presentation.
    std::function<QJsonObject()> rewardSource;
    void refreshProgression(bool sync=true);
    void activateRewards();
    void copyRewardChallenge();
    QVariantMap shop() const;
    QVariantMap bazaarAccount() const;
    void rentBazaarPlace(QJsonObject place,QString bazaar);
    void finishRental(int status,QJsonObject result);
    void reviewBazaarPurchase(bool stall=false);
    void resolveBazaarPurchase();
    void workshopRequest(const QString& method,QJsonObject args,Reply done);
    void workshopPulse(const QString& session);
    QVariantMap marketReview() const;
    bool marketReviewOn(const QString &channel) const { return !channel.isEmpty() && marketChannel_==channel; }
    void marketCheckout(QString channel, QJsonObject args, Reply done);
    void closeMarketReview(const QString& channel);
    Q_INVOKABLE void chooseMarketItem(int index);
    Q_INVOKABLE void moreMarketItems();
    Q_INVOKABLE void confirmMarketListing(int askingPrice);
    Q_INVOKABLE void answerMarketReview(bool confirm);
    void bazaarRead(const QString& method,QJsonObject args,Reply done);
    void bazaarRequest(const QString& action,QJsonObject args,Reply done);
    QString profileAppearance() const;
    Q_INVOKABLE void refreshShop();
    Q_INVOKABLE void selectShopItem(int index);
    Q_INVOKABLE void activateShopItem();
    Q_INVOKABLE void confirmPurchase();
    Q_INVOKABLE void cancelPurchaseReview();
    QVariantMap outfits() const;
    void reviewOutfitSlot();
    void saveOutfit(const QString& id,const QString& name,const QJsonObject& recipe,const QString& revision);
    bool queueOutfit(const QString& id,const QString& name,const QJsonObject& recipe,const QString& revision,const QJsonObject& wardrobe={});
    QJsonObject wardrobeState() const { return wardrobeState_; }
    bool storeWardrobeState(const QJsonObject&);
    void resolveOutfitConflict(const QString& id,bool keepLocal);
    QVariantMap prizes() const;
    Q_INVOKABLE void refreshPrizes(bool earlier=false);
    Q_INVOKABLE void selectPrize(int index);
    Q_INVOKABLE void celebratePrizes();
    Q_INVOKABLE void closeCelebration(bool acknowledge=false);
    Q_INVOKABLE void togglePrizeShelf(bool celebration=false);
    QVariantMap support() const;
    void refreshSupport();
    void activateSupport(int action);
signals:
    void nicknameRequested(QString current);
    void rewardsEarned(qint64 xp,qint64 sparks);
    void marketControl(QString action);
    void changed();
    void returnRequested();
private:
    void state(QString value,QString detail);
    void reset();
    void begin();
    void reconcileSocial();
    void beginSocial();
    void claimSocial();
    void retrySocial(const QString& message);
    void loadOnlineProfile();
    bool applyOnlineProfile(const QJsonObject& profile);
    QTimer socialRetry_{this},profileRetry_{this};
    bool socialConnected_=false,autoPaused_=false,socialLogin_=false,socialClaimBusy_=false,profileReady_=false,profileBusy_=false;
    bool needsName_=false,needsAvatar_=false,avatarIntent_=false;
    int socialFailures_=0;
    QString profileRevision_,nicknameEditor_;
    void beginSupport();
    void finishSupport(QString message);
    void supportRequest(QByteArray method,QString path,QJsonObject body={});
    void accept();
    void tokens(const QJsonObject& result);
    void refresh();
    void retryRefresh(const QString& message);
    bool offerLocalPilot();
    void markLocalPilot(bool ready);
    void blockLocalPilot();
    void syncPublicAvatar();
    void rewardRequest(QString action,QJsonObject body,bool sync=false);
    bool adoptProgression(const QJsonObject&,bool cached=false);
    void restoreCachedProfile();
    QVariantList shopItems() const;
    bool adoptShop(const QJsonObject&,bool cached=false);
    bool validBazaar(const QJsonObject&) const;
    bool validBazaarDetails(const QJsonObject&) const;
    bool validOutfits(const QJsonObject&) const;
    bool adoptPrizes(const QJsonObject&,bool cached=false);
    void loadCommerce();
    void flushOutfits();
    bool saveCommerce();
    void recoverPurchase(bool retry=false);
    void finishPurchase(int,QJsonObject);
    void endMarket(int status, QJsonObject response);
    void submitMarket();
    QString marketChannel_;
    quint64 marketGeneration_=0;
    QJsonObject marketIntent_,marketView_,marketPending_,marketOperations_;
    Reply marketReply_;
    bool marketSending_=false;
    QString commercePath() const;
    void logout();
    void fail(const QString& message);
    void request(QByteArray method,QString path,QJsonObject body,Reply done,QByteArray access={});
    void read(std::function<void(bool,QByteArray)> done);
    void write(QByteArray bytes,std::function<void(bool)> done);
    QByteArray saved(bool pending=false) const;
    Services services_;
    QNetworkAccessManager network_{this};
    EncryptedCredentials encrypted_{this};
    QTcpServer listener_{this};
    QTimer expiry_{this}, refreshTimer_{this};
    QTimer avatarRetry_{this};
    QTimer progressionTimer_{this};
    QJsonObject progression_,cachedIdentity_,profileSnapshot_;
    QString rewardStatus_;
    bool rewardBusy_=false,progressionStale_=false;
    qint64 lastRewardSync_=0;
    QJsonObject shopSnapshot_,shopPending_,shopReview_;
    QJsonObject wardrobeState_,outfitWrites_;
    QJsonObject prizeSnapshot_;
    QJsonArray celebrationIds_;
    QJsonArray celebrationGroups_;
    bool prizeBusy_=false,prizeStale_=true;
    int prizeIndex_=0;
    QString prizeStatus_;
    bool outfitFlushing_=false;
    QString shopStatus_;
    bool shopBusy_=false,shopStale_=true;
    int shopIndex_=0;
    QJsonObject publicAvatar_, publishedAvatar_;
    bool avatarBusy_=false;
    std::shared_ptr<QLockFile> lock_;
    QString owner_,key_,state_="disabled",detail_="Open your Trainer to sign in";
    QString attempt_,verifier_,callbackPath_,socialSubject_,subject_,player_,session_,profileName_;
    QByteArray access_,refresh_,refreshProof_;
    bool refreshInFlight_=false;
    int refreshFailures_=0;
    QDateTime accessExpiry_;
    quint64 epoch_=0;
    bool encryptedStore_=false;
    bool logoutPending_=false;
    QJsonObject support_,supportClaim_;
    QString supportMessage_;
    bool supportBusy_=false,supportPending_=false,supportReview_=false;
    quint64 supportGeneration_=0;
    struct PlayGrant { QByteArray token; QString ruleset; QDateTime expires; };
    QHash<QString,PlayGrant> playGrants_;
};
}
