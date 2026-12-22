#include "TrainerController.h"
#include "AvatarAssets.h"
#include "../../../sdk/qt/AvatarResource.h"
#include <QtConcurrent>
#include <QTimer>
#include <QUrl>
#include <QDir>
#include <QFile>
#include "core/input/TextEntryController.h"
#include <QUuid>
#include <algorithm>

namespace trainer {
namespace {
const QStringList emblems{"compass", "leaf", "spark"};
}
TrainerController::TrainerController(TrainerRepository& repository, QObject* parent)
    : QObject(parent), repository_(repository), profile_(repository.load()) {
    connect(&avatarJob_, &QFutureWatcher<QJsonObject>::finished, this, [this] {
        avatarJobActive_=false;
        if(avatarJobGeneration_!=avatarGeneration_) {
            startAvatarJob();
            if(!avatarJobActive_)emit changed();
            return;
        }
        const auto result=avatarJob_.result();avatarError_=result["error"].toString();
        if(avatarError_.isEmpty()){
            if(avatarJobDraft_){
                // Keep one prior standalone edit, matching the two models
                // in the title viewport. Other clients retain their old policy.
                if(neutralDrafts_ && result["glb"]!=previewAvatar_["glb"])
                    previousDraft_=previewAvatar_.contains("recipe")?QJsonObject{}:previewAvatar_;
                previewAvatar_=result;
                const QDir dir(avatarDraftCache_.path());
                for(const auto& file:dir.entryInfoList({"*.tav","*.glb"},QDir::Files))
                    if(file.absoluteFilePath()!=result["glb"].toString() &&
                       file.absoluteFilePath()!=result["preview"].toString() &&
                       file.absoluteFilePath()!=previousDraft_["glb"].toString())QFile::remove(file.absoluteFilePath());
            }else liveAvatar_=result;
        }
        emit changed();
    });
    QTimer::singleShot(0,this,[this]{refreshAvatar();});
}
TrainerController::~TrainerController(){avatarJob_.waitForFinished();}
QVariantMap TrainerController::profile() const {
    const TrainerProfile current = profile_.value_or(TrainerProfile{});
    auto values=extraProfile(current);values.insert("id",current.id);values.insert("name",current.name);values.insert("emblem",current.emblemId);
    values.insert("joined",current.createdAt.isValid()?current.createdAt.toString("MMM yyyy"):QString());return values;
}
QVariantList TrainerController::editRows() const {
    QVariantList rows{QVariantMap{{"title","Name"},{"detail",draftName()},{"kind","action"}},
        QVariantMap{{"title","Emblem"},{"detail",draftEmblem()},{"kind","action"}}};
    rows.append(extraEditRows());
    rows.append(QVariantMap{{"title",saving_?"Saving…":"Save profile"},{"kind","action"}});
    rows.append(QVariantMap{{"title","Cancel"},{"kind","action"}});
    return rows;
}
void TrainerController::beginEdit() {
    if (editing_ || saving_) return;
    draft_ = profile_.value_or(TrainerProfile{});
    if (!profile_) {
        draft_.id = QUuid::createUuid().toString(QUuid::WithoutBraces);
        draft_.createdAt = QDateTime::currentDateTimeUtc();
    }
    error_.clear();
    focus_ = 0;
    editing_ = true;
    emit changed();
}
void TrainerController::cancel() {
    if(avatarEditing_){avatarEditing_=false;previewAvatar_={};refreshAvatar();}
    cancelExtra();
    if (!editing_) return;
    editing_ = false;
    focus_=0;
    draft_ = {};
    error_.clear();
    emit changed();
}
void TrainerController::setDraftName(const QString& name) {
    if (!editing_ || saving_) return;
    draft_.name = name;
    error_.clear();
    emit changed();
}
void TrainerController::save(std::function<void(bool)> done) {
    TrainerProfile candidate = draft_;
    candidate.name = candidate.name.trimmed();
    if (candidate.name.isEmpty()) error_ = "Give your Trainer a name before saving.";
    else if (TextEntryController::characterCount(candidate.name) > NameLimit)
        error_ = QString("Your Trainer name can have up to %1 characters.").arg(NameLimit);
    else if (std::any_of(candidate.name.begin(), candidate.name.end(), [](QChar c) {
        return c.category() == QChar::Other_Control || c.category() == QChar::Separator_Line
            || c.category() == QChar::Separator_Paragraph;
    })) error_ = "Use a single line for your Trainer name.";
    else error_.clear();
    if (!error_.isEmpty()) { focus_ = 0; if(done)done(false); return; }
    const bool publishAppearance=avatarEditing_ || (profile_ && profile_->avatar!=candidate.avatar);
    saving_ = true;
    repository_.saveAsync(candidate, this, [this, candidate,publishAppearance,done=std::move(done)](const ProfileWriteResult& result) {
        saving_ = false;
        if (!result.success) {
            error_ = result.error.isEmpty() ? "Couldn't save your Trainer. Try again." : result.error;
            if (!editing_) emit messageRequested(error_);
        } else {
            profile_ = candidate;
            draft_ = {};
            editing_ = false;
            focus_=0;
            error_.clear();
            avatarEditing_=false;previewAvatar_={};refreshAvatar();
            if(publishAppearance)emit appearanceSaved(appearance());
        }
        emit changed();
        if(done)done(result.success);
    });
}
void TrainerController::reload() {
    if (saving_ || editing_) return;
    const auto previousOwner=profile_?profile_->id:QString();
    profile_ = repository_.load();
    focus_=0;
    if(!profile_||profile_->id!=previousOwner){liveAvatar_={};previewAvatar_={};}
    refreshAvatar();
    emit changed();
}
void TrainerController::activate(int index) {
    if(!editing_){if(index==1)beginAvatarEdit();else beginEdit();return;}
    if(avatarEditing_){if(index<AvatarAssets::keys().size())cycleAvatar(index);else if(index==AvatarAssets::keys().size())finishAvatar(true);else finishAvatar(false);return;}
    if(activateOverlay(index))return;
    const int saveIndex=2+extraRows();
    if(editing_ && index==saveIndex+1){cancel();return;}
    if(!editing_ || saving_ || index<0 || index>saveIndex+1)return;
    focus_=index;
    if(index==0)emit nameRequested(draft_.name);
    else if(index==1)draft_.emblemId=emblems[(emblems.indexOf(draft_.emblemId)+1)%emblems.size()];
    else if(index<saveIndex)activateExtra(index-2);
    else if(index==saveIndex)save();
    emit changed();
}
void TrainerController::dispatch(Action action,bool vertical) {
    if(!editing_){
        if(action==Action::Up)focus_=0;
        if(action==Action::Down)focus_=avatarAvailable()&&exists()?1:0;
        if(action==Action::Confirm)activate(focus_);
        emit changed();return;
    }
    if(avatarEditing_){
        if(action==Action::Back){finishAvatar(false);return;}
        if(action==Action::Up)focus_=std::max(0,focus_-1);
        if(action==Action::Down)focus_=std::min(int(AvatarAssets::keys().size())+1,focus_+1);
        if(action==Action::Left||action==Action::Right)cycleAvatar(focus_,action==Action::Right?1:-1);
        if(action==Action::Confirm)activate(focus_);
        emit changed();return;
    }
    if(dispatchExtra(action))return;
    if(action==Action::Back){cancel();return;}
    if(action==Action::Confirm){activate(focus_);return;}
    const int saveIndex=2+extraRows();
    if(vertical && (action==Action::Up || action==Action::Down))focus_=std::clamp(focus_+(action==Action::Down?1:-1),0,saveIndex+1);
    else {
        if(action==Action::Up)focus_=focus_>=saveIndex?saveIndex-1:std::max(0,focus_-1);
        if(action==Action::Down)focus_=focus_<saveIndex?focus_+1:focus_;
        if(action==Action::Right && focus_==saveIndex)focus_=saveIndex+1;
        if(action==Action::Left && focus_==saveIndex+1)focus_=saveIndex;
    }
    emit changed();
}
bool TrainerController::avatarAvailable() const {return AvatarAssets::available();}
QJsonObject TrainerController::appearance() const {return profile_ && !profile_->avatar.isEmpty()?AvatarAssets::normalized(profile_->avatar):AvatarAssets::starter();}
bool TrainerController::avatarRendererAvailable() const {
#ifdef TRAINER_AVATAR_QUICK3D
    return true;
#else
    return false;
#endif
}
QString TrainerController::avatarPreview() const {
    const auto descriptor=avatarEditing_&&!previewAvatar_.isEmpty()?previewAvatar_:liveAvatar_;
    return QUrl::fromLocalFile(descriptor["preview"].toString()).toString();
}
QVariantList TrainerController::avatarRows() const {
    const auto a=draft_.avatar.isEmpty()?AvatarAssets::starter():draft_.avatar;
    const QStringList labels{"Hairstyle","Eyes","Top","Bottom","Socks","Shoes","Headwear","Hair colour","Eye colour","Skin colour","Top colour","Bottom colour","Socks colour","Shoes colour","Headwear colour"};
    QVariantList rows;int i=0;for(const auto& key:AvatarAssets::keys())rows.append(QVariantMap{{"title",labels[i++]},{"detail",a[key].toString()},{"choices",AvatarAssets::choices(key)},{"colour",key.endsWith("Color")?a[key].toString():QString()}});
    rows.append(QVariantMap{{"title",saving_?"Saving…":"Save appearance"}});rows.append(QVariantMap{{"title","Cancel"}});return rows;
}
void TrainerController::beginAvatarEdit() {
    if(!exists()||editing_||saving_||!avatarAvailable())return;
    draft_=*profile_;draft_.avatar=draft_.avatar.isEmpty()?AvatarAssets::starter():AvatarAssets::normalized(draft_.avatar);
    avatarEditing_=true;editing_=true;focus_=0;error_.clear();previewAvatar_=liveAvatar_;refreshAvatar();emit changed();
}
bool TrainerController::applyAppearance(const QJsonObject& appearance, std::function<void(bool)> done) {
    if(!exists()||editing_||saving_||!AvatarAssets::valid(appearance)||!avatarAvailable())return false;
    draft_=*profile_;draft_.avatar=AvatarAssets::normalized(appearance);error_.clear();save(std::move(done));return true;
}
void TrainerController::cycleAvatar(int index,int delta) {
    if(!avatarEditing_||saving_||index<0||index>=AvatarAssets::keys().size())return;
    const auto key=AvatarAssets::keys()[index];const auto values=AvatarAssets::choices(key);
    const int old=values.indexOf(draft_.avatar[key].toString());chooseAvatar(index,values[(std::max(0,old)+delta+values.size())%values.size()]);
}
void TrainerController::chooseAvatar(int index,const QString& value) {
    if(!avatarEditing_||saving_||index<0||index>=AvatarAssets::keys().size())return;
    const auto key=AvatarAssets::keys()[index];
    if(!AvatarAssets::choices(key).contains(value))return;
    focus_=index;
    if(draft_.avatar[key]!=value){
        draft_.avatar=AvatarAssets::equipped(draft_.avatar,key,value);
        refreshAvatar();
    }
    emit changed();
}
void TrainerController::finishAvatar(bool saveChanges) {
    if(!avatarEditing_||saving_)return;
    if(saveChanges)save();else cancel();emit changed();
}
void TrainerController::refreshAvatar() {
    if(!avatarEditing_){draftAssets_.reset();previousDraft_={};}
    ++avatarGeneration_;
    // isRunning() can turn false before the queued finished() callback.
    // Keep ownership of the slot until that callback consumes its result.
    if(!avatarJobActive_)startAvatarJob();
}
void TrainerController::startAvatarJob() {
    avatarJobGeneration_=avatarGeneration_;avatarJobDraft_=avatarEditing_;
    if(!profile_||!avatarAvailable()){liveAvatar_={};previewAvatar_={};return;}
    auto a=avatarEditing_?draft_.avatar:profile_->avatar;if(a.isEmpty())a=AvatarAssets::starter();
    const auto cache=avatarEditing_?avatarDraftCache_.path():QString();
    if(neutralDrafts_ && avatarEditing_ && !draftAssets_)draftAssets_=std::make_shared<AvatarDraft>();
    auto draft=draftAssets_;
    avatarJobActive_=true;
    // A live avatar already has an authenticated neutral companion. Read it
    // on the worker for the saved look. Explicit retry rebuilds a fresh draft.
    const bool savedLook=draft && !previewAvatar_.isEmpty() && liveAvatar_["appearance"].toObject()==a;
    const auto saved=savedLook?liveAvatar_:QJsonObject{};
    avatarJob_.setFuture(QtConcurrent::run([a,cache,draft,saved]{
        if(!saved.isEmpty()) {
            const auto path=saved["preview"].toString();
            const auto bytes=AvatarResource::read(path);
            if(!bytes.isEmpty()) {
                const auto digest=QCryptographicHash::hash(bytes,QCryptographicHash::Sha256);
                return QJsonObject{{"schema",1},{"format","tav1"},{"revision",saved["revision"]},
                                   {"rig",saved["rig"]},{"glb",path},{"sha256",QString::fromLatin1(digest.toHex())}};
            }
        }
        return AvatarAssets::resolve(a,{},cache,draft.get());
    }));
}
void TrainerController::retryPreview() {
    if(neutralDrafts_ && avatarEditing_ && !saving_ && !avatarBusy()) {
        if(avatarDraftCache_.isValid()) {
            const QDir cache(avatarDraftCache_.path());
            for(const auto& file:cache.entryInfoList({"*.tav"},QDir::Files|QDir::NoSymLinks))
                QFile::remove(file.absoluteFilePath());
        }
        draftAssets_.reset();
        previousDraft_={};
        previewAvatar_={};
        refreshAvatar();
        emit changed();
    }
}
}

void trainer::TrainerController::restoreOnlineProfile(const QString& name,const QJsonObject& appearance,std::function<void(bool)> done) {
    if(!profile_||editing_||saving_){done(false);return;}
    if(!appearance.isEmpty()&&!AvatarAssets::valid(appearance)){done(false);return;}
    auto next=*profile_;
    if(!name.isEmpty() && name.size()<=NameLimit)next.name=name;
    if(!appearance.isEmpty())next.avatar=AvatarAssets::normalized(appearance);
    if(next.name==profile_->name && next.avatar==profile_->avatar){done(true);return;}
    saving_=true;const auto owner=profile_->id;
    repository_.saveAsync(next,this,[this,next,owner,done=std::move(done)](const ProfileWriteResult& result){
        saving_=false;
        if(!profile_||profile_->id!=owner){done(false);return;}
        if(result.success){profile_=next;refreshAvatar();}else error_=result.error;
        emit changed();done(result.success);
    });
}
