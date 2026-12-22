#pragma once
#include <QJsonObject>
#include <QHash>
#include <QString>
#include <QStringList>
namespace trainer {
// Private to a single editor session. Used by one serial worker at a time.
// Never passed to the live avatar, wardrobe exports or account recipes.
struct AvatarDraft {
    QByteArray manifestHash, source;
    struct Texture { QString colors; QByteArray bytes; };
    QHash<QString, Texture> textures;
};
// Console-owned data, independent of the renderer and game engine.
class AvatarAssets {
public:
    static QJsonObject defaults();
    static QJsonObject starter();
    static QJsonObject normalized(const QJsonObject&);
    static bool valid(const QJsonObject&);
    static QStringList keys();
    static QStringList choices(const QString& key);
    static QString workshopSlot(const QString& sku);
    static QJsonObject withClothes(const QJsonObject& saved,const QJsonObject& person);
    static QJsonObject withGarment(const QJsonObject&,const QJsonObject& item);
    static QString gloves(const QJsonObject& appearance);
    static bool onePiece(const QString& id);
    static QJsonObject equipped(const QJsonObject&, const QString& key, const QString& value);
    static QString packRoot();
    static bool available();
    // Worker-thread operation: resolve a content-addressed incorporated TAV1 resource containing standard GLB, never game files.
    static QJsonObject resolve(const QJsonObject&, const QString& root = {}, const QString& cache = {}, AvatarDraft* draft = nullptr);
    static QJsonObject resolveRecipe(const QJsonObject&, const QString& cache);
};
}
