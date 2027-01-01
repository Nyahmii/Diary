#!/usr/bin/env bash
# =====================================================================
#  sync_kolibri_img.sh
#  If you saved your KolibriOS RAM disk to your USB stick using 'rdsave'
#  (e.g. /usbhd0/1/kolibri.img), run this once in antiX to lock those
#  changes into the Gateway's boot image permanently!
# =====================================================================
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "Please run with sudo: sudo bash \"$0\""
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
USB_IMG="${SCRIPT_DIR}/kolibri.img"
[[ -f "$USB_IMG" ]] || USB_IMG="${SCRIPT_DIR}/KOLIBRI.IMG"

if [[ ! -f "$USB_IMG" ]]; then
    echo "No kolibri.img found on this USB stick (${SCRIPT_DIR})."
    echo "Inside KolibriOS, run 'rdsave' and save to /usbhd0/1/kolibri.img first."
    exit 1
fi

DEST_IMG="/boot/kolibri/kolibri.img"
if [[ ! -f "$DEST_IMG" ]]; then
    echo "Could not find ${DEST_IMG}. Run install_cyberdeck.sh first."
    exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
cp -a "$DEST_IMG" "/boot/kolibri/kolibri.img.bak.${STAMP}"
cp "$USB_IMG" "$DEST_IMG"
sync
echo "Updated ${DEST_IMG} from ${USB_IMG}!"
echo "Previous image backed up to /boot/kolibri/kolibri.img.bak.${STAMP}"
