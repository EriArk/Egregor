// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QUrl>
#include <openssl/evp.h>

namespace Daily {
#ifdef Q_OS_WIN
const QString platform="windows", asset="Egregore-Setup-x64.exe", host="egregore.exe";
#elif defined(Q_OS_LINUX) && defined(Q_PROCESSOR_ARM_64)
#define EGREGORE_ARMADA
const QString platform="armada", asset="Egregore-Armada-aarch64.tar.gz", host="egregore";
#else
const QString platform="linux", asset="Egregore-Linux-x86_64.tar.gz", host="egregore";
#endif
// Historical Daily packages are no longer distributed via the OS project.
// The isolated upgrade fixture supplies both loopback URLs in its own copy.
inline const QString feed{};
inline const QString packages{};
const auto decode=[](const QJsonValue &v){
    return QByteArray::fromBase64(v.toString().toLatin1(),QByteArray::AbortOnBase64DecodingErrors);
};
inline QJsonObject verified(const QByteArray &bytes) {
    auto json=QJsonDocument::fromJson(bytes).object();
    auto raw=decode(json["payload"]), signature=decode(json["signature"]);
    if (signature.size()!=64 || raw.isEmpty()) return {};
    // DER SubjectPublicKeyInfo for Ed25519 terminates in 32 raw public bytes.
    auto key=QByteArray::fromBase64("MCowBQYDK2VwAyEAdkqXDMKgHX6LIXz+igfSdDevUgwdtcL1t3p70T8tehk=").right(32);
    auto pub=EVP_PKEY_new_raw_public_key(EVP_PKEY_ED25519,nullptr,
        reinterpret_cast<const unsigned char*>(key.constData()),key.size());
    auto ctx=EVP_MD_CTX_new();
    bool ok=pub && ctx && EVP_DigestVerifyInit(ctx,nullptr,nullptr,nullptr,pub)==1 &&
        EVP_DigestVerify(ctx,reinterpret_cast<const unsigned char*>(signature.constData()),signature.size(),
                            reinterpret_cast<const unsigned char*>(raw.constData()),raw.size())==1;
    EVP_MD_CTX_free(ctx);
    EVP_PKEY_free(pub);
    auto m=QJsonDocument::fromJson(raw).object();
    if (!ok || m["channel"]!="testing" || m["build"].toInt()<1) return {};
    return m;
}

// Share a short cache window across clients without a per-player identifier.
inline QUrl indexUrl() {
    return QUrl(feed+"?daily="+QString::number(QDateTime::currentSecsSinceEpoch()/120));
}
}
