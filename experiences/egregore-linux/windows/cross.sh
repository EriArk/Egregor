#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Run in a fresh cross-build directory with the UCRT64 SDK in ./ucrt64.
set -euo pipefail
export SRC="$(cd "$(dirname "$0")/.." && pwd)"
export NATIVE="$(realpath "${1:?Pass the native CMake build directory}")"
case "${2:-}" in
    "") target=all ;;
    --pc) target=egregore.exe ;;
    *) echo "Expected a native build directory and optional --pc" >&2; exit 2 ;;
esac
export CXX="${CXX:-x86_64-w64-mingw32-g++-posix}"
mkdir -p buildwin
x86_64-w64-mingw32-windres --preprocessor="$CXX" --preprocessor-arg=-E --preprocessor-arg=-xc -I "$SRC/windows" -i "$SRC/windows/icon.rc" -o buildwin/icon.o
python3 - <<'PY'
from pathlib import Path
import os,re
src=Path(os.environ['SRC'])
r=src.parents[1]
p=Path(os.environ['NATIVE'])
files=[src/'main.cpp',p/'egregore_autogen/mocs_compilation.cpp',p/'.qt/rcc/qrc_skin.cpp']
files += [r/'src'/f for f in re.findall(r'\$\{src\}/([^ \n\)]+\.cpp)',(src/'CMakeLists.txt').read_text())]
with open('Makefile.win','w') as fp:
    print('CXX='+os.environ['CXX'],file=fp)
    print('CPPFLAGS=-std=c++20 -DWIN32 -D_WIN32_WINNT=0x0a00 -DNOMINMAX -DQT_NO_DEBUG -O1 -mcrtdll=ucrt -fno-keep-inline-dllexport -I'+str(r/'src')+' -isystem ucrt64/include/qt6 -isystem ucrt64/include '+' '.join('-isystem ucrt64/include/qt6/Qt'+q for q in ('Gui','Concurrent','Core','Network','Qml','Widgets')),file=fp)
    print('LDFLAGS=-mwindows -mcrtdll=ucrt -s -Lucrt64/lib',file=fp)
    print('all: egregore.exe egregore-launcher.exe',file=fp)
    print('egregore.exe: buildwin/icon.o '+' '.join('buildwin/'+f.stem+'.o' for f in files),file=fp)
    print('\t$(CXX) $(LDFLAGS) -o $@ $^ -lQt6Widgets -lQt6Gui -lQt6Network -lQt6Concurrent -lQt6Qml -lqt6keychain -lcrypto -lQt6Core',file=fp)
    for f in files:
        print('buildwin/'+f.stem+'.o: '+str(f)+'\n\t$(CXX) $(CPPFLAGS) -MMD -c $< -o $@',file=fp)
    print('egregore-launcher.exe: buildwin/icon.o',src/'updates/launcher.cpp',src/'updates/channel.h',src/'updates/build.txt',file=fp)
    print('\t$(CXX) $(CPPFLAGS) $(LDFLAGS) -DEGREGORE_BUILD=$$(cat '+str(src/'updates/build.txt')+') -o $@ buildwin/icon.o '+str(src/'updates/launcher.cpp')+' -lQt6Widgets -lQt6Gui -lQt6Network -lcrypto -lQt6Core',file=fp)
    print('-include buildwin/*.d',file=fp)
PY
make -f Makefile.win -j"${JOBS:-4}" "$target"
