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
#endif

namespace Delivery {
namespace {
const auto owner = QByteArray("Egregore Desktop / AbyssTail / v1\n");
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
bool shortcut(const QString &where, const QString &exe, bool remove) {
    if (where.isEmpty()) return false;
    const auto path = where + "/Egregore.lnk";
    if (QFileInfo::exists(path)) {
        if (QFileInfo(path).symLinkTarget().compare(exe, Qt::CaseInsensitive)) return false;
        if (remove) return QFile::remove(path);
    } else if (remove) return true;
    IShellLinkW *item = nullptr;
    if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_IShellLinkW, reinterpret_cast<void**>(&item)))) return false;
    const auto entry = QDir::toNativeSeparators(exe).toStdWString();
    const auto dir = QDir::toNativeSeparators(QFileInfo(exe).absolutePath()).toStdWString();
    const auto dst = QDir::toNativeSeparators(path).toStdWString();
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
    QSettings registry(reg, QSettings::NativeFormat);
    const auto path = QDir::toNativeSeparators(root);
    if (!remove) {
        registry.setValue("DisplayName", "Egregore");
        registry.setValue("DisplayIcon", QDir::toNativeSeparators(exe));
        registry.setValue("DisplayVersion", "1.0");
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
bool shortcut(const QString &where, const QString &exe, bool remove) {
    if (where.isEmpty() || where == QDir::homePath()) return false;
    const auto path = where + "/art.abysstail.Egregore.desktop";
    const auto mark = "X-Egregore-Target=" + exe.toUtf8().toHex() + "\n";
    if (link(path)) return false;
    if (QFileInfo::exists(path)) {
        QFile existing(path);
        if (!existing.open(QIODevice::ReadOnly) || !existing.read(32768).contains(mark)) return false;
        existing.close();
        if (remove) return QFile::remove(path);
    } else if (remove) return true;
    if (!QDir().mkpath(where)) return false;
    auto quoted = exe;
    for (const auto c : QString("\\\"$`")) quoted.replace(QString(c), "\\" + QString(c));
    quoted.replace("%", "%%").replace("\\", "\\\\");
    auto icon = QFileInfo(exe).path() + "/art/icon.png";
    icon.replace("\\", "\\\\");
    // Some desktop parsers check argv[0] before expanding %% to %. Keep
    // that field constant and pass the absolute executable without a shell.
    const auto body = "[Desktop Entry]\nType=Application\nName=Egregore\nExec=/usr/bin/env -- \"" + quoted.toUtf8() +
                      "\"\nIcon=" + icon.toUtf8() + "\nCategories=Game;RolePlaying;\nTerminal=false\n"
                      "StartupWMClass=egregore-launcher\nStartupNotify=true\n" + mark;
    return writeFile(path, body, true);
}
bool integrate(const QString &root, bool desktop, bool remove) {
    auto data = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    auto home = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
    bool ok = !data.isEmpty() && shortcut(data + "/applications", installedEntry(root), remove);
    if (desktop) ok = shortcut(home, installedEntry(root), remove) && ok;
    return ok;
}
#endif
} // namespace

QString defaultFolder() {
#ifdef Q_OS_WIN
    return qEnvironmentVariable("LOCALAPPDATA", QDir::homePath()) + "/Programs/Egregore";
#else
    return QDir::homePath() + "/Games/Egregore";
#endif
}

QString installedEntry(const QString &root) {
    return root + "/launcher/" + binary;
}

bool isInstalled(const QString &root) {
    const auto path = root + "/launcher";
    return !link(root) && !link(path) && !catalog(path).isEmpty();
}

bool shortcuts(const QString &root, bool desktop) {
    return isInstalled(root) && integrate(root, desktop, false);
}

bool removeLauncher(const QString &root) {
    if (!isInstalled(root)) return false;
    integrate(root, true, true);
#ifndef Q_OS_WIN
    const auto folder = root + "/launcher";
    if (!removeFiles(folder, catalog(folder))) return false;
    QDir().rmdir(root);
#endif
    // Windows keeps the running binary locked. Its embedded NSIS uninstaller
    // performs the file-list cleanup only after the engine has exited cleanly.
    return true;
}

QString install(const QString &root, bool desktop) {
    const auto base = QCoreApplication::applicationDirPath();
    const auto target = root + "/launcher";
    if (root.isEmpty() || QDir::isRelativePath(root) || QDir(root).isRoot() ||
        root == QDir::homePath() || link(root) || link(target) || link(root + "/runtime") ||
        root.contains(QRegularExpression("[\\x00-\\x1f]")) ||
        root.startsWith("//") || root.startsWith(':')) return "folder";
#ifdef Q_OS_WIN
    if (root.size() > 100) return "long";
#endif
    for (auto dir = root; !QDir(dir).isRoot();) {
        const auto parent = QFileInfo(dir).absolutePath();
        if (link(dir) || parent == dir) return "folder";
        dir = parent;
    }
    if (!QDir().mkpath(root) || !QFileInfo(root).isDir()) return "folder";
    const auto old = catalog(target);
    if (old.isEmpty() && !QDir(root).isEmpty(QDir::AllEntries|QDir::Hidden|QDir::System|QDir::NoDotAndDotDot)) return "folder";
    const auto files = catalog(base);
    if (files.isEmpty()) return "corrupt";
    QLockFile gate(root + "/.launcher.lock");
    gate.setStaleLockTime(0);
    if (!gate.tryLock(0)) return "busy";

    QTemporaryDir stage(root + "/.egregore-XXXXXX");
    if (!stage.isValid()) return "io";
    const auto staged = stage.path() + "/launcher";
    for (auto it = files.cbegin(); it != files.cend(); ++it) {
        auto from = it.key() == binary ? source : it.key();
        if (!safePath(base, from)) return "corrupt";
        QFile file(base + "/" + from);
        if (!file.open(QIODevice::ReadOnly) || file.size() > 160*1024*1024) return "corrupt";
        const auto data = file.readAll();
        if (QCryptographicHash::hash(data, QCryptographicHash::Sha256).toHex() != it.value()) return "corrupt";
        const auto dest = staged + "/" + it.key();
        if (!QDir().mkpath(QFileInfo(dest).absolutePath()) ||
            !writeFile(dest, data, it.key() == binary)) return "io";
    }
    if (!QFile::copy(base + inventory, staged + inventory)) return "io";
#ifdef Q_OS_WIN
    if (!QFile::copy(base + "/Uninstall.exe", staged + "/Uninstall.exe")) return "io";
#endif
    // A replacement must stay reversible until the new launcher is in place.
    const auto previous = stage.path() + "-previous";
    if (!old.isEmpty() && !QDir().rename(target, previous)) return "busy";
    if (!QDir().rename(staged, target)) {
        if (!old.isEmpty()) QDir().rename(previous, target);
        return "io";
    }
    if (!old.isEmpty()) removeFiles(previous, old);
    if (!shortcuts(root, desktop)) return "linkError";
    return {};
}
}
