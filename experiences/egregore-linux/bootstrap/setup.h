// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QString>
#include <functional>

#if defined(Q_OS_LINUX) && (defined(Q_PROCESSOR_ARM_64) || defined(EGREGORE_ARMADA_SETUP_TEST))
#define EGREGORE_ARMADA_SETUP
#endif

namespace Delivery {
QString defaultFolder();
// On Armada install() stages only the launcher. Call shortcuts() once the
// engine reports a playable game, including after resuming an interrupted setup.
QString install(const QString &root, bool desktop, const std::function<void(int)> &progress = {});
bool shortcuts(const QString &root, bool desktop);
#ifdef EGREGORE_ARMADA_SETUP
QString libraryDirectory(const QString &root);
// Keep this alive through engine uninstall. Discard it on failure or call
// finish() once the engine is Idle and the install lock has been released.
struct LauncherRemoval {
    QString error;
    std::function<bool()> finish;
};
LauncherRemoval prepareRemoval(const QString &root);
#endif
bool removeLauncher(const QString &root, bool fromSetup = false);
bool isInstalled(const QString &root);
bool sameLauncher(const QString &root);
QString installedEntry(const QString &root);
}
