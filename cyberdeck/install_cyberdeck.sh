#!/usr/bin/env bash
# =====================================================================
#  Moonlight Cyberdeck Installer for Gateway + antiX + KolibriOS
#  Run once from antiX on the Gateway:
#      sudo bash install_cyberdeck.sh
#
#  What this script does (safely, with full backups first):
#    1. Finds your existing KolibriOS image (kolibri.img or kolibri.iso)
#       and extracts /kolibrios/ games & apps if booting from an ISO.
#    2. Installs "moonlight" (Sailor Moon diary) & "mothlight" inside
#       KolibriOS and configures AUTORUN.DAT to auto-launch Moonlight!
#    3. Uses a writable internal FAT32 partition if one exists (enabling
#       native rdsave persistence & full read/write game permissions),
#       or installs cleanly into /boot/kolibri + /kolibrios on ext4.
#    4. Adds a UUID-safe GRUB menu entry at #0 (default!) with a 3-sec
#       timeout so the Gateway boots straight into KolibriOS while
#       keeping antiX right below it as option #2.
# =====================================================================
set -euo pipefail

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "Please run this installer with sudo:"
    echo "    sudo bash \"$0\""
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOONLIGHT_BIN="${SCRIPT_DIR}/moonlight"
MOTHLIGHT_BIN="${SCRIPT_DIR}/mothlight"

if [[ ! -f "$MOONLIGHT_BIN" ]]; then
    echo "ERROR: Could not find 'moonlight' binary beside this script (${SCRIPT_DIR})."
    exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="/var/backups/moonlight-cyberdeck-${STAMP}"
mkdir -p "$BACKUP_DIR"

echo "============================================================"
echo "  Moonlight Sailor Moon Cyberdeck Installer (KolibriOS)"
echo "============================================================"
echo "Backups will be saved to: ${BACKUP_DIR}"
echo

# ---------------------------------------------------------------------
# 1. Locate existing KolibriOS image (.img or .iso) and memdisk
# ---------------------------------------------------------------------
FOUND_IMG=""
FOUND_ISO=""
FOUND_MEMDISK=""

# Check GRUB custom configs first
for cfg in /etc/grub.d/* /boot/grub/grub.cfg; do
    [[ -f "$cfg" ]] || continue
    while IFS= read -r line; do
        for tok in $line; do
            clean="${tok#\)}"
            clean="${clean##*\)}"
            clean="${clean#\"}"
            clean="${clean%\"}"
            clean="${clean#\'}"
            clean="${clean%\'}"
            if [[ "$clean" == *kolibri*.img ]] && [[ -f "$clean" ]] && [[ -z "$FOUND_IMG" ]]; then
                FOUND_IMG="$clean"
            elif [[ "$clean" == *kolibri*.iso ]] && [[ -f "$clean" ]] && [[ -z "$FOUND_ISO" ]]; then
                FOUND_ISO="$clean"
            elif [[ "$clean" == *memdisk ]] && [[ -f "$clean" ]] && [[ -z "$FOUND_MEMDISK" ]]; then
                FOUND_MEMDISK="$clean"
            fi
        done
    done < <(grep -iE 'kolibri|memdisk' "$cfg" 2>/dev/null || true)
done

# Fallback filesystem search in common places
if [[ -z "$FOUND_IMG" ]]; then
    FOUND_IMG="$(find /boot / /home -maxdepth 3 -iname 'kolibri*.img' -type f 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$FOUND_ISO" ]]; then
    FOUND_ISO="$(find /boot / /home -maxdepth 3 -iname 'kolibri*.iso' -type f 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$FOUND_MEMDISK" ]]; then
    for cand in /boot/memdisk /boot/kolibri/memdisk /usr/lib/syslinux/memdisk /usr/lib/syslinux/modules/bios/memdisk /usr/share/syslinux/memdisk; do
        if [[ -f "$cand" ]]; then
            FOUND_MEMDISK="$cand"
            break
        fi
    done
fi

echo "Detected KolibriOS files:"
echo "  kolibri.img : ${FOUND_IMG:-<not found>}"
echo "  kolibri.iso : ${FOUND_ISO:-<not found>}"
echo "  memdisk     : ${FOUND_MEMDISK:-<not found>}"
echo

if [[ -z "$FOUND_IMG" && -z "$FOUND_ISO" ]]; then
    echo "ERROR: Could not find kolibri.img or kolibri.iso on this machine."
    echo "If you have kolibri.img on this USB stick, copy it beside this script and re-run."
    exit 1
fi

# ---------------------------------------------------------------------
# 2. Check for a writable internal FAT32 partition (best for persistence!)
# ---------------------------------------------------------------------
USB_DEV="$(df --output=source "$SCRIPT_DIR" 2>/dev/null | tail -n 1 || true)"
USB_DISK="${USB_DEV%%[0-9]*}"
FAT_PART=""
FAT_MOUNT=""
FAT_TEMP_MOUNT=0

while IFS= read -r line; do
    dev="$(echo "$line" | awk '{print $1}')"
    fstype="$(echo "$line" | awk '{print $2}')"
    mnt="$(echo "$line" | awk '{$1=""; $2=""; sub(/^  */, ""); print}')"
    [[ "$fstype" == "vfat" ]] || continue
    [[ -n "$USB_DISK" && "$dev" == "${USB_DISK}"* ]] && continue
    # Skip tiny EFI-only partitions under 64MB
    size_mb="$(lsblk -bn -o SIZE "$dev" 2>/dev/null | awk '{print int($1/1048576)}')"
    if [[ "${size_mb:-0}" -ge 64 ]]; then
        FAT_PART="$dev"
        FAT_MOUNT="$mnt"
        break
    fi
done < <(lsblk -rn -o PATH,FSTYPE,MOUNTPOINT 2>/dev/null || true)

USE_FAT_PERSIST=0
TARGET_DIR="/boot/kolibri"
GAMES_PARENT="/"

if [[ -n "$FAT_PART" ]]; then
    echo "Awesome! Found an internal FAT32 partition (${FAT_PART})!"
    echo "Installing KolibriOS there gives you FULL native rdsave persistence"
    echo "and full read/write permissions for KolibriOS games."
    read -r -p "Install KolibriOS + games onto ${FAT_PART}? [Y/n] " ans
    if [[ ! "$ans" =~ ^[Nn]$ ]]; then
        USE_FAT_PERSIST=1
        if [[ -z "$FAT_MOUNT" ]]; then
            FAT_MOUNT="/mnt/kolibri_fat_${STAMP}"
            mkdir -p "$FAT_MOUNT"
            mount "$FAT_PART" "$FAT_MOUNT"
            FAT_TEMP_MOUNT=1
        fi
        TARGET_DIR="${FAT_MOUNT}/kolibri_boot"
        GAMES_PARENT="${FAT_MOUNT}"
    fi
fi

mkdir -p "$TARGET_DIR"

WORK_DIR="$(mktemp -d /tmp/moonlight_install.XXXXXX)"
ISO_MNT="${WORK_DIR}/iso"
IMG_MNT="${WORK_DIR}/img"
mkdir -p "$ISO_MNT" "$IMG_MNT"

cleanup() {
    sync || true
    mountpoint -q "$IMG_MNT" && umount "$IMG_MNT" || true
    mountpoint -q "$ISO_MNT" && umount "$ISO_MNT" || true
    if [[ "$FAT_TEMP_MOUNT" -eq 1 && -n "$FAT_MOUNT" ]] && mountpoint -q "$FAT_MOUNT"; then
        umount "$FAT_MOUNT" || true
        rmdir "$FAT_MOUNT" 2>/dev/null || true
    fi
    rm -rf "$WORK_DIR" || true
}
trap cleanup EXIT

# ---------------------------------------------------------------------
# 3. Prepare kolibri.img & extract /kolibrios/ games folder if ISO exists
# ---------------------------------------------------------------------
DEST_IMG="${TARGET_DIR}/kolibri.img"

if [[ -n "$FOUND_ISO" ]]; then
    echo "Backing up and inspecting ${FOUND_ISO}..."
    cp -a "$FOUND_ISO" "${BACKUP_DIR}/"
    mount -o loop,ro "$FOUND_ISO" "$ISO_MNT"
    ISO_IMG="$(find "$ISO_MNT" -iname 'kolibri.img' -type f | head -n 1 || true)"
    if [[ -n "$ISO_IMG" && -z "$FOUND_IMG" ]]; then
        cp "$ISO_IMG" "$DEST_IMG"
        echo "Extracted kolibri.img from ISO."
    fi
    # Extract memdisk from ISO if we didn't find one on the system
    if [[ -z "$FOUND_MEMDISK" ]]; then
        ISO_MEMDISK="$(find "$ISO_MNT" -iname 'memdisk' -type f | head -n 1 || true)"
        if [[ -n "$ISO_MEMDISK" ]]; then
            cp "$ISO_MEMDISK" "${TARGET_DIR}/memdisk"
            FOUND_MEMDISK="${TARGET_DIR}/memdisk"
            echo "Extracted memdisk from ISO."
        fi
    fi
    # Extract /kolibrios/ games & extra apps folder so all games work!
    ISO_EXTRA="$(find "$ISO_MNT" -maxdepth 2 -iname 'kolibrios' -type d | head -n 1 || true)"
    if [[ -n "$ISO_EXTRA" ]]; then
        echo "Extracting KolibriOS games & extra apps to ${GAMES_PARENT}/kolibrios ..."
        mkdir -p "${GAMES_PARENT}/kolibrios"
        cp -a "${ISO_EXTRA}/." "${GAMES_PARENT}/kolibrios/"
        echo "Games & apps extracted!"
    fi
    umount "$ISO_MNT"
fi

if [[ -n "$FOUND_IMG" ]]; then
    cp -a "$FOUND_IMG" "${BACKUP_DIR}/"
    if [[ "$(readlink -f "$FOUND_IMG")" != "$(readlink -f "$DEST_IMG" 2>/dev/null || echo "$DEST_IMG")" ]]; then
        cp "$FOUND_IMG" "$DEST_IMG"
    fi
fi

if [[ ! -f "$DEST_IMG" ]]; then
    echo "ERROR: Could not prepare ${DEST_IMG}."
    exit 1
fi

if [[ -z "$FOUND_MEMDISK" ]]; then
    echo "ERROR: Could not find Syslinux 'memdisk' binary."
    echo "In antiX, install it once with: sudo apt-get update && sudo apt-get install -y syslinux-common"
    echo "Then re-run this script!"
    exit 1
fi

if [[ "$FOUND_MEMDISK" != "${TARGET_DIR}/memdisk" ]]; then
    cp "$FOUND_MEMDISK" "${TARGET_DIR}/memdisk"
fi
DEST_MEMDISK="${TARGET_DIR}/memdisk"

# Also copy moonlight & mothlight into /kolibrios/ as an always-available copy
mkdir -p "${GAMES_PARENT}/kolibrios"
cp "$MOONLIGHT_BIN" "${GAMES_PARENT}/kolibrios/moonlight"
[[ -f "$MOTHLIGHT_BIN" ]] && cp "$MOTHLIGHT_BIN" "${GAMES_PARENT}/kolibrios/mothlight"

# ---------------------------------------------------------------------
# 4. Mount kolibri.img, inject Moonlight, and configure AUTORUN.DAT
# ---------------------------------------------------------------------
echo "Mounting ${DEST_IMG} to install Moonlight Diary..."
mount -o loop "$DEST_IMG" "$IMG_MNT"

FREE_KB="$(df -k --output=avail "$IMG_MNT" | tail -n 1 | tr -d ' ')"
NEED_KB="$(( ($(stat -c%s "$MOONLIGHT_BIN") + 1023) / 1024 + 8 ))"
APP_KOLIBRI_PATH=""

if [[ "$FREE_KB" -ge "$NEED_KB" ]]; then
    cp "$MOONLIGHT_BIN" "${IMG_MNT}/MOONLIGHT"
    APP_KOLIBRI_PATH="/SYS/MOONLIGHT"
    echo "Installed Moonlight directly inside kolibri.img (${APP_KOLIBRI_PATH})!"
else
    echo "Note: kolibri.img only has ${FREE_KB} KB free (Moonlight needs ~${NEED_KB} KB)."
    echo "Moonlight is installed in ${GAMES_PARENT}/kolibrios/moonlight instead!"
    APP_KOLIBRI_PATH="/KOLIBRIOS/MOONLIGHT"
fi

# Configure AUTORUN.DAT to auto-launch Moonlight on KolibriOS startup
AUTORUN_FILE=""
for cand in "${IMG_MNT}/SETTINGS/AUTORUN.DAT" "${IMG_MNT}/settings/autorun.dat" "${IMG_MNT}/AUTORUN.DAT" "${IMG_MNT}/autorun.dat"; do
    if [[ -f "$cand" ]]; then
        AUTORUN_FILE="$cand"
        break
    fi
done

read -r -p "Auto-launch Moonlight Diary automatically when KolibriOS starts? [Y/n] " auto_ans
if [[ ! "$auto_ans" =~ ^[Nn]$ ]]; then
    if [[ -n "$AUTORUN_FILE" ]]; then
        cp "$AUTORUN_FILE" "${BACKUP_DIR}/AUTORUN.DAT.orig"
        # Remove any old MOONLIGHT / MOTHLIGHT autorun lines to avoid duplicates
        grep -viE 'MOONLIGHT|MOTHLIGHT' "$AUTORUN_FILE" > "${WORK_DIR}/autorun.new" || true
        if grep -qE '^[[:space:]]*#[[:space:]]*/SYS/' "$AUTORUN_FILE"; then
            # Modern KolibriOS LAUNCHER format: # /PATH "ARGS" DELAY (in 1/100 sec)
            # Use 250 (2.5s) when launching from /KOLIBRIOS so SEARCHAP & USB finish mounting first
            AUTO_DELAY=25
            [[ "$APP_KOLIBRI_PATH" == /KOLIBRIOS/* ]] && AUTO_DELAY=250
            printf '# %s "" %s\r\n' "$APP_KOLIBRI_PATH" "$AUTO_DELAY" >> "${WORK_DIR}/autorun.new"
        else
            printf '%s\r\n' "$APP_KOLIBRI_PATH" >> "${WORK_DIR}/autorun.new"
        fi
        cp "${WORK_DIR}/autorun.new" "$AUTORUN_FILE"
        echo "Configured ${AUTORUN_FILE} to auto-launch ${APP_KOLIBRI_PATH}!"
    else
        echo "Warning: Could not find AUTORUN.DAT inside kolibri.img (you can launch ${APP_KOLIBRI_PATH} manually)."
    fi
fi

# Ask if user wants to disable KolibriOS network startup (faster offline cyberdeck boot)
if [[ -n "$AUTORUN_FILE" ]]; then
    read -r -p "Disable KolibriOS network daemons at boot for faster offline startup? [y/N] " net_ans
    if [[ "$net_ans" =~ ^[Yy]$ ]]; then
        sed -i -E '/ZEROCONF|NETCFG|DHCP/Id' "$AUTORUN_FILE"
        echo "Trimmed network startup entries from AUTORUN.DAT."
    fi
fi

sync
umount "$IMG_MNT"

# ---------------------------------------------------------------------
# 5. Configure GRUB so KolibriOS is the DEFAULT OS (antiX right below)
# ---------------------------------------------------------------------
echo
echo "Configuring GRUB2 so KolibriOS boots by default..."
cp -a /etc/default/grub "${BACKUP_DIR}/default_grub.orig"
[[ -f /etc/grub.d/40_custom ]] && cp -a /etc/grub.d/40_custom "${BACKUP_DIR}/40_custom.orig"

TARGET_UUID="$(grub-probe --target=fs_uuid "$TARGET_DIR")"
TARGET_REL_MEMDISK="$(grub-mkrelpath "$DEST_MEMDISK")"
TARGET_REL_IMG="$(grub-mkrelpath "$DEST_IMG")"

cat > /etc/grub.d/09_kolibrios <<EOF
#!/bin/sh
exec tail -n +3 \$0
# Managed by Moonlight Cyberdeck Installer (${STAMP})
menuentry 'KolibriOS - Moonlight Cyberdeck' {
    insmod part_msdos
    insmod part_gpt
    insmod fat
    insmod ext2
    search --no-floppy --fs-uuid --set=root ${TARGET_UUID}
    linux16 ${TARGET_REL_MEMDISK}
    initrd16 ${TARGET_REL_IMG}
}
EOF
chmod +x /etc/grub.d/09_kolibrios

# Set GRUB_DEFAULT=0, disable GRUB_SAVEDEFAULT (antiX override!), and set 3s timeout
if grep -q '^GRUB_DEFAULT=' /etc/default/grub; then
    sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=0/' /etc/default/grub
else
    echo 'GRUB_DEFAULT=0' >> /etc/default/grub
fi

if grep -q '^GRUB_SAVEDEFAULT=' /etc/default/grub; then
    sed -i 's/^GRUB_SAVEDEFAULT=.*/GRUB_SAVEDEFAULT=false/' /etc/default/grub
else
    echo 'GRUB_SAVEDEFAULT=false' >> /etc/default/grub
fi

if grep -q '^GRUB_TIMEOUT=' /etc/default/grub; then
    sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=3/' /etc/default/grub
else
    echo 'GRUB_TIMEOUT=3' >> /etc/default/grub
fi

# Drop-in override so antiX /etc/default/grub.d/* files cannot override GRUB_DEFAULT
mkdir -p /etc/default/grub.d
cat > /etc/default/grub.d/99_moonlight.cfg <<'EOF'
GRUB_DEFAULT=0
GRUB_SAVEDEFAULT=false
GRUB_TIMEOUT=3
EOF

# Clear any previously saved antiX entry in grubenv
if command -v grub-editenv >/dev/null 2>&1 && [[ -f /boot/grub/grubenv ]]; then
    grub-editenv /boot/grub/grubenv unset saved_entry 2>/dev/null || true
    grub-editenv /boot/grub/grubenv set next_entry=0 2>/dev/null || true
fi
if command -v grub-set-default >/dev/null 2>&1; then
    grub-set-default 0 2>/dev/null || true
fi

update-grub

echo
echo "============================================================"
echo "  ALL DONE! Your Gateway is now a Moonlight Cyberdeck!"
echo "============================================================"
echo "Summary:"
echo "  * Default OS on boot : KolibriOS - Moonlight Cyberdeck (3s GRUB menu)"
echo "  * Second OS on boot  : antiX Linux (press Down Arrow at boot anytime)"
echo "  * KolibriOS image    : ${DEST_IMG}"
echo "  * Moonlight binary   : ${APP_KOLIBRI_PATH}"
echo "  * Diary storage      : Auto-saves to your FAT32 USB stick (/diary/)"
echo "  * Backups saved in   : ${BACKUP_DIR}"
echo
if [[ "$USE_FAT_PERSIST" -eq 1 ]]; then
    echo "Persistence tip (FAT32 enabled!):"
    echo "  Inside KolibriOS, run 'rdsave' and save to your hard drive's"
    echo "  kolibri.img whenever you want to keep OS/desktop tweaks forever!"
else
    echo "Persistence tip (ext4 internal drive):"
    echo "  * Your DIARY entries are 100% persistent on your FAT32 USB stick!"
    echo "  * Because KolibriOS treats ext4 as read-only, if you tweak KolibriOS"
    echo "    settings/wallpaper/icons and want to save them across reboots:"
    echo "      1. In KolibriOS, run 'rdsave' -> save to /usbhd0/1/kolibri.img"
    echo "      2. Next time you boot antiX, run:"
    echo "         sudo bash \"${SCRIPT_DIR}/sync_kolibri_img.sh\""
    echo "    (Or create a small 256MB FAT32 partition once and re-run this installer.)"
fi
echo
echo "Reboot now to launch your Moonlight Cyberdeck!"
