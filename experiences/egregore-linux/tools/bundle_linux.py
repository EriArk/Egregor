#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stage unmodified Debian 12 Qt libraries for a Linux desktop executable.

Build only on an isolated Debian amd64 host using trusted inputs. The
application loads Qt from a sibling lib folder. Drivers, fonts, audio,
keyring service and system CA certificates remain managed by the OS.
"""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
import tarfile


LIB = Path('/usr/lib/x86_64-linux-gnu')
PLUGINS = LIB/'qt6/plugins'
REQUIRED = (
    'platforms/libqxcb.so', 'platforms/libqwayland-egl.so', 'platforms/libqwayland-generic.so',
    'wayland-decoration-client/libbradient.so', 'wayland-shell-integration/libxdg-shell.so',
    'wayland-graphics-integration-client/libqt-plugin-wayland-egl.so',
    'xcbglintegrations/libqxcb-glx-integration.so', 'xcbglintegrations/libqxcb-egl-integration.so',
    'platforminputcontexts/libcomposeplatforminputcontextplugin.so',
    'platforminputcontexts/libibusplatforminputcontextplugin.so',
    'tls/libqopensslbackend.so', 'imageformats/libqjpeg.so', 'imageformats/libqgif.so',
)
# Qt and support libraries which may be missing on a clean Linux desktop.
PRIVATE = ('libQt6', 'libqt6keychain.', 'libssl.', 'libcrypto.', 'libmd4c.', 'libicu',
           'libdouble-conversion.', 'libb2.', 'libproxy.', 'libpcre2-16.', 'libgomp.',
           'libxcb-', 'libX11-xcb.', 'libxkbcommon-x11.', 'libxkbcommon.', 'libjpeg.')


def query(*args):
    return subprocess.check_output(args, text=True).strip()


def owner(path):
    name = query('dpkg-query', '-S', str(path.resolve(strict=True))).split(': ', 1)[0]
    fields = r'${source:Package}\t${source:Version}\t${binary:Package}\t${Version}'
    return query('dpkg-query', '-W', '-f='+fields, name)


def dependencies(binary):
    listing = query('ldd', str(binary))
    if 'not found' in listing:
        raise ValueError(f'Missing dependency for {binary.name}:\n{listing}')
    return dict(re.findall(r'^\s*(\S+) => (/.+?) \(0x[0-9a-f]+\)', listing, re.M))


def python_notices(path, out):
    # The private records interpreter is supplied by python-build-standalone.
    # Preserve its native dependency notices alongside CPython's own license.
    expected = 'edefda057867264524659d0d57e0e2870a865836d03eebfb5e8dbadb960bf242'
    if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
        raise ValueError('Expected python-build-standalone 20261211 sources. Check the Linux transport lock.')
    with tarfile.open(path) as archive:
        notices = {Path(e.name).name: archive.extractfile(e).read()
                   for e in archive if e.isfile() and re.fullmatch(
                       r'python-build-standalone-20261211/LICENSE(?:\.[A-Za-z0-9_.-]+)?', e.name)}
    if len(notices) != 25 or not all(notices.values()):
        raise ValueError('Missing notices in python-build-standalone archive')
    header = b'python-build-standalone 20261211, upstream license files\n'
    (out/'python-build-standalone.txt').write_bytes(header + b''.join(
        b'\n===== ' + name.encode() + b' =====\n' + data + b'\n'
        for name, data in sorted(notices.items())))


def stage(out, entry, python_source=None):
    if '/' in entry or not (out/entry).is_file() or (out/entry).is_symlink():
        raise ValueError('Choose a regular entry executable in the destination')
    files = {str(Path('plugins')/p): PLUGINS/p for p in REQUIRED}
    libs = {'libcrypto.so.3', 'libssl.so.3'}
    for path in [*files.values(), out/entry]:
        libs.update(name for name in dependencies(path) if name.startswith(PRIVATE))
    for name in sorted(libs):
        files['lib/'+name] = LIB/name
    # libxkbcommon-x11 uses the matching xkbcommon keymap layout. Mixing a
    # Debian 12 X11 bridge with a newer system xkbcommon can crash at startup.
    if not {'libxkbcommon.so.0', 'libxkbcommon-x11.so.0'} <= libs:
        raise ValueError('Keep X11 keyboard libraries from the same build together')
    if not {'libQt6Core.so.6', 'libQt6Gui.so.6', 'libQt6Widgets.so.6', 'libQt6Network.so.6'} <= libs:
        raise ValueError('Unexpected Linux Qt linkage')
    licenses = out/'runtime-licenses'
    licenses.mkdir()
    if python_source:
        python_notices(python_source, licenses)
    versions = set()
    for dest, src in files.items():
        versions.add(owner(src))
        target = out/dest
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.is_symlink() or not target.resolve().is_relative_to(out):
            raise ValueError(f'Unexpected staged link: {target}')
        shutil.copyfile(src, target)
        target.chmod(0o644)
    for row in sorted(versions):
        name = row.split('\t')[2].split(':')[0]
        shutil.copyfile(Path('/usr/share/doc')/name/'copyright', licenses/(name+'.txt'))
    for name in ('GPL-2', 'GPL-3', 'LGPL-2', 'LGPL-2.1', 'LGPL-3', 'Apache-2.0', 'MPL-2.0'):
        shutil.copyfile(Path('/usr/share/common-licenses')/name, licenses/(name+'.txt'))
    (licenses/'sources.tsv').write_text('Source\tSource version\tBinary\tBinary version\n' + '\n'.join(sorted(versions)) + '\n')
    (out/'qt.conf').write_text('[Paths]\nPrefix=.\nPlugins=plugins\nLibraries=lib\n')
    # DT_RPATH propagates to plugins and transitive dependencies without
    # exporting LD_LIBRARY_PATH or altering third-party library binaries.
    subprocess.run(['patchelf', '--force-rpath', '--set-rpath', '$ORIGIN/lib', out/entry], check=True)
    for name, path in dependencies(out/entry).items():
        if name in libs and Path(path).resolve() != out/'lib'/name:
            raise ValueError(f'Unexpected host dependency: {name}')
    print(f'Bundled {len(libs)} libraries, {len(REQUIRED)} plugins and {len(versions)} package notices for {entry}')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--out', type=Path, required=True)
    cli.add_argument('--entry', default='egregore')
    cli.add_argument('--python-build-source', type=Path, help='20261211 python-build-standalone source archive for the game runtime')
    args = cli.parse_args()
    stage(args.out.resolve(strict=True), args.entry, args.python_build_source)
