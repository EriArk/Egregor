// SPDX-License-Identifier: GPL-3.0-or-later
#include "engine.h"
#include <QDir>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLockFile>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QStorageInfo>
#include <QThread>
#include <QTimer>
#include <QUuid>
#include <openssl/evp.h>
#include <openssl/pem.h>
#include <algorithm>
#include <atomic>
#include <memory>
#include <utility>
#ifdef Q_OS_WIN
#include <qt_windows.h>
#endif

namespace Egregore {
namespace {
constexpr int blockSize = 4 * 1024 * 1024;
constexpr int indexLimit = 8 * 1024 * 1024;
constexpr qint64 packageLimit = 8LL * 1024 * 1024 * 1024;
constexpr int minimumBuild = 62;
constexpr int firstDesktopV2 = 64;
constexpr int inFlight = 4;
#ifdef Q_OS_WIN
const QString target = "windows-x86_64", entry = "egregore.exe", player = "godot.exe";
#elif defined(Q_OS_LINUX) && (defined(Q_PROCESSOR_ARM_64) || (defined(EGREGORE_ENGINE_TEST) && defined(EGREGORE_TEST_ARMADA)))
const QString target = "armada-aarch64", entry = "egregore", player = "godot";
#else
const QString target = "linux-x86_64", entry = "egregore", player = "godot";
#endif
const bool armada = target == "armada-aarch64";
// A cold TLS handshake on Armada can outlast the desktop index deadlines.
const int indexIdleMs = armada ? 20000 : 8000;
const int indexWallMs = armada ? 30000 : 12000;
const QString channel = QStringLiteral("https://abysstail.art/downloads/egregore/") +
                        (armada ? "v1/" : "v2/") + target + "/";
const QByteArray marker = "art.abysstail.Egregore runtime v1 " + target.toLatin1() + "\n";
const QString markerFile = "/.egregore-runtime-v1";

struct Failure { QString code; };
struct Pause {};
void require(bool ok, const char *code = "manifest") {
    if (!ok) throw Failure{QString::fromLatin1(code)};
}
QString message(const QString &code) {
    if (code == "busy") return "Another Egregore launcher is using this installation. Close it and retry.";
    if (code == "folder") return "Choose a writable, local installation folder without links.";
    if (code == "signature") return "The update signature could not be verified. Try again later.";
    if (code == "manifest") return "The update list is invalid for this launcher. Check for a newer launcher.";
    if (code == "rollback") return "An older or conflicting update was refused. Retry later.";
    if (code == "network") return "Could not reach the download service. Check the connection and retry.";
    if (code == "timeout") return "The server took too long to respond. Try again.";
    if (code == "space") return "Free some storage space and retry the download.";
    if (code == "corrupt") return "The game files failed verification. Run repair to try again.";
    return "Could not read or write game files. Check folder permissions and retry.";
}

using Hash = QByteArray;  // Lowercase SHA-256 hex, also the only remote object name.
class Sha256 {
    std::unique_ptr<EVP_MD_CTX, decltype(&EVP_MD_CTX_free)> context{EVP_MD_CTX_new(), EVP_MD_CTX_free};
public:
    Sha256() {
        require(context && EVP_DigestInit_ex(context.get(), EVP_sha256(), nullptr) == 1, "io");
    }
    void append(const QByteArray &data) {
        require(EVP_DigestUpdate(context.get(), data.constData(), data.size()) == 1, "io");
    }
    Hash finish() {
        unsigned char result[EVP_MAX_MD_SIZE];
        unsigned int length = 0;
        require(EVP_DigestFinal_ex(context.get(), result, &length) == 1 && length == 32, "io");
        return QByteArray(reinterpret_cast<const char *>(result), 32).toHex();
    }
};
Hash digest(const QByteArray &bytes) {
    Sha256 sha;
    sha.append(bytes);
    return sha.finish();
}
bool validHash(const QString &text) {
    static const QRegularExpression hex(R"(\A[0-9a-f]{64}\z)");
    return hex.match(text).hasMatch();
}
Hash readHash(const QString &text) {
    require(validHash(text));
    return text.toLatin1();
}
QByteArray unbase64(const QJsonValue &value) {
    const auto text = value.toString().toLatin1();
    const auto data = QByteArray::fromBase64(text, QByteArray::AbortOnBase64DecodingErrors);
    require(!data.isEmpty() && data.toBase64() == text, "signature");
    return data;
}

struct File {
    QString name, role;
    qint64 bytes = 0;
    Hash sha;
    QList<Hash> blocks;
    bool executable() const { return role == "entry" || role == "runtime"; }
};
struct Object { Hash sha; int size; QList<Hash> members; };
struct Package {
    QByteArray envelope;
    Hash id;
    int build = 0;
    qint64 bytes = 0;
    QList<File> files;
    QHash<Hash, int> sizes;
    QList<Object> objects;
};

void checkName(const QString &name, QSet<QString> &files, QHash<QString, QString> &folders) {
    static const QRegularExpression allowed(R"(\A[A-Za-z0-9._+()\[\]@',= \-]{1,128}\z)");
    static const QRegularExpression reserved(R"(\A(con|prn|aux|nul|com[0-9]|lpt[0-9])\z)");
    QString path;
    const auto parts = name.split('/');
    require(name.size() <= 240 && parts.size() <= 16);
    for (int i = 0; i < parts.size(); ++i) {
        const auto &part = parts.at(i);
        require(allowed.match(part).hasMatch() && !part.startsWith('.') && !part.endsWith('.')
                && !part.startsWith(' ') && !part.endsWith(' ')
                && !reserved.match(part.section('.', 0, 0).trimmed().toLower()).hasMatch());
        path += (i ? "/" : "") + part;
        const auto key = path.toLower();
        require(!files.contains(key));
        if (i + 1 == parts.size()) {
            require(!folders.contains(key));
            files.insert(key);
        } else {
            require(folders.value(key, path) == path);
            folders.insert(key, path);
        }
    }
}

// Verify the original bytes. Never reserialize untrusted JSON for signature checking.
Package parse(const QByteArray &envelope, const QByteArray &pem) {
    require(envelope.size() <= indexLimit);
    const auto env = QJsonDocument::fromJson(envelope).object();
    require(env.size() == 2, "signature");
    const auto raw = unbase64(env["payload"]), sig = unbase64(env["signature"]);
    require(sig.size() == 64, "signature");
    std::unique_ptr<BIO, decltype(&BIO_free)> bio(BIO_new_mem_buf(pem.data(), int(pem.size())), BIO_free);
    std::unique_ptr<EVP_PKEY, decltype(&EVP_PKEY_free)> key(
        bio ? PEM_read_bio_PUBKEY(bio.get(), nullptr, nullptr, nullptr) : nullptr, EVP_PKEY_free);
    std::unique_ptr<EVP_MD_CTX, decltype(&EVP_MD_CTX_free)> ctx(EVP_MD_CTX_new(), EVP_MD_CTX_free);
    require(key && EVP_PKEY_is_a(key.get(), "ED25519") && ctx &&
            EVP_DigestVerifyInit(ctx.get(), nullptr, nullptr, nullptr, key.get()) == 1 &&
            EVP_DigestVerify(ctx.get(), reinterpret_cast<const unsigned char *>(sig.data()), sig.size(),
                             reinterpret_cast<const unsigned char *>(raw.data()), raw.size()) == 1, "signature");

    const auto doc = QJsonDocument::fromJson(raw).object();
    require(doc.size() == 6 && doc["format"] == "egregore-desktop-v1" &&
            doc["app"] == "art.abysstail.Egregore" && doc["target"] == target &&
            doc["groups"].isObject() && doc["files"].isArray());
    Package result;
    result.build = doc["build"].toInt();
    require(result.build >= minimumBuild, "rollback");
    result.envelope = envelope;
    result.id = digest(raw);
    const auto list = doc["files"].toArray();
    require(list.size() <= 16384);
    QSet<QString> names;
    QHash<QString, QString> folders;
    bool hasEntry = false, hasPlayer = false, hasPack = false, hasNotice = false;
    for (const auto value : list) {
        const auto item = value.toObject();
        require(item.size() == 5 && item["chunks"].isArray());
        File f;
        f.name = item["name"].toString();
        checkName(f.name, names, folders);
        f.role = item["role"].toString();
        f.bytes = item["bytes"].toInteger(-1);
        require(f.bytes >= 0 && f.bytes <= packageLimit - result.bytes);
        require(f.role == "entry" || f.role == "runtime" || f.role == "notice" || f.role == "data");
        require((f.name == entry) == (f.role == "entry"));
        hasEntry |= f.name == entry && f.bytes >= 64;
        hasPlayer |= f.name == player && f.role == "runtime" && f.bytes >= 64;
        hasPack |= f.name == "godot.pck" && f.role == "data" && f.bytes >= 4;
        hasNotice |= f.role == "notice" && f.bytes > 0;
        result.bytes += f.bytes;
        f.sha = readHash(item["sha256"].toString());
        const auto chunks = item["chunks"].toArray();
        require(chunks.size() == (f.bytes + blockSize - 1) / blockSize);
        qint64 remaining = f.bytes;
        for (const auto block : chunks) {
            const auto sha = readHash(block.toString());
            const int size = int(qMin<qint64>(remaining, blockSize));
            require(result.sizes.value(sha, size) == size);
            f.blocks.append(sha);
            result.sizes.insert(sha, size);
            remaining -= size;
        }
        if (f.bytes <= blockSize) require(f.sha == (f.bytes ? f.blocks.first() : digest({})));
        result.files.append(std::move(f));
    }
    require(hasEntry && hasPlayer && hasPack && hasNotice);

    // Grouped small blocks use signed member order and implied offsets. No archive
    // parser or executable extraction script participates in the installation.
    QSet<Hash> collected;
    const auto groups = doc["groups"].toObject();
    for (auto it = groups.begin(); it != groups.end(); ++it) {
        Object obj{readHash(it.key()), 0, {}};
        const auto members = it.value().toArray();
        require(!result.sizes.contains(obj.sha) && members.size() >= 2);
        for (const auto member : members) {
            const auto sha = readHash(member.toString());
            const auto size = result.sizes.value(sha);
            require(!collected.contains(sha) && size > 0 && size <= blockSize / 16 &&
                    size <= blockSize - obj.size);
            obj.size += size;
            obj.members.append(sha);
            collected.insert(sha);
        }
        result.objects.append(std::move(obj));
    }
    for (auto it = result.sizes.cbegin(); it != result.sizes.cend(); ++it) {
        if (!collected.contains(it.key())) result.objects.append({it.key(), it.value(), {it.key()}});
    }
    std::sort(result.objects.begin(), result.objects.end(), [](const Object &a, const Object &b) {
        return a.size != b.size ? a.size > b.size : a.sha < b.sha;
    });
    return result;
}

bool link(const QFileInfo &info) {
    if (info.isSymLink()) return true;  // Includes dangling symlinks and Windows shortcuts.
#ifdef Q_OS_WIN
    const auto native = (QStringLiteral("\\\\?\\") +
                         QDir::toNativeSeparators(info.absoluteFilePath())).toStdWString();
    const DWORD flags = GetFileAttributesW(native.c_str());
    if (flags == INVALID_FILE_ATTRIBUTES) {
        const DWORD error = GetLastError();
        require(error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND, "folder");
    }
    return (flags != INVALID_FILE_ATTRIBUTES) && (flags & FILE_ATTRIBUTE_REPARSE_POINT);
#else
    return false;
#endif
}

bool directoryExists(const QString &path) {
    const QFileInfo info(path);
    require(!link(info) && (!info.exists() || info.isDir()), "folder");
    return info.isDir();
}
bool regular(const QString &path) {
    const QFileInfo info(path);
    require(!link(info) && (!info.exists() || info.isFile()), "folder");
    return info.isFile();
}
void makeDirectory(const QString &path) {
    if (!directoryExists(path)) {
        QDir().mkdir(path);
        require(directoryExists(path), "folder");
    }
}
void makeRoot(const QString &root) {
    require(!root.isEmpty() && QDir::isAbsolutePath(root) && !root.startsWith("//")
            && !root.startsWith(':') && !QDir(root).isRoot() && !root.contains(QChar::Null), "folder");
    QStringList paths;
    for (auto current = root; !QDir(current).isRoot(); ) {
        paths.prepend(current);
        auto parent = QFileInfo(current).absolutePath();
        require(parent != current && paths.size() < 256, "folder");
        current = parent;
    }
    for (const auto &path : paths) makeDirectory(path);
}

QByteArray readOptional(const QString &path, int limit) {
    if (!regular(path)) return {};
    QFile file(path);
    require(file.open(QIODevice::ReadOnly), "io");
    if (file.size() > limit) return {};
    auto data = file.read(limit + 1);
    require(file.error() == QFile::NoError, "io");
    return data.size() <= limit ? data : QByteArray();
}
void atomicWrite(const QString &path, const QByteArray &data) {
    regular(path);
    QSaveFile next(path);
    next.setDirectWriteFallback(false);
    require(next.open(QIODevice::WriteOnly) && next.write(data) == data.size() && next.commit(), "io");
}

const QDir::Filters allEntries = QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot;
QStringList entries(const QString &path) {
    const QDir dir(path);
    require(dir.isReadable(), "io");
    return dir.entryList(allEntries, QDir::NoSort);
}
bool validSlot(const QString &text) {
    static const QRegularExpression uuid(R"(\A[a-f0-9]{32}\z)");
    return uuid.match(text).hasMatch();
}

// The executable search path must not contain any unsigned plugin or library.
// Scan only signed subdirectories and never traverse an unexpected link.
struct Contents {
    QSet<QString> files;
    QSet<QString> directories;
    bool extras = false;
    bool scan(const QString &path, const Package &index) {
        if (!directoryExists(path)) return false;
        QSet<QString> wantedFiles, wantedDirectories;
        for (const auto &file : index.files) {
            wantedFiles.insert(file.name);
            for (int pos = file.name.indexOf('/'); pos >= 0; pos = file.name.indexOf('/', pos + 1))
                wantedDirectories.insert(file.name.left(pos));
        }
        QStringList pending{QString()};
        while (!pending.isEmpty()) {
            const auto prefix = pending.takeLast();
            const QDir dir(path + "/" + prefix);
            require(dir.isReadable(), "io");
            const auto items = dir.entryInfoList(allEntries, QDir::NoSort);
            for (const auto &info : items) {
                require(!link(info), "folder");
                const auto name = prefix + info.fileName();
                if (info.isDir() && wantedDirectories.contains(name)) {
                    directories.insert(name);
                    pending.append(name + '/');
                } else if (info.isFile() && wantedFiles.contains(name)) {
                    files.insert(name);
                } else {
                    extras = true;
                }
            }
        }
        return !extras && files == wantedFiles;
    }
};

struct Source { QString path; qint64 offset; };
using Sources = QHash<Hash, Source>;
struct Need {
    QList<Object> missing;
    qint64 bytes = 0;
};

void mapObject(const Package &pkg, const Object &object, const QString &path, Sources &sources) {
    qint64 offset = 0;
    for (const auto &member : object.members) {
        sources.insert(member, {path, offset});
        offset += pkg.sizes.value(member);
    }
}

// Each reply has a hard body limit before it is read, plus inactivity and
// wall-clock deadlines. Untrusted data never contributes a URL or local path.
class Transfer {
    struct Job {
        Object object;
        QNetworkReply *reply;
        QElapsedTimer age;
    };
    const QString origin;
    const std::atomic_bool &pause;
    QNetworkAccessManager manager;

public:
    Transfer(QString base, const std::atomic_bool &flag)
        : origin(std::move(base)), pause(flag) {}

    QByteArray index() {
        QByteArray data;
        fetch({Object{{}, indexLimit, {}}}, [&data](const Object &, const QByteArray &bytes) {
            data = bytes;
        }, [](qint64){});
        return data;
    }

    void fetch(const QList<Object> &objects,
               const std::function<void(const Object &, const QByteArray &)> &save,
               const std::function<void(qint64)> &progress) {
        QEventLoop loop;
        QTimer poll;
        poll.setInterval(60);
        QObject::connect(&poll, &QTimer::timeout, &loop, &QEventLoop::quit);
        poll.start();
        QList<Job> jobs;
        qint64 saved = 0;
        int next = 0;
        while (next < objects.size() || !jobs.isEmpty()) {
            if (pause) throw Pause{};
            while (next < objects.size() && jobs.size() < inFlight) {
                const auto &object = objects.at(next++);
                const bool index = object.sha.isEmpty();
                QNetworkRequest request(QUrl(origin + (index ? QString("index.json")
                                                      : "objects/" + QString::fromLatin1(object.sha))));
                request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
                request.setAttribute(QNetworkRequest::CookieLoadControlAttribute, QNetworkRequest::Manual);
                request.setAttribute(QNetworkRequest::CookieSaveControlAttribute, QNetworkRequest::Manual);
                request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::AlwaysNetwork);
                request.setRawHeader("Accept-Encoding", "identity");
                request.setRawHeader("User-Agent", "EgregoreLauncher/1");
                if (index) request.setRawHeader("Cache-Control", "no-cache");
                request.setTransferTimeout(index ? indexIdleMs : 20000);
                auto *reply = manager.get(request);
                reply->setReadBufferSize(object.size + 1);
                QObject::connect(reply, &QNetworkReply::finished, &loop, &QEventLoop::quit);
                jobs.append({object, reply, {}});
                jobs.last().age.start();
            }
            qint64 pending = 0;
            for (int i = int(jobs.size()) - 1; i >= 0; --i) {
                const auto &job = jobs.at(i);
                const auto &obj = job.object;
                const bool index = obj.sha.isEmpty();
                auto *reply = job.reply;
                require(job.age.elapsed() < (index ? indexWallMs : 120000), "timeout");
                require(reply->bytesAvailable() <= obj.size, "corrupt");
                if (!reply->isFinished()) {
                    pending += reply->bytesAvailable();
                    continue;
                }
                require(reply->error() != QNetworkReply::TimeoutError &&
                        reply->error() != QNetworkReply::OperationCanceledError, "timeout");
                require(reply->error() == QNetworkReply::NoError &&
                        reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200, "network");
                auto data = reply->read(obj.size + 1);
                require(index || (data.size() == obj.size && digest(data) == obj.sha), "corrupt");
                save(obj, data);
                saved += data.size();
                reply->deleteLater();
                jobs.removeAt(i);
            }
            progress(saved + pending);
            if (!jobs.isEmpty() && (next == objects.size() || jobs.size() == inFlight)) loop.exec();
        }
    }
};
} // namespace

struct Engine::Impl {
    enum class Action { Check, Install, Repair, Uninstall };
    Engine *owner;
    const QString root, runtime, versions, objects;
    const QByteArray publicKey, previousKey;
    const OfflineGame bundled;
    QString origin = channel;
    QThread thread;
    QObject *worker = new QObject;
    std::atomic_bool paused = false;
    Status visible;
    QString visibleDirectory;

    // Worker-thread state. A single long-lived lock covers the download, the
    // atomic pointer switch and the lifetime of a game launched by this engine.
    std::unique_ptr<QLockFile> lock;
    Status status;
    QString activeDirectory;
    QElapsedTimer lastReport;

    Impl(Engine *engine, QString folder, QByteArray key, OfflineGame offline, QByteArray previous)
        : owner(engine), root(QDir::cleanPath(QDir::fromNativeSeparators(folder))),
          runtime(root + "/runtime"), versions(runtime + "/versions"), objects(runtime + "/objects"),
          publicKey(std::move(key)), previousKey(std::move(previous)), bundled(std::move(offline)) {
        visible.path = root;
        worker->moveToThread(&thread);
        QObject::connect(&thread, &QThread::finished, worker, &QObject::deleteLater);
        thread.start();
    }
    ~Impl() {
        paused = true;
        thread.quit();
        thread.wait();
    }
    void begin(Action action) {
        if (visible.busy) return;
        paused = false;
        visible.busy = true;
        visible.state = State::Checking;
        visible.canCancel = action != Action::Uninstall;
        visible.error.clear();
        visible.code.clear();
        QMetaObject::invokeMethod(worker, [this, action] { run(action); }, Qt::QueuedConnection);
    }
    void post() {
        lastReport.start();
        QMetaObject::invokeMethod(owner, [this, view = status, folder = activeDirectory] {
            visible = view;
            visibleDirectory = folder;
            const auto cb = owner->changed;
            if (cb) cb(view);
        }, Qt::QueuedConnection);
    }
    void phase(State next, qint64 bytes = 0) {
        status.state = next;
        status.progressBytes = bytes;
        status.doneBytes = 0;
        post();
    }
    void progress(qint64 done) {
        status.doneBytes = done;
        if (lastReport.elapsed() >= 60 || done == status.progressBytes) post();
    }
    void stopIfPaused() const {
        if (paused) throw Pause{};
    }

    void claim() {
        makeRoot(root);
        makeDirectory(runtime);
        const QString stamp = runtime + markerFile;
        if (entries(runtime).isEmpty()) atomicWrite(stamp, marker);
        require(readOptional(stamp, 100) == marker, "folder");
        const QString gate = runtime + "/.engine.lock";
        regular(gate);
        if (!lock) {
            auto file = std::make_unique<QLockFile>(gate);
            file->setStaleLockTime(0);
            if (!file->tryLock(0)) throw Failure{file->error() == QLockFile::LockFailedError ? "busy" : "io"};
            lock = std::move(file);
        }
        makeDirectory(versions);
        makeDirectory(objects);
    }

    bool pinned(const QByteArray &index) const {
        return !bundled.indexSha256.isEmpty() && digest(index) == bundled.indexSha256;
    }
    Package currentIndex(const QByteArray &raw) const {
        auto pkg = parse(raw, publicKey);
        require(armada || pkg.build >= firstDesktopV2, "rollback");
        return pkg;
    }
    Package cached(const QString &path, bool installed = false) const {
        const auto raw = readOptional(path, indexLimit);
        if (raw.isEmpty()) return {};
        try {
            return pinned(raw) ? parse(raw, bundled.publicKey) : currentIndex(raw);
        } catch (const Failure &e) {
            // Trust the former key only for installed 62/63 slots. Neither a
            // network reply nor latest.json may select this verification key.
            if (installed && !armada && !previousKey.isEmpty() && e.code == "signature") {
                try {
                    auto old = parse(raw, previousKey);
                    if (old.build < firstDesktopV2) return old;
                } catch (const Failure &) {}
            }
            // A damaged local catalog has no authority. Only an independently
            // verified index can make files playable or supply network hashes.
            return {};
        }
    }
    Package slotIndex(const QString &slot) const {
        if (!validSlot(slot) || !directoryExists(versions + "/" + slot)) return {};
        return cached(versions + "/" + slot + "/index.json", true);
    }

    // Keep matching chunks even if another chunk in a file was damaged. This
    // makes repair of a large godot.pck cost at most the damaged blocks.
    bool verify(const Package &pkg, const QString &path, Sources &sources) {
        phase(State::Verifying, pkg.bytes);
        Contents contents;
        bool valid = contents.scan(path, pkg);
        qint64 completed = 0;
        for (const auto &item : pkg.files) {
            stopIfPaused();
            const auto name = path + "/" + item.name;
            QFile file(name);
            if (!contents.files.contains(item.name) || !regular(name) ||
                !file.open(QIODevice::ReadOnly)) {
                valid = false;
                completed += item.bytes;
                progress(completed);
                continue;
            }
#ifndef Q_OS_WIN
            if (item.executable() && !QFileInfo(file).isExecutable()) valid = false;
#endif
            // Healthy launches hash the file once. Only reread a damaged file
            // block by block to salvage intact regions for the repair.
            Sha256 full;
            qint64 position = 0;
            for (const auto &sha : item.blocks) {
                stopIfPaused();
                const auto size = pkg.sizes.value(sha);
                full.append(file.read(size));
                position += size;
                progress(completed + position);
                if (file.error() != QFile::NoError || file.atEnd()) break;
            }
            const bool healthy = file.error() == QFile::NoError && file.size() == item.bytes &&
                                 full.finish() == item.sha;
            if (!healthy) valid = false;
            qint64 offset = 0;
            for (const auto &sha : item.blocks) {
                stopIfPaused();
                const auto size = pkg.sizes.value(sha);
                if (healthy) {
                    sources.insert(sha, {name, offset});
                } else if (file.seek(offset)) {
                    const auto data = file.read(size);
                    if (data.size() == size && digest(data) == sha)
                        sources.insert(sha, {name, offset});
                }
                offset += size;
            }
            completed += item.bytes;
        }
        return valid;
    }

    Need plan(const Package &pkg, Sources &sources, bool useBundle) {
        Need need;
        const auto pool = useBundle ? root + "/launcher/offline/objects" : objects;
        if (useBundle) require(directoryExists(pool), "corrupt");
        for (const auto &object : pkg.objects) {
            stopIfPaused();
            if (std::all_of(object.members.cbegin(), object.members.cend(),
                            [&](const Hash &hash) { return sources.contains(hash); })) continue;
            const auto path = pool + "/" + QString::fromLatin1(object.sha);
            const auto bytes = readOptional(path, object.size);
            if (bytes.size() == object.size && digest(bytes) == object.sha) {
                mapObject(pkg, object, path, sources);
            } else {
                require(!useBundle, "corrupt");
                need.missing.append(object);
                need.bytes += object.size;
            }
        }
        status.offeredBuild = pkg.build;
        status.totalBytes = pkg.bytes;
        status.downloadBytes = need.bytes;
        const QStorageInfo disk(runtime);
        status.freeBytes = disk.isValid() && disk.isReady() ? disk.bytesAvailable() : -1;
        const qint64 allowance = 16 * 1024 * 1024 + 4096LL * (pkg.files.size() + need.missing.size());
        status.requiredFreeBytes = status.playable && status.installedBuild == pkg.build
                                   ? 0 : pkg.bytes + need.bytes + allowance;
        return need;
    }

    void assemble(const Package &pkg, const Sources &sources, const QString &path) {
        require(!directoryExists(path) && QDir().mkdir(path), "folder");
        atomicWrite(path + "/index.json", pkg.envelope);
        const auto app = path + "/app";
        makeDirectory(app);
        qint64 done = 0;
        for (const auto &item : pkg.files) {
            stopIfPaused();
            QString dest = app;
            for (const auto &part : item.name.split('/')) {
                dest += "/" + part;
                if (dest.size() < app.size() + 1 + item.name.size()) makeDirectory(dest);
            }
            // This freshly allocated directory is unreachable from the active
            // pointer. Interrupted writes can be discarded without affecting play.
            QFile output(dest);
            require(!regular(dest) && output.open(QIODevice::WriteOnly | QIODevice::NewOnly), "io");
            for (const auto &sha : item.blocks) {
                stopIfPaused();
                const auto source = sources.value(sha);
                const auto size = pkg.sizes.value(sha);
                QFile input(source.path);
                require(!source.path.isEmpty() && regular(source.path) &&
                        input.open(QIODevice::ReadOnly) && input.seek(source.offset), "io");
                const auto data = input.read(size);
                require(data.size() == size && digest(data) == sha, "corrupt");
                require(output.write(data) == size, "io");
                done += size;
                progress(done);
            }
            require(output.flush() && output.size() == item.bytes, "io");
#ifndef Q_OS_WIN
            auto mode = QFileDevice::ReadOwner | QFileDevice::WriteOwner;
            if (item.executable()) mode |= QFileDevice::ExeOwner;
            require(output.setPermissions(mode), "io");
#endif
            output.close();
            require(output.error() == QFile::NoError, "io");
        }
        // Verify the on-disk results as well as hashes of incoming bytes.
        Sources checked;
        require(verify(pkg, app, checked), "corrupt");
    }

    // Only delete files enumerated in independently signed slot manifests.
    // Foreign files, unknown folders and links are never recursively removed.
    bool discardSlot(const QString &slot) const {
        const auto pkg = slotIndex(slot);
        if (!pkg.build) return false;
        const auto path = versions + "/" + slot;
        const auto app = path + "/app";
        Contents tree;
        tree.scan(app, pkg);
        if (tree.extras) return false;
        for (const auto &name : tree.files) {
            const auto file = app + "/" + name;
            require(regular(file) && QFile::remove(file), "io");
        }
        auto dirs = tree.directories.values();
        std::sort(dirs.begin(), dirs.end(), [](const QString &a, const QString &b) {
            return a.size() > b.size();
        });
        for (const auto &dir : dirs) require(QDir().rmdir(app + "/" + dir), "io");
        if (directoryExists(app)) require(QDir().rmdir(app), "io");
        if (entries(path) != QStringList{"index.json"}) return false;
        require(QFile::remove(path + "/index.json") && QDir().rmdir(path), "io");
        return true;
    }

    void clean(const QString &active, const QString &previous, bool removing) {
        for (const auto &name : entries(versions)) {
            if (!validSlot(name) || name == active || name == previous) continue;
            const auto removed = discardSlot(name);
            require(!removing || removed, "folder");
        }
        for (const auto &name : entries(objects)) {
            if (!validHash(name)) continue;
            const auto path = objects + "/" + name;
            require(regular(path) && QFile::remove(path), "io");
        }
    }
    void uninstall() {
        clean({}, {}, true);
        for (const auto &path : {runtime + "/current", runtime + "/latest.json"}) {
            if (regular(path)) require(QFile::remove(path), "io");
        }
        if (entries(versions).isEmpty()) QDir().rmdir(versions);
        if (entries(objects).isEmpty()) QDir().rmdir(objects);
        // Release only this engine's lock. Foreign files in runtime remain intact.
        lock.reset();
        if (entries(runtime) == QStringList{markerFile.mid(1)}) {
            require(QFile::remove(runtime + markerFile), "io");
            QDir().rmdir(runtime);
        }
        status.state = State::Idle;
    }

    // An interrupted pointer write or a damaged local index must not force
    // a full redownload. The replacement metadata is authoritative only if
    // every file in this exact slot matches a separately signed catalog.
    bool recoverMetadata(const QString &slot, const Package &latest, Sources &sources, Action action) {
        QString candidate;
        if (validSlot(slot) && directoryExists(versions + "/" + slot)) {
            candidate = slot;
        } else {
            for (const auto &name : entries(versions)) {
                stopIfPaused();
                if (validSlot(name) && slotIndex(name).id == latest.id) {
                    candidate = name;
                    break;
                }
            }
        }
        if (candidate.isEmpty()) return false;
        const auto path = versions + "/" + candidate;
        status.totalBytes = latest.bytes;
        if (!verify(latest, path + "/app", sources)) return false;
        stopIfPaused();
        status.offeredBuild = latest.build;
        if (action == Action::Check) {
            status.requiredFreeBytes = latest.envelope.size() + 4096;
            status.freeBytes = QStorageInfo(runtime).bytesAvailable();
            status.state = State::Available;
            return true;
        }
        status.canCancel = false;
        post();
        atomicWrite(path + "/index.json", latest.envelope);
        atomicWrite(runtime + "/current", candidate.toLatin1());
        status.installedBuild = latest.build;
        activeDirectory = path + "/app";
        status.playable = true;
        status.state = State::Ready;
        return true;
    }

    void launchTask(Action action) {
        claim();
        if (action == Action::Uninstall) {
            uninstall();
            return;
        }
        stopIfPaused();
        Sources sources;
        const auto slot = QString::fromLatin1(readOptional(runtime + "/current", 32));
        const auto active = slotIndex(slot);
        if (active.build) {
            status.installedBuild = active.build;
            status.totalBytes = active.bytes;
            const auto app = versions + "/" + slot + "/app";
            if (verify(active, app, sources)) {
                status.playable = true;
                activeDirectory = app;
            }
        }
        stopIfPaused();
        phase(State::Checking);
        auto latest = cached(runtime + "/latest.json");
        const auto cachedId = latest.id;
        if (latest.build <= active.build) latest = active;
        // Install or repair the bundled game even with no DNS/TLS service.
        // Never roll back a newer signed update to the installer version.
        bool useBundle = false;
        if (!bundled.indexSha256.isEmpty() && !status.playable) {
            const auto folder = root + "/launcher/offline";
            if (directoryExists(root + "/launcher") && directoryExists(folder)) {
                const auto raw = readOptional(folder + "/index.json", indexLimit);
                if (pinned(raw)) {
                    auto local = parse(raw, bundled.publicKey);
                    if (local.build > latest.build || local.id == latest.id) {
                        latest = std::move(local);
                        useBundle = true;
                    }
                } else if (!latest.build || pinned(latest.envelope)) {
                    throw Failure{"corrupt"};
                }
            }
        }
        std::unique_ptr<Transfer> server;
        QString offline;
        if (!useBundle) try {
            server = std::make_unique<Transfer>(origin, paused);
            auto remote = currentIndex(server->index());
            require(remote.build > latest.build ||
                    (remote.build == latest.build && remote.id == latest.id), "rollback");
            if (remote.id != cachedId)
                atomicWrite(runtime + "/latest.json", remote.envelope);
            latest = std::move(remote);
        } catch (const Failure &e) {
            if (!latest.build || (e.code != "network" && e.code != "timeout")) throw;
            offline = e.code;
        }
        stopIfPaused();
        if (!active.build && recoverMetadata(slot, latest, sources, action)) return;
        const auto need = plan(latest, sources, useBundle);
        if (status.playable && latest.id == active.id) {
            status.state = offline.isEmpty() ? (action == Action::Check ? State::Current : State::Ready)
                                             : State::Offline;
            return;
        }
        if (!offline.isEmpty() && !need.missing.isEmpty()) {
            if (!status.playable) throw Failure{offline};
            status.state = State::Offline;
            return;
        }
        if (action == Action::Check) {
            status.state = State::Available;
            return;
        }
        require(status.freeBytes < 0 || status.freeBytes >= status.requiredFreeBytes, "space");
        if (!need.missing.isEmpty()) {
            phase(State::Downloading, need.bytes);
            server->fetch(need.missing, [&](const Object &obj, const QByteArray &bytes) {
                const auto path = objects + "/" + QString::fromLatin1(obj.sha);
                atomicWrite(path, bytes);
                mapObject(latest, obj, path, sources);
            }, [this](qint64 done) { progress(done); });
        }
        stopIfPaused();
        phase(State::Installing, latest.bytes);
        const auto next = QUuid::createUuid().toString(QUuid::Id128);
        const auto path = versions + "/" + next;
        try {
            assemble(latest, sources, path);
            stopIfPaused();
            status.canCancel = false;
            post();
            atomicWrite(runtime + "/current", next.toLatin1());
        } catch (...) {
            try { discardSlot(next); } catch (const Failure &) {}
            throw;
        }
        status.installedBuild = latest.build;
        status.playable = true;
        activeDirectory = path + "/app";
        status.requiredFreeBytes = 0;
        status.downloadBytes = 0;
        status.state = State::Ready;
        // A cleanup failure cannot turn a successful pointer switch into a
        // failed installation. Never remove the version we just replaced.
        try { clean(next, slot, false); } catch (const Failure &) {}
    }

    void run(Action action) {
        activeDirectory.clear();
        status = {};
        status.path = root;
        status.state = State::Checking;
        status.busy = true;
        status.canCancel = action != Action::Uninstall;
        post();
        try {
            launchTask(action);
        } catch (const Pause &) {
            status.state = State::Paused;
        } catch (const Failure &problem) {
            status.state = State::Error;
            status.code = problem.code;
            status.error = message(problem.code);
        }
        status.canCancel = false;
        status.busy = false;
        post();
    }
};

Engine::Engine(QString root, QByteArray publicKeyPem, QObject *parent, OfflineGame offline, QByteArray legacyDesktopKey)
    : QObject(parent), impl(std::make_unique<Impl>(this, std::move(root), std::move(publicKeyPem),
                                                std::move(offline), std::move(legacyDesktopKey))) {}
Engine::~Engine() = default;
Engine::Status Engine::status() const { return impl->visible; }
QString Engine::executable() const {
    return impl->visible.playable ? impl->visibleDirectory + "/" + entry : QString();
}
QString Engine::directory() const { return impl->visibleDirectory; }
void Engine::check() { impl->begin(Impl::Action::Check); }
void Engine::install() { impl->begin(Impl::Action::Install); }
void Engine::repair() { impl->begin(Impl::Action::Repair); }
void Engine::uninstall() { impl->begin(Impl::Action::Uninstall); }
void Engine::cancel() {
    if (impl->visible.canCancel) impl->paused = true;
}
#ifdef EGREGORE_ENGINE_TEST
void Engine::setTestOrigin(QString origin) {
    const QUrl url(origin);
    if (!impl->visible.busy && url.isValid() && url.scheme() == "https" &&
        (url.host() == "127.0.0.1" || url.host() == "::1") && origin.endsWith('/'))
        impl->origin = std::move(origin);
}
#endif

} // namespace Egregore
