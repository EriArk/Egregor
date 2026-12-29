#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build standalone launchers. Optionally embed a local Armada game for migration."""
import argparse
import base64
import gzip
import hashlib
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import tarfile
import tempfile
if __package__:
    from . import pack
else:
    import pack

here = Path(__file__).resolve().parent
host = here.parent
repo = host.parents[1]
call = subprocess.check_call


def signed_bundle(source, output, build, index, public_key):
    """Rebuild the blocks locally and match the exact server-signed catalog."""
    pack.require(index.stat().st_size <= pack.MAX_INDEX, 'Index too large')
    data = index.read_bytes()
    envelope = json.loads(data)
    pack.require(isinstance(envelope, dict) and set(envelope) == {'payload', 'signature'},
                 'Invalid release index')
    signature = base64.b64decode(envelope['signature'], validate=True)
    pack.require(len(signature) == 64, 'Invalid Ed25519 signature')
    pack.require(not output.exists() and not output.is_symlink()
                 and not output.resolve().is_relative_to(source.resolve()), 'Use a separate output directory')
    with tempfile.TemporaryDirectory(dir=output.parent) as scratch:
        work = Path(scratch)
        objects = work/'offline/objects'
        objects.mkdir(parents=True)
        raw = pack.encode(pack.package(source, objects, build, pack.ARMADA)[0])
        pack.require(base64.b64encode(raw).decode('ascii') == envelope['payload'],
                     'Release index does not describe this Armada build')
        (work/'payload').write_bytes(raw)
        (work/'signature').write_bytes(signature)
        call(['openssl', 'pkeyutl', '-verify', '-pubin', '-inkey', public_key, '-rawin',
              '-in', work/'payload', '-sigfile', work/'signature'])
        (work/'offline/index.json').write_bytes(data)
        (work/'offline').rename(output)


def offline_game(source, folder, build, signed_index=None):
    if signed_index:
        signed_bundle(source, folder/'offline', build, signed_index, here/'armada.pub')
        public = (here/'armada.pub').read_text()
    else:
        # Local builds pin one disposable signature. Never trust it for downloads.
        with tempfile.TemporaryDirectory() as scratch:
            key = Path(scratch)/'private.pem'
            call(['openssl', 'genpkey', '-algorithm', 'ED25519', '-out', key])
            public = subprocess.check_output(['openssl', 'pkey', '-in', key, '-pubout'], text=True)
            pack.build(source, folder/'offline', build, key, pack.ARMADA)
    index = (folder/'offline/index.json').read_bytes()
    # Two copies on the target volume (repair blocks and runnable files),
    # plus room for the launcher, filesystem overhead and temporary files.
    minimum = sum(p.stat().st_size for d in (source, folder/'offline')
                  for p in d.rglob('*') if p.is_file()) + 96 * 1024**2
    return public, hashlib.sha256(index).hexdigest(), minimum


def verification_key(filename):
    der = subprocess.check_output(['openssl', 'pkey', '-pubin', '-in', here/filename, '-outform', 'DER'])
    if len(der) != 44 or not der.startswith(bytes.fromhex('302a300506032b6570032100')):
        raise ValueError('Expected a public Ed25519 verification key')
    return '-----BEGIN PUBLIC KEY-----\n' + base64.b64encode(der).decode('ascii') + '\n-----END PUBLIC KEY-----'


def compile_launcher(work, dest, prefix, armada=False, offline=None):
    desktop = 'desktop-windows-v2.pub' if prefix else 'desktop-linux-v2.pub'
    key = verification_key('armada.pub' if armada else desktop)
    header = 'constexpr char deliveryKey[] = R"pem(' + key + '\n)pem";\n'
    if armada:
        header += '#if !defined(Q_OS_LINUX) || !defined(Q_PROCESSOR_ARM_64)\n#error Expected a Linux AArch64 compiler\n#endif\n'
    else:
        previous = verification_key('desktop.pub')
        if previous == key:
            raise ValueError('Expected a new desktop delivery key')
        header += 'constexpr char legacyDesktopKey[] = R"pem(' + previous + '\n)pem";\n'
    if offline:
        public, sha, minimum = offline
        header += ('#define EGREGORE_OFFLINE_INSTALLER\n'
                   'constexpr char offlineKey[] = R"pem(' + public + ')pem";\n'
                   'constexpr char offlineSha[] = "' + sha + '";\n'
                   f'constexpr qint64 offlineBytes = {minimum}LL;\n')
    if not (work/'anchor.h').is_file() or (work/'anchor.h').read_text() != header:
        (work/'anchor.h').write_text(header)
    objects = []
    flags = ['-std=c++20', '-DQT_NO_DEBUG', '-O2', '-Wall', '-Wextra', '-I', str(work)]
    if prefix:
        cc = os.environ.get('CXX', 'x86_64-w64-mingw32-g++-posix')
        flags += ['-DWIN32', '-D_WIN32_WINNT=0x0a00', '-DNOMINMAX', '-mcrtdll=ucrt', '-fno-keep-inline-dllexport']
        for inc in ['qt6', '.', 'qt6/QtGui', 'qt6/QtCore', 'qt6/QtNetwork', 'qt6/QtWidgets']:
            flags.extend(['-isystem', str(prefix/'include'/inc)])
        objects.append(work/'icon.o')
        call(['x86_64-w64-mingw32-windres', '--preprocessor='+cc, '--preprocessor-arg=-E',
              '--preprocessor-arg=-xc', '-I', host/'windows', '-i', host/'windows/icon.rc', '-o', objects[-1]])
        link = ['-mcrtdll=ucrt', '-mwindows', '-Wl,--no-insert-timestamp', '-L', prefix/'lib',
                '-lQt6Widgets', '-lQt6Gui', '-lQt6Network', '-lcrypto', '-lQt6Core', '-lshell32', '-lole32', '-luuid']
    else:
        cc = os.environ.get('CXX', 'g++')
        def pkg(mode):
            return shlex.split(subprocess.check_output(
                ['pkg-config', mode, 'Qt6Widgets', 'Qt6Network', 'libcrypto'], text=True))
        cross = shlex.split(os.environ.get('CXXFLAGS', '')) if armada else []
        flags += cross + pkg('--cflags') + ['-fPIC']
        link = cross + ['-Wl,-z,relro,-z,now'] + pkg('--libs')
        if armada:
            # Load the matching TLS library before Qt discovers its TLS backend.
            link += ['-Wl,--enable-new-dtags,-z,origin,-rpath,$ORIGIN/lib',
                     '-Wl,--no-as-needed', '-lssl', '-Wl,--as-needed']
    for src in ['engine', 'setup', 'main']:
        unit = here/(src+'.cpp')
        obj = work/(src+'.o')
        inputs = [unit, here/'engine.h', here/'setup.h', here/'build.py', work/'anchor.h']
        if not obj.exists() or max(p.stat().st_mtime_ns for p in inputs) > obj.stat().st_mtime_ns:
            call([cc, *flags, '-c', unit, '-o', obj])
        objects.append(obj)
    call([cc, '-s', '-o', dest, *objects, *link])
    if not prefix:
        pack.check_executable(dest, pack.ARMADA if armada else pack.LINUX)


def armada_runtime(folder, source):
    """Bundle only the ARM64 OpenSSL pair and its distribution notices."""
    (folder/'lib').mkdir()
    (folder/'runtime-licenses').mkdir()
    for name in ['libcrypto.so.3', 'libssl.so.3', 'copyright', 'Apache-2.0.txt']:
        path = source/name
        pack.require(path.is_file() and not path.is_symlink() and path.stat().st_size > 0,
                     f'Missing or linked Armada runtime input: {name}')
        if name.startswith('lib'):
            pack.check_executable(path, pack.ARMADA)
            dynamic = subprocess.check_output(['readelf', '-dW', path], env=dict(os.environ, LC_ALL='C'), text=True)
            pack.require(any('(SONAME)' in line and f'[{name}]' in line for line in dynamic.splitlines()),
                         f'Unexpected ARM64 library identity: {name}')
            if name == 'libssl.so.3':
                pack.require(any('(NEEDED)' in line and '[libcrypto.so.3]' in line for line in dynamic.splitlines()),
                             'Expected OpenSSL 3 dependency')
            shutil.copyfile(path, folder/'lib'/name)
        else:
            shutil.copyfile(path, folder/'runtime-licenses'/('openssl-'+name))


def stage(work, folder, prefix, armada=False, payload=None, signed_index=None, openssl=None):
    entry = 'Egregore.exe' if prefix else 'egregore-launcher'
    folder.mkdir()
    seed = offline_game(payload, folder, int((host/'updates/build.txt').read_text()), signed_index) if payload else None
    compile_launcher(work, folder/entry, prefix, armada, seed)
    if prefix:
        call([sys.executable,'-B',host/'windows/qt_runtime.py','--out',folder,'--prefix',prefix])
    elif armada:
        armada_runtime(folder, openssl)
    else:
        call([sys.executable,'-B',host/'tools/bundle_linux.py','--out',folder,'--entry',entry])
    shutil.copytree(here/'art', folder/'art')
    notice = host/'armada/DELIVERY.txt' if armada else here/'DELIVERY.txt'
    for path in [repo/'LICENSE', here/'strings.txt', notice]:
        shutil.copyfile(path, folder/path.name)
    content = ['Egregore Armada / AbyssTail / v1' if armada else 'Egregore Desktop / AbyssTail / v1']
    for f in sorted(folder.rglob('*')):
        if f.is_symlink():
            raise ValueError('Links are not launcher inputs')
        if f.is_file():
            content.append(hashlib.sha256(f.read_bytes()).hexdigest() + '  ' + f.relative_to(folder).as_posix())
    (folder/'launcher.files').write_text('\n'.join(content)+'\n', encoding='ascii')
    if not prefix:
        (folder/entry).rename(folder/'Install Egregore')
    return content[1:]


def windows(work, folder, artifact, paths):
    cleanup = []
    directories = set()
    for line in paths:
        path = line[66:]
        if any(c in path for c in '$"\n\r') or '..' in Path(path).parts:
            raise ValueError(path)
        cleanup.append('  Delete "$INSTDIR\\' + path.replace('/','\\') + '"')
        for d in Path(path).parents:
            if d != Path('.'):
                directories.add(str(d).replace('/','\\'))
    for d in sorted(directories, key=lambda s: (-s.count('\\'),s)):
        cleanup.append('  RMDir "$INSTDIR\\' + d + '"')
    (work/'cleanup.nsh').write_text('\n'.join(cleanup)+'\n')
    call(['makensis','-V2','-NOCD','-DPAYLOAD='+str(folder),'-DOUTPUT='+str(artifact),
          '-DWORK='+str(work),'-DICON='+str(host/'windows/egregore.ico'),here/'setup.nsi'],cwd=work)


def normalise(entry):
    entry.uid = entry.gid = 0
    entry.uname = entry.gname = 'root'
    entry.mode = 0o755 if entry.isdir() or entry.name.endswith('/Install Egregore') else 0o644
    return entry


def armada_launcher_archive(folder, artifact):
    """Keep launcher-only packages reproducible across clean builds."""
    def stable(entry):
        entry.mtime = 0
        entry.pax_headers = {}
        return normalise(entry)
    with artifact.open('xb') as dest, gzip.GzipFile(filename='', mode='wb', fileobj=dest, mtime=0) as stream:
        with tarfile.open(mode='w', fileobj=stream) as archive:
            archive.add(folder, arcname='Egregore', filter=stable)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--out', type=Path, required=True, help='Clean output directory')
    cli.add_argument('--work', type=Path, required=True, help='Dedicated per-target compiler directory')
    target = cli.add_mutually_exclusive_group()
    target.add_argument('--ucrt', type=Path, help='Windows build with the game UCRT64 SDK')
    target.add_argument('--armada', action='store_true', help='Build on or cross-compile for Armada AArch64')
    cli.add_argument('--armada-openssl', type=Path, default=os.environ.get('EGREGORE_ARMADA_OPENSSL'),
                     help='Directory with ARM64 libcrypto.so.3, libssl.so.3, copyright and Apache-2.0.txt')
    cli.add_argument('--offline-game', type=Path, help='Include this compiled Armada game for offline setup and repair')
    cli.add_argument('--offline-index', type=Path, help='Use the signed Armada release index for the bundled game')
    cli.add_argument('--stage-only', action='store_true')
    args = cli.parse_args()
    if args.armada and not args.armada_openssl:
        cli.error('--armada requires --armada-openssl DIR or EGREGORE_ARMADA_OPENSSL')
    if args.offline_game and not args.armada:
        cli.error('--offline-game requires --armada')
    if args.offline_index and not args.offline_game:
        cli.error('--offline-index requires --offline-game')
    prefix = args.ucrt.resolve(strict=True) if args.ucrt else None
    out = args.out.resolve()
    work = args.work.resolve()
    out.mkdir(exist_ok=True, parents=True)
    work.mkdir(exist_ok=True, parents=True)
    folder = out/'Egregore'
    files = stage(work, folder, prefix, args.armada, args.offline_game, args.offline_index, args.armada_openssl)
    if args.stage_only:
        return
    if prefix:
        artifact = out/'Egregore-Setup-x64.exe'
        windows(work, folder, artifact, files)
    else:
        if args.armada:
            artifact = out/('Egregore-Setup-Armada-aarch64.tar.gz' if args.offline_game else
                            'Egregore-Launcher-Armada-aarch64.tar.gz')
        else:
            artifact = out/'Egregore-Launcher-Linux-x86_64.tar.gz'
        if args.armada and not args.offline_game:
            armada_launcher_archive(folder, artifact)
        else:
            with tarfile.open(artifact,'w:gz',compresslevel=6 if args.offline_game else 9) as archive:
                archive.add(folder,arcname='Egregore',filter=normalise)
    with artifact.open('rb') as stream:
        print(artifact.name, artifact.stat().st_size, hashlib.file_digest(stream, 'sha256').hexdigest())


if __name__ == '__main__':
    main()
