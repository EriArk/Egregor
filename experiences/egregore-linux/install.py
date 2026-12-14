#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Register the unpacked game for this user. Do not move or replace OS files."""
import os
from pathlib import Path
import shutil

root=Path(__file__).resolve().parent
data=Path(os.environ.get("XDG_DATA_HOME", Path.home()/".local/share"))
icons=data/"icons/hicolor/scalable/apps"
apps=data/"applications"
for path in [icons,apps]:
    path.mkdir(parents=True,exist_ok=True)
shutil.copy2(root/"egregore.svg",icons/"art.abysstail.Egregore.svg")
command=str(root/"Egregore").replace("%","%%")
for char in ('\\','"','`','$'):
    command=command.replace(char,'\\'+char)
command=command.replace('\\','\\\\')
(apps/"art.abysstail.Egregore.desktop").write_text(f'''[Desktop Entry]
Type=Application
Name=Egregore
Comment=Explore the Egregore with your OctoFox pilot
Exec="{command}"
Icon=art.abysstail.Egregore
Terminal=false
Categories=Game;AdventureGame;
Actions=Compatibility;

[Desktop Action Compatibility]
Name=Start in compatibility mode
Exec="{command}" --compatibility
''')
