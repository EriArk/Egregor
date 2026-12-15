#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Publisher for the maintainer account only. No build tree, desktop session,
# Git credentials in unit files or private signing key in the service.
set -euo pipefail
cd "$(dirname "$0")"
umask 077
svc="$HOME/.config/systemd/user"
dest="$HOME/.local/lib/egregore-daily"
queue="$HOME/.local/state/egregore-daily"
mkdir -p "$svc" "$dest" "$queue"
install -m600 daily.py news.py testing.pub "$dest/"
touch "$queue/wake"
cat > "$svc/egregore-daily.service" <<'UNIT'
[Unit]
Description=Publish signed Egregore Daily builds
ConditionPathExistsGlob=%h/.local/state/egregore-daily/[0-9]*
[Service]
Type=oneshot
Environment=PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin
ExecStart=/usr/bin/python3 -u %h/.local/lib/egregore-daily/daily.py
TimeoutStartSec=25min
NoNewPrivileges=yes
InaccessiblePaths=-%h/.config/egregore-updates
UMask=0077
UNIT
cat > "$svc/egregore-daily.path" <<'UNIT'
[Unit]
Description=Publish when a tested Egregore build is ready
[Path]
PathChanged=%h/.local/state/egregore-daily/wake
[Install]
WantedBy=default.target
UNIT
cat > "$svc/egregore-daily.timer" <<'UNIT'
[Unit]
Description=Retry interrupted Egregore Daily uploads
[Timer]
OnCalendar=*:0/10
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --now egregore-daily.{path,timer}
systemctl --user start --no-block egregore-daily.service
