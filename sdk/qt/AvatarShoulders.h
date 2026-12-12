// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QByteArrayView>
#include <QCryptographicHash>
#include <QFile>
#include <QJsonArray>
#include <QJsonObject>
#include <QSet>
#include <QtEndian>

namespace trainer::AvatarShoulders {
inline const QByteArray& table() {
    static const QByteArray bytes = [] {
        QFile f(QStringLiteral(":/avatar-sdk/shoulders-v1.bin"));
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray{};
    }();
    return bytes;
}

namespace detail {
inline qsizetype offset(const QJsonObject& part, const QJsonArray& views, qint64 length, qsizetype size) {
    const int id = part["bufferView"].toInt(-1);
    if (id < 0 || id >= views.size()) return -1;
    const auto view = views.at(id).toObject();
    const qint64 start = view["byteOffset"].toInt(), skip = part["byteOffset"].toInt();
    if (view["buffer"].toInt(-1) != 0 || start < 0 || skip < 0 || view.contains("byteStride") ||
        skip + length > view["byteLength"].toInt() || start + skip + length > size) return -1;
    return qsizetype(start + skip);
}

// AXL1 keys include the sparse index list or dense tag plus the old vector values.
// Changed packs and garments without the corresponding shape pass through.
inline bool adjust(QJsonObject& a, const QJsonArray& views, QByteArray& binary) {
    if (a.value("componentType") != 5126 || a.value("type") != "VEC3") return true;
    const bool dense = a.contains("bufferView");
    const auto sparse = a.value("sparse").toObject();
    if (dense && !sparse.isEmpty()) return true;
    const int n = (dense ? a : sparse).value("count").toInt();
    if (n <= 0 || n > 65535) return true;
    const auto values = offset(dense ? a : sparse["values"].toObject(), views, n*12, binary.size());
    if (values < 0) return true;
    QCryptographicHash hash(QCryptographicHash::Sha256);
    if (dense) {
        hash.addData(QByteArrayView("DENSE"));
    } else {
        const auto indices = sparse["indices"].toObject();
        const int type = indices["componentType"].toInt();
        const int stride = type == 5125 ? 4 : type == 5123 ? 2 : type == 5121 ? 1 : 0;
        if (!stride) return true;
        const auto ids = offset(indices, views, n*stride, binary.size());
        if (ids < 0) return true;
        hash.addData(QByteArrayView(binary).sliced(ids, n*stride));
    }
    hash.addData(QByteArrayView(binary).sliced(values, n*12));
    const auto key = hash.result();
    auto bytes = QByteArrayView(table()).sliced(4);
    while (!bytes.empty()) {
        if (bytes.size() < 40) return false;
        const auto scale = qFromLittleEndian<quint32>(bytes.data()+32);
        const auto rows = qFromLittleEndian<quint32>(bytes.data()+36);
        if (!scale || rows > (bytes.size()-40)/8) return false;
        if (bytes.first(32) != QByteArrayView(key)) {
            bytes = bytes.sliced(40 + rows*8);
            continue;
        }
        auto* dest = binary.data()+values;
        for (quint32 i=0; i<rows; ++i) {
            const auto* record = bytes.data()+40+i*8;
            const auto index = qFromLittleEndian<quint16>(record);
            if (index >= n) return false;
            for (int axis=0; axis<3; ++axis) {
                auto* component = dest+12*index+4*axis;
                const float delta = qFromLittleEndian<qint16>(record+2+2*axis)/float(scale);
                qToLittleEndian<float>(qFromLittleEndian<float>(component)+delta, component);
            }
        }
        // Sparse accessors have an implicit zero base. Keep bounds correct
        // for clients that use them for culling during the raised-arm pose.
        if (a.contains("min") || a.contains("max")) {
            QJsonArray low, high;
            for (int axis=0; axis<3; ++axis) {
                float lo = dense ? qFromLittleEndian<float>(dest+4*axis) : 0.f;
                float hi = lo;
                for (int i=0; i<n; ++i) {
                    const auto x = qFromLittleEndian<float>(dest+12*i+4*axis);
                    lo=qMin(lo,x);
                    hi=qMax(hi,x);
                }
                low.append(lo);
                high.append(hi);
            }
            a["min"]=low;
            a["max"]=high;
        }
        break;
    }
    return true;
}
} // namespace detail

inline bool apply(QJsonObject& gltf, QByteArray& binary) {
    if (!table().startsWith("AXL1")) return false;
    auto accessors = gltf["accessors"].toArray();
    const auto views = gltf["bufferViews"].toArray();
    QSet<int> seen;
    for (const auto& mesh : gltf["meshes"].toArray()) {
        const auto names = mesh.toObject()["extras"].toObject()["targetNames"].toArray();
        for (const auto& primitive : mesh.toObject()["primitives"].toArray()) {
            const auto targets = primitive.toObject()["targets"].toArray();
            for (int i=0; i<qMin(names.size(),targets.size()); ++i) {
                const auto name = names.at(i).toString();
                if (!name.startsWith("RaiseMid.") && !name.startsWith("RaiseHigh.") && !name.startsWith("Reach.")) continue;
                const auto shape = targets.at(i).toObject();
                for (const auto field : {"POSITION","NORMAL"}) {
                    const int index = shape[field].toInt(-1);
                    if (index<0 || index>=accessors.size() || seen.contains(index)) continue;
                    seen.insert(index);
                    auto a = accessors.at(index).toObject();
                    if (!detail::adjust(a, views, binary)) return false;
                    accessors[index] = a;
                }
            }
        }
    }
    gltf["accessors"] = accessors;
    return true;
}
} // namespace trainer::AvatarShoulders
