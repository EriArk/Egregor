#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build either standalone launcher on Linux. No signing key, no game files."""
import argparse
import hashlib
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import tarfile

here = Path(__file__).resolve().parent
host = here.parent
repo = host.parents[1]
call = subprocess.check_call


def compile_launcher(work, dest, prefix):
    key = (here/'desktop.pub').read_text().strip()
    if not key.startswith('-----BEGIN PUBLIC KEY-----') or not key.endswith('-----END PUBLIC KEY-----'):
        raise ValueError('Expected a public Ed25519 verification key')
    header = 'constexpr char deliveryKey[] = R"pem(' + key + '\n)pem";\n'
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
        flags += pkg('--cflags') + ['-fPIC']
        link = ['-Wl,-z,relro,-z,now'] + pkg('--libs')
    for src in ['engine', 'setup', 'main']:
        unit = here/(src+'.cpp')
        obj = work/(src+'.o')
        inputs = [unit, here/'engine.h', here/'setup.h', here/'build.py', work/'anchor.h']
        if not obj.exists() or max(p.stat().st_mtime_ns for p in inputs) > obj.stat().st_mtime_ns:
            call([cc, *flags, '-c', unit, '-o', obj])
        objects.append(obj)
    call([cc, '-s', '-o', dest, *objects, *link])


def stage(work, folder, prefix):
    entry = 'Egregore.exe' if prefix else 'egregore-launcher'
    folder.mkdir()
    compile_launcher(work, folder/entry, prefix)
    if prefix:
        call([sys.executable,'-B',host/'windows/qt_runtime.py','--out',folder,'--prefix',prefix])
    else:
        call([sys.executable,'-B',host/'tools/bundle_linux.py','--out',folder,'--entry',entry])
    shutil.copytree(here/'art', folder/'art')
    for path in [repo/'LICENSE', here/'strings.txt', here/'DELIVERY.txt']:
        shutil.copyfile(path, folder/path.name)
    content = ['Egregore Desktop / AbyssTail / v1']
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


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--out', type=Path, required=True, help='Clean output directory')
    cli.add_argument('--work', type=Path, required=True, help='Dedicated per-target compiler directory')
    cli.add_argument('--ucrt', type=Path, help='Windows build with the game UCRT64 SDK')
    cli.add_argument('--stage-only', action='store_true')
    args = cli.parse_args()
    prefix = args.ucrt.resolve(strict=True) if args.ucrt else None
    out = args.out.resolve()
    work = args.work.resolve()
    out.mkdir(exist_ok=True, parents=True)
    work.mkdir(exist_ok=True, parents=True)
    folder = out/'Egregore'
    files = stage(work, folder, prefix)
    if args.stage_only:
        return
    if prefix:
        artifact = out/'Egregore-Setup-x64.exe'
        windows(work, folder, artifact, files)
    else:
        artifact = out/'Egregore-Launcher-Linux-x86_64.tar.gz'
        with tarfile.open(artifact,'w:gz',compresslevel=9) as archive:
            archive.add(folder,arcname='Egregore',filter=normalise)
    print(artifact.name, artifact.stat().st_size, hashlib.sha256(artifact.read_bytes()).hexdigest())


if __name__ == '__main__':
    main()
