// SPDX-License-Identifier: GPL-3.0-or-later
// Command-line probes for armada_setup.py. No network, signing or game process.
#include "../setup.h"
#include <QCoreApplication>
#include <QLockFile>
#include <cstdio>

#ifdef EGREGORE_ARMADA_SETUP_UI_TEST
// Drive the real offscreen window with deterministic engine callbacks. Count
// destructive calls even if the launcher subsequently reports an error.
#define main launcherMain
#include "../main.cpp"
#undef main

namespace Egregore {
struct Engine::Impl {};
Engine::Engine(QString, QByteArray, QObject *parent, OfflineGame, QByteArray) : QObject(parent) {}
Engine::~Engine() = default;
QString Engine::directory() const { return {}; }
QString Engine::executable() const { return {}; }
void Engine::cancel() {}
static int removals, updates;
static bool verified, repaired, guarded;
static int checks, repairs;
static Engine::State response;
void Engine::check() {
    ++checks;
    Status view;
    view.state = response;
    view.playable = verified && response != State::Idle;
    changed(view);
}
void Engine::repair() { ++repairs; repaired = true; check(); }
void Engine::install() { ++updates; response = State::Ready; check(); }
void Engine::uninstall() {
    ++removals;
    QLockFile session(QDir::homePath() + "/.local/share/Egregore/session.lock");
    guarded = !session.tryLock(0) && session.error() == QLockFile::LockFailedError;
    // The real uninstall publishes Idle without a remote update check.
    Status view;
    view.state = State::Idle;
    changed(view);
}
}

int main(int argc, char **argv) {
    QApplication app(argc, argv);
    const auto op = app.arguments().at(1), root = app.arguments().at(2);
    QSettings prefs(QSettings::IniFormat, QSettings::UserScope, "AbyssTail", "EgregoreArmadaLauncher");
    const bool preferenceTest = op.startsWith("pref-");
    const bool setup = op.startsWith("setup-");
    if (setup) {
        prefs.setValue("folder", root);
        prefs.setValue("language", "en");
        prefs.setValue("automatic", false);
    } else if (!preferenceTest) {
        if (op != "remove") prefs.setValue("shortcutPending", root);
        prefs.setValue("automatic", op == "offline");
    }
    prefs.sync();
    Egregore::verified = op != "unverified";
    Egregore::response = (op == "available" || op == "unverified") ? State::Available : State::Offline;
    Launcher window(setup, false, setup ? QDir::homePath() : root);
    QTimer dismiss;
    bool confirmed = false;
    QObject::connect(&dismiss, &QTimer::timeout, [&] {
        auto *box = qobject_cast<QMessageBox *>(QApplication::activeModalWidget());
        if (!box) return;
        if (setup && box->icon() == QMessageBox::Question) {
            if (box->informativeText() != root || box->textFormat() != Qt::PlainText ||
                !box->defaultButton() || box->defaultButton() != box->escapeButton() ||
                box->buttonRole(box->defaultButton()) != QMessageBox::RejectRole)
                qFatal("Expected a plain path and cancel as default");
            confirmed = true;
            if (op == "setup-cancel") { box->defaultButton()->click(); return; }
        }
        for (auto *button : box->buttons()) {
            if (box->buttonRole(button) == QMessageBox::DestructiveRole) {
                button->click();
                return;
            }
        }
        box->accept();
    });
    dismiss.start(5);
    window.begin(op == "pref-reinstall" || op == "pref-fresh");
    if (setup) {
        auto *primary = window.findChild<QPushButton *>("primary");
        auto *remove = window.findChild<QPushButton *>("danger");
        auto *folder = window.findChild<QLineEdit *>();
        const bool installed = op != "setup-new";
        if (!primary || !remove || !folder || folder->text() != root ||
            remove->isVisible() != installed || !primary->isEnabled() ||
            (installed && (primary->geometry().intersects(remove->geometry()) ||
                           !remove->isEnabled() || remove->text() != "Uninstall game"))) return 8;
        if (op == "setup-new" && primary->text() != "Install") return 9;
        if (op == "setup-cancel" || op == "setup-remove" || op == "setup-busy") {
            remove->click();
            app.processEvents();
            if (!confirmed || remove->isVisible() != (op != "setup-remove") ||
                (op == "setup-remove" && !Egregore::guarded)) return 10;
        }
        if (Egregore::checks || Egregore::repairs || prefs.value("automatic").toBool()) return 11;
    } else if (preferenceTest) {
        auto *automatic = window.findChild<QCheckBox *>("automatic");
        const bool enabled = op == "pref-disable" || op == "pref-enabled";
        if (!automatic || automatic->isChecked() != enabled) return 5;
        if (Egregore::repaired != (enabled || op == "pref-fresh")) return 6;
        if (op == "pref-disable" && prefs.contains("automatic")) return 7;
        if (op == "pref-disable" || op == "pref-enable") automatic->click();
    } else if (op == "offline") {
        auto *primary = window.findChild<QPushButton *>("primary");
        auto *other = window.findChild<QPushButton *>("other");
        if (!Egregore::repaired || !primary->isEnabled() || !other->isVisible()) return 3;
        Egregore::response = State::Available;
        other->click();
        if (Egregore::repairs != 2) return 12;
        primary->click();
    } else if (op == "remove") {
        window.findChild<QPushButton *>("danger")->click();
        if (Egregore::removals && !Egregore::guarded) return 4;
    }
    prefs.sync();
    printf("pending=%d updates=%d removals=%d\n", prefs.contains("shortcutPending"),
           Egregore::updates, Egregore::removals);
    return 0;
}
#else
int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    app.setOrganizationName("AbyssTail");
    app.setApplicationName("egregore-launcher");
    const auto args = app.arguments();
    const auto op = args.value(1), root = args.value(2);
    const bool desktop = args.value(3) == "desktop";
    if (op == "lock") {
        QLockFile lock(root);
        if (!lock.tryLock(0)) return 1;
        puts("locked");
        fflush(stdout);
        getchar();
    } else if (op == "default") {
        puts(Delivery::defaultFolder().toUtf8().constData());
    } else if (op == "install") {
        const auto error = Delivery::install(root, desktop);
        puts(error.isEmpty() ? "ok" : error.toUtf8().constData());
    } else if (op == "playable") {
        puts(Delivery::shortcuts(root, desktop) ? "ok" : "refused");
    } else if (op == "installed") {
        puts(Delivery::isInstalled(root) ? "yes" : "no");
    } else if (op == "remove") {
        puts(Delivery::removeLauncher(root) ? "ok" : "refused");
    } else return 2;
}
#endif
