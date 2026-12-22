// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "features/social/LobbyRuntime.h"

namespace trainer {
// The SDK host also runs without the shell's lobby and transport stack.
class SdkNetworkPort : public LobbyRuntimeService {
    Q_OBJECT
public:
    using LobbyRuntimeService::LobbyRuntimeService;
    virtual bool available() const=0;
    virtual QString request(const QString&,const QString&,const QJsonObject&,QJsonObject&)=0;
    virtual void clearCup()=0;
    virtual QString cupTicket() const=0;
    virtual void observeCupScore(const QString&,const QString&,const QString&,const QJsonObject&)=0;
    virtual void disconnected(const QString&)=0;
signals:
    void event(QString app,QJsonObject packet);
};
}
