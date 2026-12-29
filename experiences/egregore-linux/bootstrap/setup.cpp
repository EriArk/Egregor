// SPDX-License-Identifier: GPL-3.0-or-later
#include "setup.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QLockFile>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QTemporaryDir>
#include <algorithm>
#ifdef Q_OS_WIN
#include <windows.h>
#include <shlobj.h>
#elif defined(EGREGORE_ARMADA_SETUP)
#include <QTemporaryFile>
#include <cerrno>
#include <cstdio>
#include <fcntl.h>
#include <memory>
#include <sys/stat.h>
#include <unistd.h>
#endif

namespace Delivery {
namespace {
#ifdef EGREGORE_ARMADA_SETUP
const auto owner = QByteArray("Egregore Armada / AbyssTail / v1\n");
QString dailyFolder() { return QDir::homePath() + "/.local/opt/egregore-arm64"; }
#else
const auto owner = QByteArray("Egregore Desktop / AbyssTail / v1\n");
#endif
const auto inventory = QStringLiteral("/launcher.files");
#ifdef Q_OS_WIN
const auto binary = QStringLiteral("Egregore.exe");
const auto source = binary;
const auto reg = QStringLiteral("HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\AbyssTail.Egregore");
#else
const auto binary = QStringLiteral("egregore-launcher");
const auto source = QStringLiteral("Install Egregore");
#endif

bool link(const QString &path) {
    const QFileInfo fi(path);
    return fi.isSymLink() || fi.isJunction();
}

using Files = QMap<QString,QByteArray>;

Files catalog(const QString &folder) {
    QFile file(folder + inventory);
    if (!QFileInfo(file.fileName()).isFile()) return {};
    if (link(file.fileName()) || !file.open(QIODevice::ReadOnly) || file.size() > 1024 * 1024 ||
        file.readLine() != owner) return {};
    Files files;
    const QRegularExpression allowed("^([a-f0-9]{64})  ([a-zA-Z0-9_+@. -]+(?:/[a-zA-Z0-9_+@. -]+)*)$");
    while (!file.atEnd()) {
        const auto match = allowed.match(QString::fromUtf8(file.readLine()).trimmed());
        if (!match.hasMatch()) return {};
        const auto path = match.captured(2);
        for (const auto &part : path.split('/'))
            if (part.isEmpty() || part == "." || part == ".." || part.endsWith(' ') || part.endsWith('.')) return {};
        if (files.contains(path) || path.compare("launcher.files", Qt::CaseInsensitive) == 0) return {};
        files.insert(path, match.captured(1).toLatin1());
    }
    return files.contains(binary) && files.contains("art/icon.png") ? files : Files();
}

bool safePath(const QString &folder, const QString &name) {
    auto path = folder;
    for (const auto &part : name.split('/')) {
        path += "/" + part;
        if (link(path)) return false;
    }
    return true;
}

#ifdef EGREGORE_ARMADA_SETUP
bool safeDirectory(const QString &path) {
    return path.startsWith('/') && path != "/" && path == QDir::cleanPath(path) &&
           !path.contains(QRegularExpression("[\\x00-\\x1f]")) && safePath({}, path.mid(1));
}

bool regularOrMissing(const QString &path) {
    struct stat info;
    if (::lstat(QFile::encodeName(path).constData(), &info)) return errno == ENOENT;
    return S_ISREG(info.st_mode) && info.st_nlink == 1;
}

QString dataFolder() {
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
}

bool safeRoot(const QString &root) {
    if (!safeDirectory(root) || root == QDir::homePath() || root == dailyFolder() ||
        link(root + "/launcher") || link(root + "/runtime") ||
        !regularOrMissing(root + "/.launcher.lock")) return false;
    const auto data = dataFolder();
    for (const auto &dir : {dailyFolder() + "/current", data + "/Egregore",
                            data + "/egregore-game", data + "/octofox-ship-home"}) {
        if (root == dir || root.startsWith(dir + "/")) return false;
    }
    // A selected subdirectory must not nest a new install inside a Daily
    // version, another managed launcher or its runtime.
    for (auto dir = QFileInfo(root).path(); dir != "/"; dir = QFileInfo(dir).path()) {
        if (QFileInfo::exists(dir + "/.egregore-bundle") ||
            QFileInfo::exists(dir + "/launcher/launcher.files") ||
            QFileInfo::exists(dir + "/.egregore-runtime-v1")) return false;
    }
    return true;
}

// Daily sets its application name to Egregore, without an organization.
// The new launcher's own AppLocalDataLocation points somewhere else.
struct DailyGuard {
    const QString profile = dataFolder() + "/Egregore";
    QLockFile launcher{profile + "/launcher.lock"}, session{profile + "/session.lock"};
    bool acquire() {
        if (!safeDirectory(profile)) return false;
        if (!QFileInfo::exists(profile)) return true; // Leave a new profile to the game.
        launcher.setStaleLockTime(0);
        session.setStaleLockTime(0);
        return regularOrMissing(profile + "/launcher.lock") && regularOrMissing(profile + "/session.lock") &&
               launcher.tryLock(0) && session.tryLock(0);
    }
};
#else
bool regularOrMissing(const QString &path) {
    const QFileInfo info(path);
    return !link(path) && (!info.exists() || info.isFile());
}

bool safeRoot(const QString &root) {
    if (root.isEmpty() || QDir::isRelativePath(root) || QDir(root).isRoot() ||
        root != QDir::cleanPath(root) || root == QDir::homePath() || link(root + "/launcher") ||
        link(root + "/runtime") || !regularOrMissing(root + "/.launcher.lock") ||
        root.contains(QRegularExpression("[\\x00-\\x1f]")) ||
        root.startsWith("//") || root.startsWith(':')) return false;
    for (auto dir = root; !QDir(dir).isRoot();) {
        const auto parent = QFileInfo(dir).absolutePath();
        if (link(dir) || parent == dir) return false;
        dir = parent;
    }
    return true;
}
#endif

// Replacement moves the whole launcher directory. Refuse to move unknown
// entries with it. Removal only needs to check the files it actually touches.
bool safeInventory(const QString &folder, const Files &files, bool replacing) {
    if (files.isEmpty() || !regularOrMissing(folder + inventory)) return false;
    for (const auto &name : files.keys())
        if (!safePath(folder, name) || !regularOrMissing(folder + "/" + name)) return false;
#ifdef Q_OS_WIN
    if (!regularOrMissing(folder + "/Uninstall.exe")) return false;
#endif
    if (!replacing) return true;
    QDirIterator it(folder, QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot,
                    QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const auto name = it.next().mid(folder.size() + 1);
        if (it.fileInfo().isSymLink() || it.fileInfo().isJunction()) return false;
#ifdef Q_OS_WIN
        if (name == "Uninstall.exe") continue;
#endif
        if (it.fileInfo().isDir()) {
            const auto child = files.lowerBound(name + "/");
            if (child == files.end() || !child.key().startsWith(name + "/")) return false;
        } else if (name != "launcher.files" && !files.contains(name)) return false;
    }
    return true;
}

bool writeFile(const QString &path, const QByteArray &data, bool exec) {
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly) || f.write(data) != data.size()) return false;
    if (exec && !f.setPermissions(f.permissions() | QFileDevice::ExeOwner | QFileDevice::ExeUser)) return false;
    return f.commit();
}

// Only files from the installed inventory are owned. Never recursively remove
// a destination selected by the player, even after a failed setup.
bool removeFiles(const QString &dir, const Files &files) {
    if (files.isEmpty() || link(dir)) return false;
    QStringList subdirs;
    bool ok = true;
    for (const auto &name : files.keys()) {
        if (!safePath(dir, name)) { ok = false; continue; }
        const auto path = dir + "/" + name;
        if (QFileInfo::exists(path) && !QFile::remove(path)) ok = false;
        auto parent = QFileInfo(path).path();
        while (parent.startsWith(dir + "/")) {
            if (!subdirs.contains(parent)) subdirs << parent;
            parent = QFileInfo(parent).path();
        }
    }
    std::sort(subdirs.begin(), subdirs.end(), [](const auto &a, const auto &b){return a.size() > b.size();});
    for (const auto &dirName : subdirs) QDir().rmdir(dirName);
#ifdef Q_OS_WIN
    if (QFileInfo::exists(dir + "/Uninstall.exe") && !link(dir + "/Uninstall.exe"))
        ok = QFile::remove(dir + "/Uninstall.exe") && ok;
#endif
    if (ok) ok = QFile::remove(dir + inventory);
    if (ok) QDir().rmdir(dir);
    return ok;
}

#ifdef Q_OS_WIN
QString knownFolder(REFKNOWNFOLDERID id) {
    PWSTR path = nullptr;
    if (FAILED(SHGetKnownFolderPath(id, KF_FLAG_CREATE, nullptr, &path))) return {};
    const auto result = QDir::fromNativeSeparators(QString::fromWCharArray(path));
    CoTaskMemFree(path);
    return result;
}
// A broken .lnk still belongs to the install it names. Do not resolve or
// launch its target, which may already have disappeared during recovery.
bool shortcutTarget(const std::wstring &path, QString &target) {
    IShellLinkW *link = nullptr;
    if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_IShellLinkW, reinterpret_cast<void**>(&link)))) return false;
    IPersistFile *file = nullptr;
    std::wstring raw(32768, L'\0');
    const bool read = SUCCEEDED(link->QueryInterface(IID_IPersistFile, reinterpret_cast<void**>(&file))) &&
                      SUCCEEDED(file->Load(path.c_str(), STGM_READ)) &&
                      link->GetPath(raw.data(), int(raw.size()), nullptr, SLGP_RAWPATH) == S_OK;
    if (file) file->Release();
    link->Release();
    if (read) target = QDir::fromNativeSeparators(QString::fromWCharArray(raw.c_str()));
    return read && !target.isEmpty();
}
bool shortcut(const QString &where, const QString &exe, bool remove) {
    if (where.isEmpty()) return false;
    const auto path = where + "/Egregore.lnk";
    const auto dst = QDir::toNativeSeparators(path).toStdWString();
    // QFileInfo::exists follows Windows shortcuts and can miss a dangling one.
    const auto flags = GetFileAttributesW(dst.c_str());
    if (flags == INVALID_FILE_ATTRIBUTES) {
        const DWORD error = GetLastError();
        if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) return false;
        if (remove) return true;
    } else {
        if (flags & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) return remove;
        QString target;
        if (!shortcutTarget(dst, target)) return false;
        if (target.compare(QDir::fromNativeSeparators(exe), Qt::CaseInsensitive)) return remove;
        if (remove) return DeleteFileW(dst.c_str()) != FALSE;
    }
    IShellLinkW *item = nullptr;
    if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_IShellLinkW, reinterpret_cast<void**>(&item)))) return false;
    const auto entry = QDir::toNativeSeparators(exe).toStdWString();
    const auto dir = QDir::toNativeSeparators(QFileInfo(exe).absolutePath()).toStdWString();
    IPersistFile *stream = nullptr;
    bool done = SUCCEEDED(item->SetPath(entry.c_str())) && SUCCEEDED(item->SetWorkingDirectory(dir.c_str())) &&
                SUCCEEDED(item->SetDescription(L"Egregore")) && SUCCEEDED(item->SetIconLocation(entry.c_str(), 0)) &&
                SUCCEEDED(item->QueryInterface(IID_IPersistFile, reinterpret_cast<void**>(&stream)));
    if (done) done = SUCCEEDED(stream->Save(dst.c_str(), TRUE));
    if (stream) stream->Release();
    item->Release();
    return done;
}
bool integrate(const QString &root, bool desktop, bool remove) {
    const auto exe = installedEntry(root);
    const HRESULT init = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    bool ok = shortcut(knownFolder(FOLDERID_Programs), exe, remove);
    if (desktop) ok = shortcut(knownFolder(FOLDERID_Desktop), exe, remove) && ok;
    if (SUCCEEDED(init)) CoUninitialize();
    if (remove && !ok) return false;
    QSettings registry(reg, QSettings::NativeFormat);
    const auto path = QDir::toNativeSeparators(root);
    if (!remove) {
        registry.setValue("DisplayName", "Egregore");
        registry.setValue("DisplayIcon", QDir::toNativeSeparators(exe));
        registry.setValue("DisplayVersion", "2.3");
        registry.setValue("InstallLocation", path);
        registry.setValue("Publisher", "AbyssTail");
        registry.setValue("URLInfoAbout", "https://abysstail.art/projects/egregore");
        registry.setValue("UninstallString", "\"" + path + "\\launcher\\Uninstall.exe\"");
        registry.setValue("NoModify", 1);
        registry.setValue("NoRepair", 1);
    } else if (registry.value("InstallLocation").toString() == path) {
        registry.remove("");
    }
    registry.sync();
    return ok && registry.status() == QSettings::NoError;
}
#else
enum class ShortcutAction { Install, CheckRemoval, Remove };

QByteArray desktopArgument(const QString &exe) {
    auto quoted = exe;
    for (const auto c : QString("\\\"$`")) quoted.replace(QString(c), "\\" + QString(c));
    quoted.replace("%", "%%").replace("\\", "\\\\");
    return "\"" + quoted.toUtf8() + "\"";
}

#ifdef EGREGORE_ARMADA_SETUP
// Match the command in the main group, never a comment, substring or action.
// Daily's "current" is a symlink. Compare its literal name without following it.
bool dailyEntry(const QByteArray &body) {
    const auto command = dailyFolder() + "/current/launch";
    const auto quoted = desktopArgument(command);
    const auto plain = command.toUtf8().replace("%", "%%");
    const bool canUsePlain = !command.contains(QRegularExpression("[\\s\"'\\\\><~|&;$*?#()`]"));
    bool main = false, action = false, seenEntry = false;
    QByteArray group;
    for (auto line : body.split('\n')) {
        line = line.trimmed();
        if (line.startsWith('[')) {
            group = line;
            if (group == "[Desktop Entry]") {
                if (seenEntry) return false;
                seenEntry = true;
            }
            continue;
        }
        const auto split = line.indexOf('=');
        if (split < 0) continue;
        const auto key = line.left(split).trimmed();
        if (key.startsWith("X-Egregore-")) return false;
        auto value = line.mid(split + 1).trimmed();
        if (group == "[Desktop Entry]" && key == "Type" && value != "Application") return false;
        if (key != "Exec") continue;
        if (group == "[Desktop Entry]" && !main) main = true;
        else if (group == "[Desktop Action Compatibility]" && !action && value.endsWith(" --compatibility")) {
            action = true;
            value.chop(sizeof(" --compatibility") - 1);
        } else return false;
        if (value != quoted && (!canUsePlain || value != plain)) return false;
    }
    return main && !body.contains('\0');
}

bool readEntry(const QString &path, QByteArray &body) {
    QFile file(path);
    if (!regularOrMissing(path) || !file.open(QIODevice::ReadOnly)) return false;
    body = file.read(65537);
    return file.error() == QFile::NoError && !body.isEmpty() && body.size() <= 65536;
}

// QTemporaryFile::rename refuses existing destinations. Publish only complete
// entries, including the pending side of an interrupted Daily switch.
bool newEntry(const QString &path, const QByteArray &body) {
    QTemporaryFile file(path + ".XXXXXX");
    if (!file.open() || file.write(body) != body.size() ||
        !file.setPermissions(file.permissions() | QFileDevice::ExeOwner) ||
        !file.flush() || ::fsync(file.handle()) || !file.rename(path)) return false;
    file.setAutoRemove(false);
    return true;
}

bool armadaShortcut(const QString &path, const QByteArray &entry, const QByteArray &command,
                    ShortcutAction operation) {
    const bool remove = operation != ShortcutAction::Install;
    const bool checkOnly = operation == ShortcutAction::CheckRemoval;
    const QFileInfo info(path);
    const auto backup = info.path() + "/." + info.fileName() + ".daily";
    const auto action = "Actions=Compatibility;\n\n[Desktop Action Compatibility]\n"
                        "Name=Start in compatibility mode\nExec=" + command + " --compatibility\n";
    const auto saved = entry + "X-Egregore-Daily-SHA256=";
    const auto migrated = [&](const QByteArray &original) {
        return saved + QCryptographicHash::hash(original, QCryptographicHash::Sha256).toHex() + "\n" + action;
    };
    if (!regularOrMissing(path)) return remove; // Never follow or unlink a replacement link.
    if (!info.exists()) {
        if (remove) return true;
        return !link(backup) && !QFileInfo::exists(backup) &&
               QDir().mkpath(info.path()) && newEntry(path, entry + action);
    }
    QByteArray current;
    if (!readEntry(path, current)) return false;
    const auto writable = [&] { return ::access(QFile::encodeName(info.path()).constData(), W_OK | X_OK) == 0; };
    if (current == entry + action) return !remove || (checkOnly ? writable() : QFile::remove(path));
    if (current.startsWith(saved)) {
        QByteArray original;
        if (!readEntry(backup, original) || !dailyEntry(original) || current != migrated(original)) return false;
        if (!remove) return true;
        if (checkOnly) return writable();
        return ::rename(QFile::encodeName(backup).constData(), QFile::encodeName(path).constData()) == 0;
    }
    if (!dailyEntry(current)) return remove; // Keep foreign or edited entries untouched.
    // Exchange neighbors on the home filesystem. The original keeps its inode,
    // permissions and trust metadata even if the game lives on removable media.
    // After a crash before the exchange only our exact pending entry can resume.
    if (link(backup)) return remove;
    if (QFileInfo::exists(backup)) {
        QByteArray pending;
        if (!readEntry(backup, pending) || pending != migrated(current)) return remove;
        if (remove) return checkOnly ? writable() : QFile::remove(backup);
    } else {
        if (remove) return true;
        if (!newEntry(backup, migrated(current))) return false;
    }
    return ::renameat2(AT_FDCWD, QFile::encodeName(path).constData(),
                       AT_FDCWD, QFile::encodeName(backup).constData(), RENAME_EXCHANGE) == 0;
}
#endif

bool shortcut(const QString &where, const QString &exe, ShortcutAction operation) {
    const bool remove = operation != ShortcutAction::Install;
    const auto path = where + "/art.abysstail.Egregore.desktop";
    const auto mark = "X-Egregore-Target=" + exe.toUtf8().toHex() + "\n";
#ifdef EGREGORE_ARMADA_SETUP
    if (where == QDir::homePath() || !safeDirectory(where)) return remove;
#else
    if (where.isEmpty() || where == QDir::homePath() || link(path)) return remove;
    if (QFileInfo::exists(path)) {
        if (!QFileInfo(path).isFile()) return remove;
        QFile existing(path);
        if (!existing.open(QIODevice::ReadOnly)) return false;
        const auto entry = existing.read(32768);
        if (existing.error() != QFileDevice::NoError) return false;
        if (!entry.contains("\n" + mark)) return remove;
        existing.close();
        if (remove) return QFile::remove(path);
    } else if (remove) return true;
    if (!QDir().mkpath(where)) return false;
#endif
    auto icon = QFileInfo(exe).path() + "/art/icon.png";
    icon.replace("\\", "\\\\");
    // Some desktop parsers check argv[0] before expanding %% to %. Keep
    // that field constant and pass the absolute executable without a shell.
    const auto command = "/usr/bin/env -- " + desktopArgument(exe);
    const auto body = "[Desktop Entry]\nType=Application\nName=Egregore\nExec=" + command +
                      "\nIcon=" + icon.toUtf8() + "\nCategories=Game;RolePlaying;\nTerminal=false\n"
                      "StartupWMClass=egregore-launcher\nStartupNotify=true\n" + mark;
#ifdef EGREGORE_ARMADA_SETUP
    return armadaShortcut(path, body, command, operation);
#else
    return writeFile(path, body, true);
#endif
}
bool integrate(const QString &root, bool desktop, ShortcutAction operation) {
    auto data = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    auto home = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
    bool ok = !data.isEmpty() && shortcut(data + "/applications", installedEntry(root), operation);
#ifdef EGREGORE_ARMADA_SETUP
    if (!ok) return false;
#endif
    if (desktop) ok = shortcut(home, installedEntry(root), operation) && ok;
    return ok;
}
bool integrate(const QString &root, bool desktop, bool remove) {
    return integrate(root, desktop, remove ? ShortcutAction::Remove : ShortcutAction::Install);
}
#endif
} // namespace

QString defaultFolder() {
#ifdef Q_OS_WIN
    return qEnvironmentVariable("LOCALAPPDATA", QDir::homePath()) + "/Programs/Egregore";
#elif defined(EGREGORE_ARMADA_SETUP)
    return dailyFolder() + "/managed";
#else
    return QDir::homePath() + "/Games/Egregore";
#endif
}

QString installedEntry(const QString &root) {
    return root + "/launcher/" + binary;
}

bool isInstalled(const QString &root) {
    const auto path = root + "/launcher";
    if (!safeRoot(root) || !regularOrMissing(path + inventory)) return false;
    return !link(root) && !link(path) && !catalog(path).isEmpty();
}

bool sameLauncher(const QString &root) {
    const auto installed = catalog(root + "/launcher");
    return !installed.isEmpty() && installed == catalog(QCoreApplication::applicationDirPath());
}

bool shortcuts(const QString &root, bool desktop) {
    if (!isInstalled(root)) return false;
#ifdef EGREGORE_ARMADA_SETUP
    const auto dir = root + "/launcher";
    for (const auto &name : {binary, QStringLiteral("art/icon.png")}) {
        const auto path = dir + "/" + name;
        if (!safePath(dir, name) || !regularOrMissing(path) || !QFileInfo(path).isFile()) return false;
    }
    if (!QFileInfo(installedEntry(root)).isExecutable()) return false;
    DailyGuard daily;
    if (!daily.acquire()) return false;
#endif
    return integrate(root, desktop, false);
}

#ifdef EGREGORE_ARMADA_SETUP
LauncherRemoval prepareRemoval(const QString &root) {
    if (!isInstalled(root)) return {"folder", {}};
    auto daily = std::make_shared<DailyGuard>();
    if (!daily->acquire()) return {"busy", {}};
    const auto folder = root + "/launcher";
    const auto files = catalog(folder);
    // Inspect both backups before deleting the game or changing either entry.
    if (!safeInventory(folder, files, false) ||
        !integrate(root, true, ShortcutAction::CheckRemoval)) return {"io", {}};
    return {{}, [root, folder, files, daily] {
        // The captured guard keeps Daily out until the engine finishes. Still
        // recheck the inventory and shortcuts in case the user edited them.
        if (!isInstalled(root)) return false;
        QLockFile gate(root + "/.launcher.lock");
        gate.setStaleLockTime(0);
        if (!gate.tryLock(0) || catalog(folder) != files || !safeInventory(folder, files, false) ||
            !integrate(root, true, ShortcutAction::CheckRemoval) ||
            !integrate(root, true, ShortcutAction::Remove) ||
            !removeFiles(folder, files)) return false;
        gate.unlock();
        QDir().rmdir(root);
        return true;
    }};
}
#endif

bool removeLauncher(const QString &root, bool fromSetup) {
#ifdef EGREGORE_ARMADA_SETUP
    Q_UNUSED(fromSetup)
    auto removal = prepareRemoval(root);
    return removal.finish && removal.finish();
#else
    if (!isInstalled(root)) return false;
    const auto folder = root + "/launcher";
    const auto files = catalog(folder);
    if (!safeInventory(folder, files, false)) return false;
    if (!integrate(root, true, true)) return false;
#ifdef Q_OS_WIN
    // The installed executable needs NSIS to clean up after exit. The
    // downloaded installer runs from its own temporary directory.
    if (!fromSetup) return true;
#else
    Q_UNUSED(fromSetup)
#endif
    if (!removeFiles(folder, files)) return false;
    QDir().rmdir(root);
    return true;
#endif
}

#ifdef EGREGORE_ARMADA_SETUP
QString libraryDirectory(const QString &root) {
    // Never let an install path add search directories or expand loader tokens.
    static const QRegularExpression special(R"([:;]|\$\{?(?:ORIGIN|LIB|PLATFORM))");
    if (!QDir::isAbsolutePath(root) || root.contains(special)) return {};
    return root + "/launcher/lib";
}
#endif

QString install(const QString &root, bool desktop, const std::function<void(int)> &progress) {
    const auto base = QCoreApplication::applicationDirPath();
    const auto target = root + "/launcher";
    if (!safeRoot(root) || (QFileInfo::exists(root) && !QDir(root).isReadable())) return "folder";
#ifdef EGREGORE_ARMADA_SETUP
    Q_UNUSED(desktop)
    if (libraryDirectory(root).isEmpty()) return "folder";
    DailyGuard daily;
    if (!daily.acquire()) return "busy";
#elif defined(Q_OS_WIN)
    if (root.size() > 100) return "long";
#endif
    if (!QDir().mkpath(root) || !QFileInfo(root).isDir()) return "folder";
    const auto old = catalog(target);
    if (old.isEmpty() && !QDir(root).isEmpty(QDir::AllEntries|QDir::Hidden|QDir::System|QDir::NoDotAndDotDot)) return "folder";
    const auto files = catalog(base);
    if (files.isEmpty()) return "corrupt";
    QLockFile gate(root + "/.launcher.lock");
    gate.setStaleLockTime(0);
    if (!gate.tryLock(0)) return "busy";
    if (catalog(target) != old || (!old.isEmpty() && !safeInventory(target, old, true))) return "folder";

    QTemporaryDir stage(root + "/.egregore-XXXXXX");
    if (!stage.isValid()) return "io";
    const auto staged = stage.path() + "/launcher";
    int copied = 0;
    for (auto it = files.cbegin(); it != files.cend(); ++it) {
        auto from = it.key() == binary ? source : it.key();
        if (!safePath(base, from)) return "corrupt";
        QFile file(base + "/" + from);
        if (!QFileInfo(file.fileName()).isFile()) return "corrupt";
        if (!file.open(QIODevice::ReadOnly) || file.size() > 160*1024*1024) return "corrupt";
        const auto data = file.readAll();
        if (QCryptographicHash::hash(data, QCryptographicHash::Sha256).toHex() != it.value()) return "corrupt";
        const auto dest = staged + "/" + it.key();
        if (!QDir().mkpath(QFileInfo(dest).absolutePath()) ||
            !writeFile(dest, data, it.key() == binary)) return "io";
        if (progress) progress(100 * ++copied / files.size());
    }
    if (!QFile::copy(base + inventory, staged + inventory)) return "io";
    if (catalog(staged) != files) return "corrupt";
#ifdef Q_OS_WIN
    if (!QFile::copy(base + "/Uninstall.exe", staged + "/Uninstall.exe")) return "io";
#elif defined(EGREGORE_ARMADA_SETUP)
    // On a noexec card, keep the existing installation and its shortcuts.
    if (::access(QFile::encodeName(staged + "/" + binary).constData(), X_OK)) return "folder";
#endif
    // A replacement must stay reversible until the new launcher is in place.
    if (!safeRoot(root) || catalog(target) != old ||
        (!old.isEmpty() && !safeInventory(target, old, true))) return "folder";
    const auto previous = stage.path() + "-previous";
    if (!old.isEmpty() && !QDir().rename(target, previous)) return "busy";
    if (!QDir().rename(staged, target)) {
        if (!old.isEmpty()) QDir().rename(previous, target);
        return "io";
    }
    if (!old.isEmpty()) removeFiles(previous, old);
#ifndef EGREGORE_ARMADA_SETUP
    if (!shortcuts(root, desktop)) return "linkError";
#endif
    return {};
}
}
