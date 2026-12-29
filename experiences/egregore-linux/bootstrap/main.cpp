// SPDX-License-Identifier: GPL-3.0-or-later
#include "engine.h"
#include "setup.h"
#include "anchor.h"

#include <QApplication>
#include <QAbstractItemView>
#include <QCheckBox>
#include <QCloseEvent>
#include <QComboBox>
#include <QDesktopServices>
#include <QDir>
#include <QElapsedTimer>
#include <QFileDialog>
#include <QFontDatabase>
#include <QKeyEvent>
#include <QLabel>
#include <QLineEdit>
#include <QLockFile>
#include <QMessageBox>
#include <QPainter>
#include <QPainterPath>
#include <QProcess>
#include <QPushButton>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QStyle>
#include <QStyleOptionButton>
#include <QTimer>
#include <QUrl>
#include <algorithm>
#include <cmath>
#include <memory>
#include <utility>

namespace {
using Engine = Egregore::Engine;
using State = Engine::State;

QString bundle(const QString &name) {
    return QCoreApplication::applicationDirPath() + "/" + name;
}

QString addFont(const QString &file) {
    auto names = QFontDatabase::applicationFontFamilies(QFontDatabase::addApplicationFont(bundle("art/" + file)));
    return names.value(0);
}

QString userLanguage() {
#ifdef Q_OS_WIN
    const auto data = qEnvironmentVariable("APPDATA");
#else
    const auto data = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
#endif
    QFile file(data + "/egregore-game/language.txt");
    if (file.open(QIODevice::ReadOnly) && file.size() < 32) {
        const auto code = QString::fromUtf8(file.readAll()).trimmed();
        if (QStringList{"en","es","ru","ja","zh_Hans","pt_BR"}.contains(code)) return code;
    }
    const auto country = QLocale::system().name().left(2);
    if (country == "zh") return "zh_Hans";
    if (country == "pt") return "pt_BR";
    return country;
}

class Tick final : public QCheckBox {
    void paintEvent(QPaintEvent *e) override {
        QCheckBox::paintEvent(e);
        if (!isChecked()) return;
        QStyleOptionButton styleOption;
        initStyleOption(&styleOption);
        const QRect rect = style()->subElementRect(QStyle::SE_CheckBoxIndicator,&styleOption,this);
        QPainter p(this);
        p.setRenderHint(QPainter::Antialiasing);
        p.translate(rect.topLeft());
        p.scale(rect.width()/18.,rect.height()/18.);
        p.setPen(QPen(QColor("#073a40"),2.1,Qt::SolidLine,Qt::RoundCap,Qt::RoundJoin));
        p.drawPolyline(QPolygonF{QPointF(4,9),QPointF(7.4,12.2),QPointF(14,5.6)});
    }
public:
    using QCheckBox::QCheckBox;
};

class Launcher final : public QWidget {
    bool setup;
    bool removedHere = false;
    const bool uninstall;
    QString root;
#ifdef EGREGORE_ARMADA_SETUP
    QSettings prefs{QSettings::IniFormat, QSettings::UserScope, "AbyssTail", "EgregoreArmadaLauncher"};
    bool integrationPending = false;
    Delivery::LauncherRemoval pendingRemoval;
#else
    QSettings prefs{QSettings::IniFormat, QSettings::UserScope, "AbyssTail", "EgregoreLauncher"};
#endif
    std::unique_ptr<QLockFile> lock;
    std::unique_ptr<Engine> engine;
    Engine::Status s;
    QProcess game;
    bool playing = false, settings = false, removing = false, exiting = false;
    bool compat = false, transferring = false, startFailure = false;
    QElapsedTimer elapsed;
    qint64 sample = 0, lastSpeed = 0;
    qreal k = 1;
    QString error, bodyFont, displayFont, zh, ja;
    QHash<QString, QStringList> messages;
    int column = 0;
    QPixmap harbour{bundle("art/harbour.jpg")};
    QComboBox *lang = new QComboBox(this);
    QLineEdit *folder = new QLineEdit(this);
    QCheckBox *desktop = new Tick(this), *opengl = new Tick(this), *automatic = new Tick(this);
    QPushButton *action = button("primary"), *other = button("other"), *browse = button(),
        *options = button("options"), *source = button("link"), *website = button("link"),
        *open = button(), *repair = button(), *refresh = button(), *remove = button("danger");
    QLabel *status = label(), *info = label(), *tip = label(), *headline = label(), *story = label(),
        *compatHint = label(), *autoHint = label(), *installPath = label();

    int x(qreal p) const { return qRound(k * p); }
    void place(QWidget *w, int left, int top, int width, int height) {
        w->setGeometry(x(left), x(top), x(left+width)-x(left), x(top+height)-x(top));
    }
    QPushButton *button(const QString &id = {}) {
        auto *b = new QPushButton(this);
        b->setObjectName(id);
        b->setCursor(Qt::PointingHandCursor);
        return b;
    }
    QLabel *label() {
        auto *l = new QLabel(this);
        l->setTextFormat(Qt::PlainText);
        l->setAttribute(Qt::WA_TransparentForMouseEvents);
        l->setAlignment(Qt::AlignLeft | Qt::AlignVCenter);
        return l;
    }
    QFont type(qreal size, bool bold = false, bool display = false, qreal track = 0) const {
        const auto cjk = messages.value("lang").value(column) == "ja" ? ja : zh;
        QFont f;
        f.setFamilies(display ? QStringList{displayFont, "Georgia", cjk} :
                                QStringList{bodyFont, cjk, "Segoe UI", "DejaVu Sans"});
        f.setPixelSize(std::max(9,x(size)));
        f.setWeight(display ? QFont::Medium : bold ? QFont::DemiBold : QFont::Normal);
        if (track) f.setLetterSpacing(QFont::AbsoluteSpacing, track*k);
        return f;
    }
    QString t(const QString &key) const { return messages.value(key).value(column, key); }
    QString size(qint64 bytes) const {
        if (bytes < 0) return {};
        const bool large = bytes >= 1024*1024*1024;
        return QString::number(double(bytes)/(large ? 1073741824. : 1048576.), 'f', 1) +
               (large ? " GiB" : " MiB");
    }
    void text(QLabel *l, const QString &value, int pixels, const QString &color, bool bold = false) {
        auto f = type(pixels,bold);
        if (!l->wordWrap()) {
            while (QFontMetrics(f).horizontalAdvance(value) > l->width() && pixels > 12) f = type(--pixels,bold);
        }
        if (f != l->font()) l->setFont(f);
        auto palette = l->palette();
        palette.setColor(QPalette::WindowText,QColor(color));
        l->setPalette(palette);
        l->setText(value);
    }
    void caption(QPushButton *b, const QString &value, int pixels = 14, bool bold = true) {
        b->setText(value);
        b->setAccessibleName(value);
        auto f = type(pixels,bold);
        while (QFontMetrics(f).horizontalAdvance(value) > b->width()-x(14) && pixels > 11)
            f = type(--pixels,bold);
        if (b->font() != f) b->setFont(f);
    }
    void alert(const QString &key) {
        QMessageBox msg(QMessageBox::Warning, "Egregore", t(key), QMessageBox::Ok, this);
        msg.setTextFormat(Qt::PlainText);
        msg.setFont(type(14));
        msg.exec();
    }
    bool confirmRemoval(const QString &target) {
        QMessageBox box(QMessageBox::Question,t("remove"),t("confirm"),QMessageBox::NoButton,this);
        box.setTextFormat(Qt::PlainText);
        box.setInformativeText(QDir::toNativeSeparators(target));
        box.setFont(type(15));
        auto *yes = box.addButton(t("remove"),QMessageBox::DestructiveRole);
        auto *no = box.addButton(t("cancel"),QMessageBox::RejectRole);
        box.setDefaultButton(no);
        box.setEscapeButton(no);
        box.exec();
        return box.clickedButton() == yes;
    }
    void readLabels() {
        QFile file(bundle("strings.txt"));
        if (!file.open(QIODevice::ReadOnly)) return;
        while (!file.atEnd()) {
            auto line = QString::fromUtf8(file.readLine()).trimmed().split('|');
            if (line.size() == 7) {
                auto name = line.takeFirst();
                messages[name] = line;
            }
        }
        column = std::max(0, int(messages.value("lang").indexOf(prefs.value("language",userLanguage()).toString())));
        lang->addItems(messages.value("title"));
        lang->setCurrentIndex(column);
    }
    QString chosen() const {
        const auto path = QDir::fromNativeSeparators(folder->text().trimmed());
        return path.isEmpty() ? QString() : QDir::cleanPath(path);
    }
    void chooseFolder() {
        auto path = chosen();
        while (!path.isEmpty() && QDir::isAbsolutePath(path) && !QDir(path).exists()) {
            auto parent = QFileInfo(path).absolutePath();
            if (path == parent) break;
            path = parent;
        }
        auto dir = QFileDialog::getExistingDirectory(this,t("location"),path);
        if (dir.isEmpty()) return;
        if (!QDir(dir).isEmpty() && !Delivery::isInstalled(dir) &&
            QDir(dir).dirName().compare("Egregore", Qt::CaseInsensitive)) dir += "/Egregore";
        folder->setText(QDir::toNativeSeparators(QDir::cleanPath(dir)));
        folder->setFocus();
    }
    void install() {
        if (transferring || !action->isEnabled()) return;
        transferring = true;
        removedHere = false;
        error.clear();
        render();
        QApplication::setOverrideCursor(Qt::WaitCursor);
        QApplication::processEvents(QEventLoop::ExcludeUserInputEvents);
        const auto path = chosen();
#ifdef EGREGORE_OFFLINE_INSTALLER
        error = Delivery::install(path, desktop->isChecked(), [this](int percent) {
            text(status,t("verifying") + "   " + QString::number(percent) + "%",18,"#fff2d4",true);
            QApplication::processEvents(QEventLoop::ExcludeUserInputEvents);
        });
#else
        error = Delivery::install(path, desktop->isChecked());
#endif
        QApplication::restoreOverrideCursor();
        transferring = false;
        if (error == "linkError") { alert(error); error.clear(); }
        if (error.isEmpty()) {
            prefs.setValue("folder", path);
            prefs.setValue("desktop",desktop->isChecked());
#ifdef EGREGORE_ARMADA_SETUP
            prefs.setValue("shortcutPending", path);
#endif
            prefs.sync();
#ifdef EGREGORE_ARMADA_SETUP
            // Continue in this window. The verified blocks are now in the
            // installed tree, so even a removable installer can go away.
            root = path;
            setup = false;
            translate();
            begin(true);
            return;
#else
            if (QProcess::startDetached(Delivery::installedEntry(path), {"--first-run"}, path + "/launcher")) {
                close();
                return;
            }
            error = "startError";
#endif
        }
        render();
    }
    void launch(bool compatible) {
        if (!s.playable || s.busy || game.state() != QProcess::NotRunning) return;
#ifdef EGREGORE_ARMADA_SETUP
        // Setup can still be running from Downloads. Use only the installed
        // runtime for the game, including older game builds and offline play.
        auto libs = Delivery::libraryDirectory(root);
        if (libs.isEmpty()) { alert("folder"); return; }
        auto env = QProcessEnvironment::systemEnvironment();
        const auto inherited = env.value("LD_LIBRARY_PATH");
        if (!inherited.isEmpty()) libs += ":" + inherited;
        env.insert("LD_LIBRARY_PATH", libs);
        game.setProcessEnvironment(env);
#endif
        compat = compatible;
        startFailure = false;
        playing = true;
        settings = false;
        render();
        game.setWorkingDirectory(engine->directory());
        game.setProcessChannelMode(QProcess::ForwardedChannels);
        QStringList args{"--managed"};
        if (compatible) args << "--compatibility";
        game.start(engine->executable(),args);
    }
    void showAfterGame(bool failed) {
        playing = false;
        startFailure = failed;
        showNormal();
        raise();
        render();
    }
    void finishSetupRemoval(const QString &problem) {
        // An engine callback may still be on the stack. Release its locks
        // before making setup available for another install.
        transferring = true;
        QTimer::singleShot(0, this, [this,problem] {
            engine.reset();
            lock.reset();
            s = {};
            transferring = false;
            removedHere = problem.isEmpty();
            error = problem;
            render();
            action->setFocus();
        });
    }
    void removeAll() {
        if (playing || s.busy || removing || transferring) return;
#ifdef Q_OS_WIN
        if (!uninstall && !setup) {
            // This calls back with --uninstall from the detached NSIS helper.
            // Keep the install lock until the previous window is ready to exit.
            lock->unlock();
            if (QProcess::startDetached(bundle("Uninstall.exe"), {}, QDir::homePath())) {
                close();
                return;
            }
            lock->tryLock(0);
            alert("io");
            return;
        }
#endif
        const auto target = setup ? chosen() : root;
        if (setup && !Delivery::isInstalled(target)) { error = "folder"; render(); return; }
        if (!confirmRemoval(target)) { if (uninstall) qApp->exit(1); return; }
        if (setup) {
            // The previous launcher may not even start. Use this installer's
            // engine and keys, without replacing files or checking the network.
            root = target;
            error = openEngine();
            if (!error.isEmpty()) { finishSetupRemoval(error); return; }
        }
#ifdef EGREGORE_ARMADA_SETUP
        pendingRemoval = Delivery::prepareRemoval(root);
        if (!pendingRemoval.finish) {
            if (setup) { finishSetupRemoval(pendingRemoval.error); return; }
            alert(pendingRemoval.error);
            if (uninstall) qApp->exit(2);
            return;
        }
#endif
        settings = false;
        removing = true;
        engine->uninstall();
        render();
    }
    void setStatus(const Engine::Status &next) {
        if (next.state != State::Downloading || s.state != State::Downloading) {
            lastSpeed = 0; sample = 0; elapsed.restart();
        } else if (elapsed.elapsed() > 700) {
            const auto dt = elapsed.restart();
            const auto rate = 1000 * (next.doneBytes - sample) / std::max(qint64(1),dt);
            lastSpeed = lastSpeed ? (lastSpeed * 3 + rate) / 4 : rate;
            sample = next.doneBytes;
        }
        s = next;
#ifdef EGREGORE_ARMADA_SETUP
        // Do not strand a Daily player on an empty installation. A pause,
        // cancellation or failed download leaves the old shortcut in place.
        if (integrationPending && !removing && !s.busy && s.playable &&
            (s.state == State::Ready || s.state == State::Current ||
             s.state == State::Offline || s.state == State::Available)) {
            if (Delivery::shortcuts(root, desktop->isChecked())) {
                integrationPending = false;
                if (prefs.value("shortcutPending").toString() == root) prefs.remove("shortcutPending");
                prefs.sync();
            } else if (!exiting) alert("linkError");
        }
#endif
        if (exiting && !s.busy) { QTimer::singleShot(0, this, &QWidget::close); return; }
        if (removing && !s.busy) {
            removing = false;
#ifdef EGREGORE_ARMADA_SETUP
            auto removal = std::exchange(pendingRemoval, {});
#endif
            if (s.state == State::Idle) {
#ifdef EGREGORE_ARMADA_SETUP
                lock->unlock();
                const bool done = removal.finish();
#else
                const bool done = Delivery::removeLauncher(root, setup);
                lock->unlock();
                if (done) QDir().rmdir(root);
#endif
                if (!done) {
                    if (setup) { finishSetupRemoval("io"); return; }
                    alert("io"); qApp->exit(2); return;
                }
                if (prefs.value("folder").toString() == root) prefs.remove("folder");
                if (prefs.value("shortcutPending").toString() == root) prefs.remove("shortcutPending");
                prefs.sync();
                if (setup) { finishSetupRemoval({}); return; }
                qApp->exit(0);
                return;
            }
            if (setup) { finishSetupRemoval(problem()); return; }
            if (uninstall) { alert(problem()); qApp->exit(2); return; }
        }
        render();
    }
    QString problem() const {
        if (s.code == "network" || s.code == "timeout") return "network";
        if (s.code == "busy" || s.code == "folder" || s.code == "corrupt") return s.code;
        if (s.code == "manifest" || s.code == "signature" || s.code == "rollback") return "signature";
        return "io";
    }
    void primary() {
        if (setup) { install(); return; }
        if (playing || removing) return;
        if (s.busy) { if (s.canCancel) engine->cancel(); return; }
        startFailure = false;
        if (s.state == State::Available || s.state == State::Paused) engine->install();
        else if (s.playable) launch(opengl->isChecked());
        else engine->repair();
    }
    void handleOther() {
        if (s.busy || playing || setup) return;
        if (s.playable && (s.state == State::Available || s.state == State::Paused))
            launch(opengl->isChecked());
        else {
            startFailure = false;
            if (automatic->isChecked() && s.state == State::Offline) engine->repair();
            else engine->check();
        }
    }
    void layoutControls() {
        place(lang, 36, 26, 137, 35);
        place(options, 185, 26, 140, 35);
        place(headline, 48, 279, 365, 40);
        place(story, 49, 322, 340, 81);
        story->setAlignment(Qt::AlignTop|Qt::AlignLeft);
        story->setWordWrap(true);
        place(tip, 49, 402, 820, 33);
        place(folder, 48, 474, 505, 46);
        place(browse, 566, 474, 114, 46);
        place(desktop, 49, 527, 390, 38);
        place(action, 713, 464, 220, 62);
        place(other, 535, 475, 147, 39);
        place(source, 38, 594, 242, 32);
        place(website, 722, 594, 220, 32);
        place(opengl, 50, 169, 430, 36);
        place(compatHint, 78, 202, 440, 42);
        place(automatic, 50, 250, 465, 36);
        place(autoHint, 78, 282, 435, 44);
        place(installPath, 49, 340, 450, 38);
        place(open, 49, 386, 191, 42);
        place(refresh, 253, 386, 230, 42);
        place(repair, 49, 443, 434, 42);
        place(remove, 49, 514, 265, 42);
        compatHint->setWordWrap(true);
        autoHint->setWordWrap(true);
        info->setWordWrap(true);
        installPath->setTextInteractionFlags(Qt::TextSelectableByMouse);
        installPath->setAttribute(Qt::WA_TransparentForMouseEvents, false);
    }
    void skin() {
        setStyleSheet(QStringLiteral(R"css(
        QMessageBox QLabel { color:#f3f5f1; }
        QMessageBox, QDialog, QMenu, QAbstractItemView {background:#102238; color:#f5eee1;}
        QMessageBox QPushButton { min-width:86px; padding:9px; }
        QPushButton, QComboBox, QLineEdit {
            color:#ecf1ef; background:rgba(10,29,46,220); border:1px solid rgba(177,215,220,84);
            border-radius:%1px;
        }
        QPushButton:hover, QComboBox:hover {background:#213e50; border-color:#80c6c6;}
        QPushButton:pressed {background:#31525e;}
        QPushButton:disabled, QComboBox:disabled {color:#8694a5; border-color:#425162; background:#122234;}
        QComboBox {padding-left:%2px;}
        QComboBox::drop-down {width:0;border:none;}
        QComboBox::down-arrow {image:none;width:0;height:0;}
        QComboBox QAbstractItemView { selection-background-color:#31576b; outline:none; padding:5px; }
        QComboBox QAbstractItemView::item {min-height:30px;}
        QLineEdit {padding:0 %2px; selection-background-color:#386779; background:#061421;}
        QPushButton#primary { color:#2b1b0e; border:1px solid #ffe9b2;
            background:qlineargradient(x1:0,y1:0,x2:.95,y2:.7,stop:0 #ffe4a7,stop:1 #efb96a); }
        QPushButton#primary:hover {background:#ffe4aa;}
        QPushButton#primary:pressed {background:#dfac62;}
        QPushButton#primary:disabled {color:#b7b7b0; background:#344251; border-color:#526574;}
        QPushButton#danger {color:#edaf9d; background:transparent; border-color:#84554f;}
        QPushButton#danger:hover {background:#452833;}
        QPushButton#link {background:transparent; border:1px solid transparent; color:#a7bdcc; text-align:left; padding:0 %2px;}
        QPushButton#link:hover {color:#ffe2aa;}
        QPushButton#link[align="end"] {text-align:right;}
        QPushButton:focus, QComboBox:focus, QLineEdit:focus, QPushButton#primary:focus, QPushButton#link:focus {
            border:2px solid #95f3e1;
        }
        QCheckBox {color:#edf3f3; spacing:%2px;}
        QCheckBox::indicator {width:%3px; height:%3px; border:1px solid #628897; border-radius:4px; background:#0c2234;}
        QCheckBox::indicator:checked {background:#65daca;border:1px solid #a1f7eb;}
        QCheckBox::indicator:hover, QCheckBox::indicator:focus {border:2px solid #b3e7da;}
        )css").arg(x(7)).arg(x(10)).arg(x(16)));
    }

    void translate() {
        const auto ui = type(15);
        QApplication::setFont(ui);
        setWindowTitle("Egregore  ·  " + t(setup ? "install" : uninstall ? "remove" : "elauncher"));
        lang->setFont(type(14,true));
        lang->view()->setFont(type(14));
        lang->setAccessibleName("Language");
        folder->setFont(type(15));
        folder->setAccessibleName(t("location"));
        desktop->setText(t("shortcut"));
        desktop->setFont(type(14));
        opengl->setText(t("compat"));
        automatic->setText(t("auto"));
        automatic->setFont(type(16,true));
        opengl->setFont(type(16,true));
        caption(source,t("sources"),13,false);
        caption(website,t("site"),13,false);
        caption(browse,t("change"));
        caption(refresh,t("check"));
        caption(repair,t("repair"));
        caption(open,t("open"));
        caption(remove,t("remove"));
        text(compatHint,t("compatHelp"),14,"#abc3d2");
        text(autoHint,t("autoHelp"),14,"#abc3d2");
        const auto location = QDir::toNativeSeparators(root);
        text(installPath,QFontMetrics(type(14)).elidedText(location,Qt::ElideMiddle,installPath->width()),14,"#ffdb9c");
        installPath->setToolTip(location);
        text(headline,t("home"),22,"#ffe1a4",true);
        text(story, t("story"),16,"#d1e1e8");
        render();
    }

    void render() {
        const bool idle = !s.busy && !playing && !removing;
        lang->setEnabled(!transferring && !removing);
        folder->setVisible(setup);
        desktop->setVisible(setup);
        browse->setVisible(setup);
        tip->setVisible(setup);
        story->setVisible(!settings);
        headline->setVisible(!settings);
        action->setVisible(!settings);
        options->setVisible(!setup && !uninstall);
        options->setEnabled(!removing && !playing);
        caption(options,t(settings ? "back" : "settings"),14);
        status->setVisible(!settings);
        info->setVisible(!settings);
        for (QWidget *w: QList<QWidget*>{opengl,automatic,compatHint,autoHint,installPath,open,remove,repair,refresh})
            w->setVisible(settings);
        for (auto *w : {repair,refresh,remove}) w->setEnabled(idle);
        other->hide();
        if (setup) {
            const auto target = chosen();
            const bool managed = removing || Delivery::isInstalled(target);
            const bool active = !transferring && !removing;
            for (QWidget *w : QList<QWidget*>{folder,desktop,browse}) w->setEnabled(active);
            place(action, 703, managed ? 444 : 464, 230, managed ? 56 : 62);
            place(remove, 703, 508, 230, 46);
            remove->setVisible(managed);
            remove->setEnabled(managed && active);
            caption(remove,t("removeGame"),15);
            QStorageInfo disk;
            auto where = target;
            if (where.startsWith("//") || QDir::isRelativePath(where)) where.clear();
            while (!where.isEmpty() && QDir::isAbsolutePath(where) && !QFileInfo::exists(where)) {
                auto parent = QFileInfo(where).absolutePath();
                if (parent == where) break;
                where = parent;
            }
            if (QFileInfo::exists(where)) disk.setPath(where);
            const auto free = disk.isValid() && disk.isReady() ? disk.bytesAvailable() : -1;
#ifdef EGREGORE_OFFLINE_INSTALLER
            const auto need = offlineBytes;
            const auto hint = "localSetup";
#elif defined(EGREGORE_ARMADA_SETUP)
            // Allow space for a fresh ARM download plus the assembled game.
            // A retry reuses verified blocks. The engine checks the actual
            // missing bytes and the signed game size before any transfer.
            const auto need = qint64(managed ? 16 : 1280) * 1024 * 1024;
            const auto hint = "setup";
#else
            // Include staging, the launcher itself and room for the first update.
            const auto need = qint64(managed ? 192 : 2300)*1024*1024;
            const auto hint = "setup";
#endif
            const bool enough = free < 0 || free >= need;
            place(status, 49, 433, 635, 33);
            place(info, 420, 528, managed ? 260 : 512, 36);
            info->setAlignment(Qt::AlignRight | Qt::AlignVCenter);
            const auto prompt = removing ? "removing" : managed ? "detected" : removedHere ? "removed" : hint;
            text(tip,error.isEmpty() ? t(prompt) : t(error),15,error.isEmpty() ? "#bad0df" : "#ffa88d");
            text(status,t("location"),18,"#fff2d4",true);
            QStringList parts{t("need").arg(size(need))};
            if (free >= 0) parts << t("space").arg(size(free));
            text(info, parts.join("     ·     "),13,enough ? "#bdd3de" : "#ffab91");
            action->setEnabled(active && enough && !target.isEmpty());
            const auto verb = !active ? "wait" : !managed ? "install" :
                              Delivery::sameLauncher(target) ? "reinstall" : "replace";
            caption(action,t(verb),managed ? 18 : 20);
        } else if (!settings) {
            place(action, 713, 464, 220, 62);
            info->setAlignment(Qt::AlignLeft | Qt::AlignVCenter);
            QString title, details, primaryText = "play";
            QStringList parts;
            if (s.installedBuild) parts << t("version").arg(s.installedBuild);
            if (playing) title = t("running");
            else if (removing) title = t("removing");
            else if (startFailure) { title = t("error"); details = t("startError"); }
            else switch (s.state) {
            case State::Verifying: title = t("verifying"); break;
            case State::Downloading: title = t("loading"); break;
            case State::Installing: title = t("applying"); break;
            case State::Paused:
                title = t("paused"); details = t("kept"); primaryText = "resume"; break;
            case State::Current:
            case State::Ready:
                title = t("ready");
                if (s.totalBytes) parts << size(s.totalBytes);
                break;
            case State::Offline:
                title = t("offline");
#ifdef EGREGORE_ARMADA_SETUP
                parts << t("updatesOffline");
#endif
                break;
            case State::Available:
                if (s.playable) { title = t("available"); primaryText = "update"; }
                else if (s.installedBuild) { title = t("restore"); primaryText = "fix"; }
                else { title = t("welcome"); primaryText = "install"; }
                parts.clear();
                parts << t("version").arg(s.offeredBuild);
                parts << t("download").arg(size(s.downloadBytes));
                if (s.requiredFreeBytes > 0) parts << t("need").arg(size(s.requiredFreeBytes));
                break;
            case State::Error:
                title = t("error");
                if (s.code == "space") {
                    parts.clear();
                    parts << t("need").arg(size(s.requiredFreeBytes)) << t("space").arg(size(s.freeBytes));
                } else details = t(problem());
                primaryText = s.playable ? "play" : "retry";
                break;
            default: title = t("checking"); break;
            }
            if (s.busy && s.progressBytes > 0 && !removing) {
                parts.clear();
                parts << QString::number(std::clamp<qint64>(100*s.doneBytes/s.progressBytes,0,100)) + "%";
                parts << size(s.doneBytes) + " / " + size(s.progressBytes);
                if (lastSpeed > 0) parts << t("speed").arg(size(lastSpeed));
            }
            if (s.busy || removing || playing) primaryText = s.canCancel && !removing ? "pause" : "wait";
            if (details.isEmpty()) details = parts.join("    ·    ");
            const bool old = s.playable && (s.state == State::Available || s.state == State::Paused);
            const bool alt = idle && (old || (s.playable && s.state == State::Error) || s.state == State::Offline);
            const auto maxWidth = alt ? 474 : 620;
            place(status,49,444,maxWidth,45);
            place(info,50,488,maxWidth,54);
            text(status,title,25,s.state == State::Error || startFailure ? "#ffc1a6" : "#fff0d3",true);
            text(info,details,14,"#b8d0dc");
            other->setVisible(alt);
            if (alt) caption(other,t(old ? "play" : "retry"));
            action->setEnabled((idle || (s.busy && s.canCancel && !removing)) && !exiting);
            caption(action,t(primaryText),20);
        } else {
            place(remove, 49, 514, 265, 42);
            caption(remove,t("remove"));
        }
        update();
    }

    void paintEvent(QPaintEvent *) override {
        QPainter p(this);
        p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform | QPainter::TextAntialiasing);
        p.scale(k,k);
        const QColor navy("#071522"), gold("#f4ce90"), mint("#74dfd5");
        p.fillRect(QRectF(0,0,982,644),navy);
        p.drawPixmap(QRectF(0,0,980,457),harbour,QRectF(harbour.rect()));
        QLinearGradient sea(0,315,0,453);
        sea.setColorAt(0, QColor(7,21,34,0));
        sea.setColorAt(.5,QColor(7,21,34,88));
        sea.setColorAt(1,navy);
        p.fillRect(QRectF(0,314,981,146),sea);
        QLinearGradient night(0,0,settings ? 730 : 520,0);
        night.setColorAt(0,QColor(3,17,33,settings ? 255 : 137));
        night.setColorAt(.64,QColor(3,17,33,settings ? 250 : 98));
        night.setColorAt(1,QColor(3,17,33,0));
        p.fillRect(QRectF(0,0,981,settings ? 581 : 440),night);
        if (!settings) {
            QLinearGradient shade(0,391,0,449);
            shade.setColorAt(0,QColor(7,21,34,0));
            shade.setColorAt(1,navy);
            p.fillRect(QRectF(0,390,981,63),shade);
        }
        if (!settings) {
            // The instrument above the logotype uses the profile of Wayfarer.
            p.save();
            p.translate(224,131);
            p.setPen(QPen(gold,1.2));
            p.drawLine(QPointF(-132,0),QPointF(-51,0));
            p.drawLine(QPointF(51,0),QPointF(132,0));
            p.setBrush(gold);
            p.drawEllipse(QPointF(-50,0),1.5,1.5);
            p.drawEllipse(QPointF(50,0),1.5,1.5);
            p.setBrush(Qt::NoBrush);
            p.save();
            p.rotate(-19);
            p.drawEllipse(QRectF(-40,-8,80,16));
            p.restore();
            p.drawEllipse(QRectF(-20,-20,40,40));
            p.setPen(Qt::NoPen);
            p.setBrush(QColor("#ffedc7"));
            QPainterPath star;
            star.moveTo(0,-28);
            star.quadTo(1,-1,15,0);
            star.quadTo(1,1,0,28);
            star.quadTo(-1,1,-15,0);
            star.quadTo(-1,-1,0,-28);
            p.drawPath(star);
            p.restore();
            p.setPen(QColor("#fff0d2"));
            auto f = type(61,false,true,2.3);
            f.setPixelSize(61);
            f.setLetterSpacing(QFont::AbsoluteSpacing,2.3);
            while (QFontMetrics(f).horizontalAdvance("EGREGORE") > 372) f.setPixelSize(f.pixelSize()-1);
            p.setFont(f);
            p.drawText(QRect(29,160,392,85), Qt::AlignCenter, "EGREGORE");
            auto mark = type(12,true); mark.setPixelSize(12); mark.setLetterSpacing(QFont::AbsoluteSpacing,4.5);
            p.setFont(mark);
            p.setPen(mint);
            p.drawText(QRect(34,234,384,29),Qt::AlignCenter,"WAYFARER");
            if (!setup) {
                auto frac = s.progressBytes > 0 && s.busy ?
                    std::clamp(double(s.doneBytes)/s.progressBytes,0.,1.) : (s.playable ? 1. : 0.);
                p.setPen(Qt::NoPen);
                p.setBrush(QColor(45,77,91,200));
                p.drawRoundedRect(QRectF(49,548,628,4),2,2);
                if (frac > 0) {
                    QLinearGradient fill(49,0,677,0);
                    fill.setColorAt(0,QColor("#3799af"));
                    fill.setColorAt(1,mint);
                    p.setBrush(fill);
                    p.drawRoundedRect(QRectF(49,548,628*frac,4),2,2);
                    p.setBrush(QColor("#caffe8"));
                    p.drawEllipse(QPointF(49+628*frac,550),3.5,3.5);
                }
            }
        } else {
            p.setPen(QColor("#ffdfa7"));
            auto f = type(30,true); f.setPixelSize(30);
            p.setFont(f);
            p.drawText(QRect(49,90,515,70),Qt::AlignVCenter|Qt::AlignLeft,t("settings"));
        }
        p.setPen(QPen(QColor(126,175,190,68),1));
        p.drawLine(QPointF(48,581),QPointF(932,581));
        p.setPen(QColor("#7896a9"));
        auto brand = type(12,true); brand.setPixelSize(12); brand.setLetterSpacing(QFont::AbsoluteSpacing,2);
        p.setFont(brand);
#ifdef EGREGORE_OFFLINE_INSTALLER
        p.drawText(QRect(330,591,320,37),Qt::AlignCenter,"ABYSSTAIL   /   1.0");
#elif defined(EGREGORE_ARMADA_SETUP)
        p.drawText(QRect(330,591,320,37),Qt::AlignCenter,"ABYSSTAIL   /   2.2");
#else
        p.drawText(QRect(330,591,320,37),Qt::AlignCenter,"ABYSSTAIL   /   2.3");
#endif
        p.setPen(QPen(QColor("#b5d7d9"),1.4));
        p.drawPolyline(QPolygonF{QPointF(151,42), QPointF(156,47), QPointF(161,42)});
    }

    void closeEvent(QCloseEvent *ev) override {
        if (playing || transferring || removing) { ev->ignore(); return; }
        if (s.busy) {
            exiting = true;
            if (s.canCancel) engine->cancel();
            ev->ignore();
            return;
        }
        if (uninstall) qApp->exit(1);
        ev->accept();
    }

    void keyPressEvent(QKeyEvent *ev) override {
        if (ev->key() == Qt::Key_Escape && settings) { settings = false; render(); return; }
        if (setup && remove->hasFocus() &&
            (ev->key() == Qt::Key_Return || ev->key() == Qt::Key_Enter)) { remove->click(); return; }
        if ((ev->key() == Qt::Key_Return || ev->key() == Qt::Key_Enter) &&
            !settings && action->isEnabled() && !s.busy) { primary(); return; }
        QWidget::keyPressEvent(ev);
    }
public:
    Launcher(bool installer, bool uninstaller, const QString &path)
        : setup(installer), uninstall(uninstaller),root(path) {
        setWindowFlags(Qt::Window | Qt::WindowTitleHint | Qt::WindowSystemMenuHint |
                       Qt::WindowMinimizeButtonHint | Qt::WindowCloseButtonHint);
        setWindowIcon(QIcon(bundle("art/icon.png")));
        const auto screen = QGuiApplication::primaryScreen()->availableGeometry();
        k = std::min({1.0, (screen.width()-22)/980.,(screen.height()-48)/642.});
        k = std::max(k,0.57);
        setFixedSize(x(980),x(642));
        bodyFont = addFont("Manrope.ttf");
        addFont("Manrope-SemiBold.ttf");
        displayFont = addFont("CormorantGaramond.ttf");
        zh = addFont("CJK-SC.otf");
        ja = addFont("CJK-JP.otf");
        readLabels();
        website->setProperty("align","end");
        auto location = prefs.value("folder", Delivery::defaultFolder()).toString();
        location = QDir::fromNativeSeparators(location);
        if (setup && !Delivery::isInstalled(location) && Delivery::isInstalled(Delivery::defaultFolder()))
            location = Delivery::defaultFolder();
        folder->setText(QDir::toNativeSeparators(location));
        desktop->setChecked(prefs.value("desktop",true).toBool());
        opengl->setChecked(prefs.value("compatibility",false).toBool());
#ifdef EGREGORE_ARMADA_SETUP
        if (QCoreApplication::arguments().contains("--compatibility")) opengl->setChecked(true);
#endif
        automatic->setObjectName("automatic");
        automatic->setChecked(prefs.value("automatic",true).toBool());
        layoutControls();
        skin();
        translate();
        connect(lang,&QComboBox::currentIndexChanged,this,[this](int index){
            column = index;
            prefs.setValue("language",messages.value("lang").value(column));
            translate();
        });
        connect(folder,&QLineEdit::textChanged,this,[this]{error.clear(); removedHere=false; render();});
        connect(folder,&QLineEdit::returnPressed,this,[this]{if(setup) install();});
        connect(browse,&QPushButton::clicked,this,&Launcher::chooseFolder);
        connect(action,&QPushButton::clicked,this,&Launcher::primary);
        connect(other,&QPushButton::clicked,this,&Launcher::handleOther);
        connect(options,&QPushButton::clicked,this,[this]{settings=!settings; render();});
        connect(website,&QPushButton::clicked,this,[]{
            QDesktopServices::openUrl(QUrl("https://abysstail.art/projects/egregore"));
        });
        connect(source,&QPushButton::clicked,this,[]{
            QDesktopServices::openUrl(QUrl("https://abysstail.art/downloads/egregore/sources/index.html"));
        });
        connect(open,&QPushButton::clicked,this,[this]{QDesktopServices::openUrl(QUrl::fromLocalFile(root));});
        connect(opengl,&QCheckBox::toggled,this,[this](bool on){prefs.setValue("compatibility",on);});
        connect(automatic,&QCheckBox::toggled,this,[this](bool on){prefs.setValue("automatic",on);});
        connect(refresh,&QPushButton::clicked,this,[this]{settings=false; startFailure=false; engine->check();});
        connect(repair,&QPushButton::clicked,this,[this]{settings=false; startFailure=false; engine->repair();});
        connect(remove,&QPushButton::clicked,this,&Launcher::removeAll);
        connect(&game,&QProcess::started,this,&QWidget::showMinimized);
        connect(&game,&QProcess::finished,this,[this](int code,QProcess::ExitStatus exit){
            if (exit == QProcess::NormalExit && (code == 72 || code == 74)) {
                QTimer::singleShot(0,this,[this,code]{launch(compat || code == 74);});
            } else showAfterGame(exit != QProcess::NormalExit || code != 0);
        });
        connect(&game,&QProcess::errorOccurred,this,[this](QProcess::ProcessError e){
            if (e == QProcess::FailedToStart) showAfterGame(true);
        });
    }

    QString openEngine() {
        if (!Delivery::isInstalled(root)) return "folder";
        lock = std::make_unique<QLockFile>(root + "/.launcher.lock");
        lock->setStaleLockTime(0);
        if (!lock->tryLock(uninstall ? 3000 : 0)) return "busy";
        if (!Delivery::isInstalled(root)) return "folder";
        Engine::OfflineGame embedded;
#ifdef EGREGORE_OFFLINE_INSTALLER
        embedded = {offlineKey, offlineSha};
#endif
        QByteArray previous;
#ifndef EGREGORE_ARMADA_SETUP
        previous = legacyDesktopKey;
#endif
        engine = std::make_unique<Engine>(root,QByteArray(deliveryKey),nullptr,embedded,previous);
        engine->changed = [this](const auto &next){setStatus(next);};
        return {};
    }
    void begin(bool first) {
        show();
        if (setup) { action->setFocus(); return; }
        const auto issue = openEngine();
        if (!issue.isEmpty()) { alert(issue); qApp->exit(2); return; }
#ifdef EGREGORE_ARMADA_SETUP
        integrationPending = first || prefs.value("shortcutPending").toString() == root;
#endif
        if (uninstall) {removeAll(); return;}
        // Setup also passes --first-run when replacing a launcher over an
        // existing game. Respect that player's opt-out on this launch too.
        if (automatic->isChecked() || (first && !QFileInfo::exists(root + "/runtime/current"))) engine->repair();
        else engine->check();
    }
};
} // namespace

int main(int argc, char **argv) {
#ifdef EGREGORE_ARMADA_SETUP
    if (!qEnvironmentVariableIsEmpty("GAMESCOPE_WAYLAND_DISPLAY") && !qEnvironmentVariableIsEmpty("DISPLAY"))
        qputenv("QT_QPA_PLATFORM", "xcb");
#endif
    QApplication app(argc,argv);
    QApplication::setApplicationName("egregore-launcher");
    QApplication::setOrganizationName("AbyssTail");
    QApplication::setStyle("Fusion");
    QGuiApplication::setDesktopFileName("art.abysstail.Egregore");
    const auto args = app.arguments();
    const auto here = QApplication::applicationDirPath();
    const bool setup = args.contains("--setup") || QFileInfo(QApplication::applicationFilePath()).fileName() == "Install Egregore";
    Launcher screen(setup,!setup && args.contains("--uninstall"),QFileInfo(here).absolutePath());
    QTimer::singleShot(0,&screen,[&]{screen.begin(args.contains("--first-run"));});
    return app.exec();
}
