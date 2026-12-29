#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Run python3 -B tests/armada_setup.py on Linux with Qt6Widgets and pkg-config."""
from contextlib import contextmanager
import hashlib
import os
from pathlib import Path
import platform
import shlex
import shutil
import subprocess
import tempfile
import unittest


HERE = Path(__file__).resolve().parent
NAME = 'art.abysstail.Egregore.desktop'
ARM = 'Egregore Armada / AbyssTail / v1'
PC = 'Egregore Desktop / AbyssTail / v1'
LAUNCHER = 'egregore-launcher'


def setUpModule():
    global work
    folder = tempfile.TemporaryDirectory(prefix='armada_setup-', dir=HERE)
    unittest.addModuleCleanup(folder.cleanup)
    work = Path(folder.name)
    for name in ['armada', 'pc', 'ui']:
        if name == 'pc' and platform.machine() != 'x86_64':
            continue
        command = [os.environ.get('CXX', 'g++'), '-std=c++20', '-fPIC', '-Wall', '-Wextra',
                   '-DQT_NO_DEBUG', HERE/'armada_setup.cpp', HERE.parent/'setup.cpp']
        if name != 'pc':
            command.append('-DEGREGORE_ARMADA_SETUP_TEST')
        if name == 'ui':
            (work/'anchor.h').write_text('constexpr char deliveryKey[] = "", offlineKey[] = "", offlineSha[] = "";\n'
                                         'constexpr qint64 offlineBytes = 0;\n')
            command += ['-I', work, '-DEGREGORE_ARMADA_SETUP_UI_TEST', '-DEGREGORE_OFFLINE_INSTALLER']
        qt = 'Qt6Widgets' if name == 'ui' else 'Qt6Core'
        flags = shlex.split(subprocess.check_output(
            ['pkg-config', '--cflags', '--libs', qt], text=True))
        subprocess.run([*command, '-o', work/name, *flags], check=True,
                       env=dict(os.environ, TMPDIR=str(work)))


def write(path, data, mode=0o644):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    path.chmod(mode)


def snapshot(path):
    return path.read_bytes(), path.stat().st_mode, path.stat().st_ino


def backup(path):
    return path.with_name('.' + NAME + '.daily')


class Setup(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(dir=work)
        self.addCleanup(folder.cleanup)
        self.base = Path(folder.name)
        self.home = self.base/'home'
        self.data = self.home/'.local/share'
        self.profile = self.data/'Egregore'
        self.daily = self.home/'.local/opt/egregore-arm64'
        self.root = self.daily/'managed'
        self.menu = self.data/'applications'/NAME
        self.desktop = self.home/'Desktop'/NAME
        self.env = dict(os.environ, HOME=str(self.home), TMPDIR=str(self.base),
                        XDG_DATA_HOME=str(self.data), XDG_CONFIG_HOME=str(self.home/'.config'),
                        XDG_CACHE_HOME=str(self.home/'.cache'))
        self.home.mkdir()
        self.probe = self.base/'probe'
        self.package()

    def package(self, owner=ARM):
        shutil.copy(work/('armada' if owner == ARM else 'pc'), self.probe)
        rows = [owner]
        for name, data in [(LAUNCHER, b'#!/bin/sh\nexit 0\n'), ('art/icon.png', b'icon')]:
            write(self.base/('Install Egregore' if name == LAUNCHER else name), data)
            rows.append(hashlib.sha256(data).hexdigest() + '  ' + name)
        write(self.base/'launcher.files', ('\n'.join(rows) + '\n').encode())

    def call(self, op, expected='ok', desktop=False, root=None):
        result = subprocess.run([self.probe, op, root or self.root, 'desktop' if desktop else 'menu'],
                                env=self.env, check=True, timeout=8, capture_output=True, text=True)
        self.assertEqual(result.stdout.strip(), str(expected), (op, result.stderr))

    def window(self, op, pending=0, updates=0, removals=0):
        program = work/'ui'
        if op.startswith('setup-'):
            program = self.base/'setup-ui'
            shutil.copy(work/'ui', program)
            shutil.copy(HERE.parent/'strings.txt', self.base/'strings.txt')
        result = subprocess.run([program, op, self.root], check=True, timeout=12,
                                env=dict(self.env, QT_QPA_PLATFORM='offscreen', XDG_RUNTIME_DIR=str(self.base)),
                                capture_output=True, text=True)
        self.assertEqual(result.stdout.strip(), f'pending={pending} updates={updates} removals={removals}')

    @contextmanager
    def locked(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        with subprocess.Popen([self.probe, 'lock', path], stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, env=self.env) as other:
            try:
                self.assertEqual(other.stdout.readline(), b'locked\n')
                yield
                self.assertTrue(path.is_file())
            finally:
                other.communicate(b'\n', timeout=5)

    def legacy(self):
        write(self.daily/'daily-61/launch', b'old game', 0o755)
        (self.daily/'current').symlink_to('daily-61')
        write(self.profile/'pilot', b'pilot')
        write(self.data/'egregore-game/save', b'save')
        command = self.daily/'current/launch'
        for path, exe in [(self.menu, str(command)), (self.desktop, f'"{command}"')]:
            body = (f'[Desktop Entry]\nType=Application\nName=Egregore\nExec={exe}\n'
                    f'Icon={self.daily}/current/egregore.svg\nActions=Compatibility;\n\n'
                    f'[Desktop Action Compatibility]\nName=Compatibility\nExec={exe} --compatibility\n')
            write(path, body.encode(), 0o755 if path == self.desktop else 0o640)

    def test_daily_to_managed_and_back(self):
        self.legacy()
        originals = {p: snapshot(p) for p in (self.menu, self.desktop)}
        self.call('default', self.root)
        self.call('install', desktop=True)
        self.call('installed', 'yes')
        for path, original in originals.items():
            self.assertEqual(snapshot(path), original)
            self.assertFalse(backup(path).exists())
        # This is the explicit playable callback from main.cpp, after a restart.
        self.call('playable', desktop=True)
        exe = self.root/'launcher'/LAUNCHER
        for path, original in originals.items():
            self.assertEqual(snapshot(backup(path)), original)
            self.assertTrue(os.access(path, os.X_OK))
            self.assertEqual([s for s in path.read_text().splitlines() if s.startswith('Exec=')],
                             [f'Exec=/usr/bin/env -- "{exe}"', f'Exec=/usr/bin/env -- "{exe}" --compatibility'])
            self.assertIn('Actions=Compatibility;', path.read_text())
            if shutil.which('desktop-file-validate'):
                subprocess.run(['desktop-file-validate', path], env=self.env, check=True)
        self.call('install')
        self.call('playable', desktop=True)
        self.call('remove')
        self.assertFalse(self.root.exists())
        for path, original in originals.items():
            self.assertEqual(snapshot(path), original)
            self.assertFalse(backup(path).exists())
        self.assertEqual((self.daily/'current').readlink(), Path('daily-61'))
        self.assertEqual((self.daily/'current/launch').read_bytes(), b'old game')
        self.assertEqual((self.profile/'pilot').read_bytes(), b'pilot')
        self.assertEqual((self.data/'egregore-game/save').read_bytes(), b'save')
        self.assertEqual(list(self.profile.iterdir()), [self.profile/'pilot'])

    def test_automatic_by_default_and_explicit_choice_across_launches(self):
        self.call('install')
        write(self.root/'runtime/current', b'a' * 32)
        self.window('pref-disable')
        self.window('pref-manual')
        self.call('install')
        self.window('pref-reinstall')
        (self.root/'runtime/current').unlink()
        self.window('pref-fresh')
        self.window('pref-enable')
        self.window('pref-enabled')

    def test_verified_game_with_optional_update_finishes_migration(self):
        self.legacy()
        originals = snapshot(self.menu), snapshot(self.desktop)
        self.call('install', desktop=True)
        self.window('unverified', pending=1)
        self.assertEqual((snapshot(self.menu), snapshot(self.desktop)), originals)
        self.window('available')
        self.assertIn(LAUNCHER, self.menu.read_text())
        self.call('remove')

    def test_offline_retry_and_removal_preflight(self):
        self.legacy()
        originals = snapshot(self.menu), snapshot(self.desktop)
        self.call('install', desktop=True)
        self.window('offline', updates=1)
        managed = snapshot(self.menu), snapshot(self.desktop)
        with self.locked(self.profile/'session.lock'):
            self.window('remove')
        self.assertEqual((snapshot(self.menu), snapshot(self.desktop)), managed)
        saved = backup(self.desktop)
        saved.rename(self.base/'original')
        write(saved, b'unrelated')
        self.window('remove')
        self.assertEqual((snapshot(self.menu), snapshot(self.desktop)), managed)
        self.assertEqual(saved.read_bytes(), b'unrelated')
        self.assertEqual(snapshot(backup(self.menu)), originals[0])
        (self.base/'original').replace(saved)
        self.window('remove', removals=1)
        self.assertEqual((snapshot(self.menu), snapshot(self.desktop)), originals)
        self.assertFalse(self.root.exists())

    def test_card_folder_menu_only(self):
        self.legacy()
        originals = snapshot(self.menu), snapshot(self.desktop)
        self.root = self.base/'microSD/Мои игры 100%/$test'
        self.root.mkdir(parents=True)
        self.call('install')
        self.call('playable')
        self.assertIn('Мои игры 100%%/', self.menu.read_text())
        self.assertNotIn('current/launch', self.menu.read_text())
        self.assertEqual(snapshot(self.desktop), originals[1])
        self.assertFalse(backup(self.desktop).exists())
        self.call('remove')
        self.assertEqual((snapshot(self.menu), snapshot(self.desktop)), originals)

    def test_no_daily_and_removal_before_playable(self):
        self.call('install', desktop=True)
        self.call('remove')
        self.assertFalse(self.menu.exists() or self.desktop.exists() or self.profile.exists())
        self.call('install', desktop=True)
        self.call('playable', desktop=True)
        self.assertTrue(self.menu.is_file() and self.desktop.is_file())
        self.call('remove')
        self.assertFalse(self.menu.exists() or self.desktop.exists() or self.profile.exists())

    def test_install_path_cannot_expand_library_search(self):
        for name in ('one:two', 'one;two', '$ORIGIN', '${LIB}', '${PLATFORM}/game'):
            folder = self.home/name
            self.call('install', 'folder', root=folder)
            self.assertFalse(folder.exists())

    def test_setup_operates_without_starting_old_launcher_or_contacting_server(self):
        self.legacy()
        original = snapshot(self.menu)
        self.window('setup-new')
        self.call('install')
        self.call('playable')
        (self.root/'launcher'/LAUNCHER).unlink()
        marker = self.root/'launcher/launcher.files'
        saved = self.data/'egregore-game/saves/pilot'
        write(saved, b'progress')
        before = (snapshot(marker), snapshot(saved), snapshot(self.menu))
        self.window('setup-cancel')
        with self.locked(self.root/'.launcher.lock'):
            self.window('setup-busy')
        with self.locked(self.profile/'session.lock'):
            self.window('setup-busy')
        self.assertEqual(before, (snapshot(marker), snapshot(saved), snapshot(self.menu)))
        self.window('setup-remove', removals=1)
        self.assertFalse(marker.exists())
        self.assertEqual(snapshot(saved), before[1])
        self.assertEqual(snapshot(self.menu), original)
        self.window('setup-new')

    def test_reinstall_includes_private_runtime_and_preserves_game(self):
        self.call('install')
        current = self.root/'runtime/current'
        write(current, b'existing game')
        before = snapshot(current)
        for name in ('lib/libcrypto.so.3', 'lib/libssl.so.3', 'runtime-licenses/openssl-copyright'):
            content = name.encode()
            write(self.base/name, content)
            with (self.base/'launcher.files').open('a') as manifest:
                manifest.write(hashlib.sha256(content).hexdigest() + '  ' + name + '\n')
        self.call('install')
        library = self.root/'launcher/lib/libcrypto.so.3'
        self.assertEqual(library.read_bytes(), b'lib/libcrypto.so.3')
        self.assertEqual(snapshot(current), before)
        write(self.base/'lib/libcrypto.so.3', b'damaged')
        self.call('install', 'corrupt')
        self.assertEqual(library.read_bytes(), b'lib/libcrypto.so.3')
        self.assertEqual(snapshot(current), before)
        self.call('remove')
        self.assertFalse(library.exists())

    def test_busy_daily_and_managed_launcher(self):
        self.legacy()
        before = snapshot(self.menu)
        for lock in ['launcher.lock', 'session.lock']:
            with self.locked(self.profile/lock):
                self.call('install', 'busy')
                self.assertFalse(self.root.exists())
        self.call('install')
        for lock in ['launcher.lock', 'session.lock']:
            with self.locked(self.profile/lock):
                self.call('playable', 'refused')
                self.assertEqual(snapshot(self.menu), before)
        with self.locked(self.root/'.launcher.lock'):
            self.call('install', 'busy')
            self.call('playable')  # main already holds this lock when ready
            self.call('remove', 'refused')
        with self.locked(self.profile/'session.lock'):
            self.call('remove', 'refused')
            self.assertEqual(snapshot(backup(self.menu)), before)
        self.call('remove')
        self.assertEqual(snapshot(self.menu), before)

    def test_resume_or_cancel_interrupted_exchange(self):
        self.legacy()
        original = snapshot(self.menu)
        self.call('install')
        self.call('playable')
        for op in ['playable', 'remove']:
            # Reproduce the state just before renameat2 swaps the two files.
            pending = self.menu.read_bytes()
            backup(self.menu).replace(self.menu)
            write(backup(self.menu), pending, 0o700)
            self.call(op)
            if op == 'playable':
                self.assertEqual(self.menu.read_bytes(), pending)
                self.assertEqual(snapshot(backup(self.menu)), original)
        self.assertEqual(snapshot(self.menu), original)
        self.assertFalse(backup(self.menu).exists())

    def test_leave_user_replacements_and_originals_alone(self):
        self.legacy()
        originals = snapshot(self.menu), snapshot(self.desktop)
        self.call('install', desktop=True)
        self.call('playable', desktop=True)
        # An edited Exec with an unchanged target marker is not our shortcut.
        edited = self.menu.read_bytes().replace(b'Exec=/usr/bin/env', b'Exec=/other')
        write(self.menu, edited)
        self.desktop.unlink()
        self.desktop.symlink_to(self.menu)
        self.call('playable', 'refused', desktop=True)
        self.call('remove')
        self.assertEqual(self.menu.read_bytes(), edited)
        self.assertTrue(self.desktop.is_symlink())
        self.assertEqual((snapshot(backup(self.menu)), snapshot(backup(self.desktop))), originals)

    def test_failed_install_and_missing_launcher_never_switch_daily(self):
        self.legacy()
        before = snapshot(self.menu)
        write(self.base/'Install Egregore', b'corrupt')
        self.call('install', 'corrupt')
        self.assertEqual(snapshot(self.menu), before)
        self.package()
        self.call('install')
        exe = self.root/'launcher'/LAUNCHER
        exe.chmod(0o600)
        self.call('playable', 'refused')
        exe.unlink()
        self.call('playable', 'refused')
        self.call('remove')
        self.assertEqual(snapshot(self.menu), before)

    def test_exact_legacy_command_only(self):
        self.legacy()
        self.call('install')
        command = str(self.daily/'current/launch')
        for expr in [f'{command}-other', f'{command} --option', f'sh {command}',
                     f'/foreign\n# Exec={command}', f'/foreign\n[Desktop Action Compatibility]\nExec={command}',
                     f'{command}\nExec=/foreign', f'{command}\n[Desktop Action Compatibility]\nExec=/foreign',
                     f'{command}\n[Desktop Entry]\nType=Link', f'{command}\nType=Link',
                     str(self.daily/'daily-61/launch')]:
            write(self.menu, ('[Desktop Entry]\nType=Application\nExec=' + expr + '\n').encode())
            before = snapshot(self.menu)
            self.call('playable', 'refused', desktop=True)
            self.assertEqual(snapshot(self.menu), before)
            self.assertFalse(backup(self.menu).exists())
        self.call('remove')
        self.assertEqual(snapshot(self.menu), before)

    def test_backup_conflict_tampering_and_retry(self):
        self.legacy()
        old = snapshot(self.menu)
        self.call('install')
        saved = backup(self.menu)
        write(saved, b'foreign')
        self.call('playable', 'refused')
        self.assertEqual(saved.read_bytes(), b'foreign')
        self.assertEqual(snapshot(self.menu), old)
        saved.unlink()
        self.call('playable')
        managed = snapshot(self.menu)
        saved.rename(self.base/'original')
        saved.symlink_to(self.base/'original')
        self.call('remove', 'refused')
        self.assertTrue(saved.is_symlink())
        self.assertEqual(snapshot(self.menu), managed)
        saved.unlink()
        write(saved, old[0] + b'# modified\n')
        self.call('remove', 'refused')
        self.assertEqual(snapshot(self.menu), managed)
        (self.base/'original').replace(saved)
        self.call('remove')
        self.assertEqual(snapshot(self.menu), old)

    def test_nonempty_foreign_or_linked_install(self):
        self.legacy()
        foreign = self.base/'other'
        write(foreign/'.hidden', b'unrelated')
        self.call('install', 'folder', root=foreign)
        self.call('install', 'folder', root=self.daily/'current/subfolder')
        self.call('install', 'folder', root=self.profile/'subfolder')
        self.root.symlink_to(foreign)
        self.call('install', 'folder')
        self.call('install', 'folder', root=self.root/'child')
        self.assertEqual(list(foreign.iterdir()), [foreign/'.hidden'])
        self.root.unlink()
        write(self.root/'launcher/launcher.files', (self.base/'launcher.files').read_bytes().replace(
            ARM.encode(), PC.encode()))
        self.call('installed', 'no')
        self.call('install', 'folder')
        self.call('remove', 'refused')

    def test_second_install_cannot_claim_managed_shortcuts(self):
        self.legacy()
        self.call('install')
        self.call('playable')
        mine = snapshot(self.menu), snapshot(backup(self.menu))
        second = self.base/'card/another'
        self.call('install', root=second)
        self.call('playable', 'refused', root=second)
        self.call('remove', root=second)
        self.assertEqual((snapshot(self.menu), snapshot(backup(self.menu))), mine)
        self.call('remove')
        self.assertEqual(snapshot(self.menu), mine[1])

    def test_linked_parents_are_not_traversed(self):
        self.legacy()
        original = snapshot(self.menu)
        self.call('install')
        elsewhere = self.base/'elsewhere'
        self.menu.parent.rename(elsewhere)
        self.menu.parent.symlink_to(elsewhere)
        self.call('playable', 'refused')
        self.assertEqual(snapshot(elsewhere/NAME), original)
        self.menu.parent.unlink()
        elsewhere.rename(self.menu.parent)
        art = self.root/'launcher/art'
        art.rename(elsewhere)
        art.symlink_to(elsewhere)
        self.call('playable', 'refused')
        self.call('install', 'folder')
        self.call('remove', 'refused')
        self.assertTrue(art.is_symlink())
        self.assertEqual((elsewhere/'icon.png').read_bytes(), b'icon')
        self.assertEqual(snapshot(self.menu), original)

    def test_preserve_links_and_unknown_files(self):
        self.legacy()
        foreign = self.base/'other'
        self.menu.rename(foreign)
        self.menu.symlink_to(foreign)
        original = snapshot(foreign)
        lock = self.profile/'launcher.lock'
        lock.symlink_to(foreign)
        self.call('install', 'busy')
        self.assertTrue(lock.is_symlink())
        lock.unlink()
        self.call('install')
        self.call('playable', 'refused')
        extra = self.root/'launcher/.personal'
        write(extra, b'mine')
        self.call('install', 'folder')
        self.call('remove')
        self.assertTrue(self.menu.is_symlink())
        self.assertEqual(snapshot(foreign), original)
        self.assertEqual(extra.read_bytes(), b'mine')

    @unittest.skipUnless(platform.machine() == 'x86_64', 'PC regression check')
    def test_linux_pc_unchanged(self):
        self.package(PC)
        self.root = self.home/'Games/Egregore'
        self.call('default', self.root)
        self.call('install', desktop=True)
        self.assertTrue(self.menu.exists() and self.desktop.exists())
        self.assertNotIn('--compatibility', self.menu.read_text())
        self.call('remove')
        self.assertFalse(self.menu.exists() or self.desktop.exists() or self.root.exists())


if __name__ == '__main__':
    unittest.main(verbosity=2)
