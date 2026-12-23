// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QString>

namespace Delivery {
QString defaultFolder();
QString install(const QString &root, bool desktop);
bool shortcuts(const QString &root, bool desktop);
bool removeLauncher(const QString &root);
bool isInstalled(const QString &root);
QString installedEntry(const QString &root);
}
