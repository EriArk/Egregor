// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "AvatarShoulders.h"
#include <QByteArrayView>
#include <QCryptographicHash>
#include <QFile>
#include <QJsonArray>
#include <QJsonObject>
#include <QSet>
#include <utility>
#include <QtEndian>

namespace trainer::AvatarSkin {
// Each entry describes exact POSITION, JOINTS_0 and WEIGHTS_0 streams.
// Data belongs to the SDK, not the player's recipe. Unknown skins pass through.
inline const QByteArray& table() {
    static const QByteArray bytes = [] {
        QFile f(QStringLiteral(":/avatar-sdk/humanoid-v1.bin"));
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray{};
    }();
    return bytes;
}

inline const QByteArray& revision() {
    static const auto digest = QCryptographicHash::hash(table(), QCryptographicHash::Sha256)
                             + QCryptographicHash::hash(AvatarShoulders::table(), QCryptographicHash::Sha256);
    return digest;
}

namespace detail {
struct Stream {
    qsizetype offset = 0;
    qsizetype count = 0;
    qsizetype stride = 0;
};

inline Stream stream(const QJsonArray& accessors, const QJsonArray& views,
                     int id, bool joints, qsizetype size, bool position = false) {
    if (id < 0 || id >= accessors.size()) return {};
    const auto a = accessors.at(id).toObject();
    const int vi = a["bufferView"].toInt(-1), type = a["componentType"].toInt();
    if (vi < 0 || vi >= views.size() || a["type"] != (position ? "VEC3" : "VEC4") || a.contains("sparse")) return {};
    const auto view = views.at(vi).toObject();
    const int stride = joints ? (type == 5121 ? 4 : type == 5123 ? 8 : 0) : (type == 5126 ? (position ? 12 : 16) : 0);
    if (!stride || view["buffer"].toInt(-1) != 0 || view["byteStride"].toInt(stride) != stride) return {};
    const qint64 start = view["byteOffset"].toInt(), skip = a["byteOffset"].toInt();
    const qint64 count = a["count"].toInt(), length = view["byteLength"].toInt();
    if (start < 0 || skip < 0 || count <= 0 || skip + stride*count > length || start + length > size) return {};
    return {qsizetype(start + skip), qsizetype(count), stride};
}

struct Patch {
    Stream ids, weights;
    QByteArrayView rows;
};

inline bool collect(QList<Patch>& patches, const QByteArray& binary, const Stream& pos,
                    const Stream& ids, const Stream& weights, QByteArrayView data) {
    QCryptographicHash hash(QCryptographicHash::Sha256);
    for (const auto& s : {pos, ids, weights})
        hash.addData(QByteArrayView(binary).sliced(s.offset, s.count*s.stride));
    const auto key = hash.result();
    while (!data.empty()) {
        if (data.size() < 36) return false;
        const auto rows = qFromLittleEndian<quint32>(data.data()+32);
        if (rows > (data.size()-36)/16) return false;
        if (data.first(32) == QByteArrayView(key)) {
            patches.append(Patch{ids, weights, data.sliced(36, rows*16)});
            break;
        }
        data = data.sliced(36 + rows*16);
    }
    return true;
}

inline bool update(QByteArray& binary, const Patch& patch) {
    const auto& [ids, weights, rows] = patch;
    // Each row is a vertex, four joint IDs and four UNORM16 weights.
    for (qsizetype row = 0; row < rows.size(); row += 16) {
        const auto* record = reinterpret_cast<const uchar*>(rows.data()+row);
        const auto vertex = qFromLittleEndian<quint32>(record);
        if (vertex >= ids.count) return false;
        int total = 0;
        auto* dst = binary.data() + ids.offset + vertex*ids.stride;
        for (int i = 0; i < 4; ++i) {
            const auto joint = record[4+i];
            const auto value = qFromLittleEndian<quint16>(record+8+2*i);
            if (joint >= 54) return false;
            total += value;
            if (ids.stride == 4) dst[i] = char(joint);
            else qToLittleEndian<quint16>(joint, dst+2*i);
            qToLittleEndian<float>(value/65535.f, binary.data()+weights.offset+16*vertex+4*i);
        }
        if (total != 65535) return false;
    }
    return true;
}
} // namespace detail

inline bool apply(QJsonObject& gltf, QByteArray& binary) {
    const auto& bytes = table();
    if (!bytes.startsWith("SKN1")) return false;
    const auto accessors = gltf["accessors"].toArray(), views = gltf["bufferViews"].toArray();
    // Mirrored sandals share WEIGHTS_0 but have distinct joint indices. Match
    // every original stream before writing anything. The baker checks aliases.
    QList<detail::Patch> patches;
    QSet<std::pair<int,std::pair<int,int>>> seen;
    for (const auto& mesh : gltf["meshes"].toArray()) {
        for (const auto& primitive : mesh.toObject()["primitives"].toArray()) {
            const auto a = primitive.toObject()["attributes"].toObject();
            const int pos = a["POSITION"].toInt(-1), joint = a["JOINTS_0"].toInt(-1);
            const int weight = a["WEIGHTS_0"].toInt(-1);
            const auto key = std::make_pair(pos, std::make_pair(joint, weight));
            if (weight < 0 || seen.contains(key) || a.contains("WEIGHTS_1")) continue;
            seen.insert(key);
            const auto xyz = detail::stream(accessors, views, pos, false, binary.size(), true);
            const auto ids = detail::stream(accessors, views, joint, true, binary.size());
            const auto weights = detail::stream(accessors, views, weight, false, binary.size());
            if (ids.count && ids.count == weights.count && ids.count == xyz.count &&
                !detail::collect(patches, binary, xyz, ids, weights, QByteArrayView(bytes).sliced(4)))
                return false;
        }
    }
    for (const auto& patch : patches)
        if (!detail::update(binary, patch)) return false;
    return AvatarShoulders::apply(gltf, binary);
}
} // namespace trainer::AvatarSkin
