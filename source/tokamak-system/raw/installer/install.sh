#!/bin/sh
# Tokamak for KDE Linux: adds a "Tokamak" session next to Plasma, updated together with KDE Linux. Also for systems installed
# from the first Tokamak ISOs, which had no updates.
#   curl -fsSL @URL@/install.sh | sh
# Remove with: tokamakctl uninstall
set -eu
[ "$(. /usr/lib/os-release; echo "$ID")" = kde-linux ] || { echo "Tokamak needs KDE Linux"; exit 1; }
run0 sh -c '
  set -eu
  t=$(mktemp -d); trap "rm -rf $t" EXIT
  curl -fsSL @UPDATES@/stable/updater.tar.gz | tar -xz -C "$t" --no-same-owner
  "$t/updater/setup"
  V=$(. /usr/lib/os-release; echo "$IMAGE_VERSION")
  systemctl stop systemd-sysupdated.service || true   # one that Discover has started does not know the new component
  updatectl update component:tokamak || true
  updatectl update host || true
  if [ ! -d /opt/tokamak ] && [ -s "$(/etc/tokamak/pick --check)" ]; then
    systemctl start tokamak-pick.service; systemd-sysext refresh; systemctl start tokamak-session.path
    echo "Done: log out and pick Tokamak in the session list."
  elif ls /var/lib/tokamak/tokamak-*.raw >/dev/null 2>&1; then echo "Done: restart the computer; Tokamak is in the session list."
  else echo "There is no Tokamak for this KDE Linux yet: it comes by itself with the next update of KDE Linux."; fi
'
