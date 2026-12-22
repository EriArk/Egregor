// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QApplication>
#include <QFile>
#include <QFontDatabase>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLocale>
#include <QStandardPaths>
#include <QStringList>
#include <QTranslator>

namespace Egregore {
// The launcher runs before Godot. Read the same device preference, even when
// launching from an older installation or recovering from a failed startup.
class LaunchText final : public QTranslator {
    const QString game=QCoreApplication::applicationDirPath()+"/game";
    const qsizetype column=languages().indexOf(languageCode());
    QHash<QString,QString> translations;

    QJsonArray catalog(const QString &name) const {
        QFile file(game+"/data/i18n/"+name+".json");
        constexpr qint64 limit=512*1024;
        if (!file.open(QIODevice::ReadOnly) || file.size()>limit) return {};
        return QJsonDocument::fromJson(file.read(limit)).array();
    }

    static QString languageCode() {
#ifdef Q_OS_WIN
        // Godot uses roaming AppData for user://, unlike the Qt host profile.
        const auto data=qEnvironmentVariable("APPDATA");
#else
        const auto data=QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
#endif
        QFile file(data+"/egregore-game/language.txt");
        if (!data.isEmpty() && file.open(QIODevice::ReadOnly) && file.size()<=32) {
            const auto saved=QString::fromUtf8(file.read(32)).trimmed();
            if (languages().contains(saved)) return saved;
        }
        switch (QLocale::system().language()) {
        case QLocale::Russian: return "ru";
        case QLocale::Chinese: return "zh_Hans";
        case QLocale::Spanish: return "es";
        case QLocale::Portuguese: return "pt_BR";
        case QLocale::Japanese: return "ja";
        default: return "en";
        }
    }
    static const QStringList &languages() {
        static const QStringList codes{"en","ru","zh_Hans","es","pt_BR","ja"};
        return codes;
    }
public:
    LaunchText() {
        if (column<=0) return;
        const auto code=languages().at(column);
        const auto rows=catalog("launcher");
        for (const auto &entry:rows) {
            const auto row=entry.toArray();
            if (row.size()!=languages().size()) continue;
            const auto source=row.at(0).toString(), text=row.at(column).toString();
            if (!source.isEmpty() && !text.isEmpty()) translations.insert(source,text);
        }
        if (code=="zh_Hans" || code=="ja") {
            const auto id=QFontDatabase::addApplicationFont(game+"/assets/i18n/"+code+".otf");
            if (id>=0) {
                auto font=QApplication::font();
                font.setFamilies(QFontDatabase::applicationFontFamilies(id)+font.families());
                QApplication::setFont(font);
            }
        }
        if (!isEmpty()) QCoreApplication::installTranslator(this);
    }
    QString operator()(const QString &source) const {
        return translations.value(source,source);
    }
    // A changed, missing or incomplete card always keeps the entire original.
    QStringList daily(int version, const QStringList &original) const {
        if (column<=0 || version<=0) return original;
        const auto rows=catalog("daily-"+QString::number(version));
        if (rows.size()!=original.size()) return original;
        QStringList translated;
        for (qsizetype i=0; i<rows.size(); ++i) {
            const auto row=rows.at(i).toArray();
            if (row.size()!=languages().size() || row.at(0).toString()!=original.at(i)) return original;
            for (const auto &cell:row)
                if (cell.toString().trimmed().isEmpty()) return original;
            translated.append(row.at(column).toString());
        }
        return translated;
    }
    bool isEmpty() const override { return translations.isEmpty(); }
    // Native recovery dialogs supply their own Close and Details buttons.
    QString translate(const char *context,const char *source,const char *,int) const override {
        if (qstrcmp(context,"QPlatformTheme") && qstrcmp(context,"QDialogButtonBox")
            && qstrcmp(context,"QMessageBox")) return {};
        return translations.value(QString::fromUtf8(source));
    }
};
}
