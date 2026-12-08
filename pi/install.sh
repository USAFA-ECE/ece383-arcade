#!/usr/bin/env bash
# One-time provisioning for the cabinet's Raspberry Pi (run as the "arcade" user,
# from the checkout at ~/arcade):   ./pi/install.sh
set -euo pipefail
cd "$(dirname "$0")/.."
# Packages (git, php, openFPGALoader, the Pi Games emulator) and ROM folders.
sudo ./tools/arcade-setup.sh
sudo cp pi/arcade-update.service pi/arcade-php.service pi/arcade-hdmi-mode.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable arcade-update.service arcade-php.service arcade-hdmi-mode.service
sudo systemctl restart arcade-php.service arcade-hdmi-mode.service
# Point the kiosk browser (FullPageOS) at the local menu.
echo "http://127.0.0.1:8000/" | sudo tee /boot/firmware/fullpageos.txt >/dev/null
echo "Installed. Reboot (or restart the kiosk browser) to see the menu."
