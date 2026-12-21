#!/usr/bin/env bash
# arch/calamares/scripts/post-install.sh — runs inside the installed target chroot
# at the end of a Calamares offline installation.
set -euxo pipefail

REPO=/usr/share/starling/repo

echo "==> Starling Calamares post-install starting..."

# 1. Remove live-session-only packages, archiso overrides & config
pacman -Rns --noconfirm calamares 2>/dev/null || true
rm -rf /etc/calamares \
       /etc/sudoers.d/99-starling-live \
       /usr/local/bin/starling-calamares \
       /usr/share/applications/starling-calamares.desktop \
       /usr/share/applications/calamares.desktop \
       /etc/xdg/autostart/starling-calamares.desktop \
       /etc/systemd/system/getty@tty1.service.d \
       /etc/systemd/system/pacman-init.service \
       /etc/systemd/system/etc-pacman.d-gnupg.mount \
       /etc/systemd/system/choose-mirror.service \
       /etc/systemd/system/multi-user.target.wants/pacman-init.service \
       /etc/systemd/system/multi-user.target.wants/choose-mirror.service \
       /etc/systemd/journald.conf.d/volatile-storage.conf \
       /etc/mkinitcpio.conf.d/archiso.conf \
       /etc/mkinitcpio-archiso.conf \
       /etc/polkit-1/rules.d/49-nopasswd-calamares.rules \
       /etc/tmpfiles.d/starling-live.conf \
       /etc/sysusers.d/starling-live.conf \
       /etc/motd \
       /home/live

# Restore standard Arch linux.preset (replaces archiso preset)
cat > /etc/mkinitcpio.d/linux.preset <<'PRESET'
ALL_config="/etc/mkinitcpio.conf"
ALL_kver="/boot/vmlinuz-linux"
PRESETS=('default')
default_image="/boot/initramfs-linux.img"
PRESET

# 2. Restore /boot/vmlinuz-linux (mkarchiso strips /boot from airootfs.sfs)
kver=$(ls -1 /usr/lib/modules | head -n1)
if [[ -n $kver && -f "/usr/lib/modules/$kver/vmlinuz" ]]; then
  cp -a "/usr/lib/modules/$kver/vmlinuz" /boot/vmlinuz-linux
fi

# 3. Detect root filesystem, Btrfs subvol, and LUKS2 backing partition
ROOT_SRC=$(findmnt -no SOURCE / | sed 's/\[.*\]//')
ROOT_FSTYPE=$(findmnt -no FSTYPE /)
ROOT_FS_UUID=$(blkid -s UUID -o value "$ROOT_SRC")
ENCRYPT=0
LUKS_UUID=""

if [[ $ROOT_SRC == /dev/mapper/* ]]; then
  ENCRYPT=1
  pk=$(lsblk -no PKNAME "$ROOT_SRC" | head -n1)
  [[ -n $pk ]] && LUKS_UUID=$(blkid -s UUID -o value "/dev/$pk")
  # Clear /etc/crypttab entries for root so sd-encrypt uses rd.luks.name cleanly without double prompts
  if [[ -f /etc/crypttab ]]; then
    sed -i '/^luks-/d; /^cryptroot /d' /etc/crypttab
  fi
fi

SUBVOL_FLAGS=""
if [[ $ROOT_FSTYPE == btrfs ]]; then
  SUBVOL_FLAGS="rootflags=subvol=@,compress=zstd:1"
fi

if [[ $ENCRYPT == 1 && -n $LUKS_UUID ]]; then
  KCMD="rd.luks.name=${LUKS_UUID}=cryptroot root=UUID=${ROOT_FS_UUID} ${SUBVOL_FLAGS} rw quiet splash"
  MKINIT_HOOKS="base systemd autodetect microcode modconf kms keyboard sd-vconsole plymouth block sd-encrypt filesystems fsck"
else
  KCMD="root=UUID=${ROOT_FS_UUID} ${SUBVOL_FLAGS} rw quiet splash"
  MKINIT_HOOKS="base systemd autodetect microcode modconf kms keyboard sd-vconsole plymouth block filesystems fsck"
fi
KCMD=$(echo "$KCMD" | tr -s ' ')

# 4. Snapper root config (when root is Btrfs)
if [[ $ROOT_FSTYPE == btrfs ]]; then
  umount /.snapshots 2>/dev/null || true
  rmdir /.snapshots 2>/dev/null || true
  snapper --no-dbus -c root create-config /
  btrfs subvolume delete /.snapshots 2>/dev/null || true
  mkdir -p /.snapshots
  mount -a 2>/dev/null || true
  chmod 750 /.snapshots
fi

# 5. Configure Limine + Snapper sync
mkdir -p /boot/EFI/limine /boot/EFI/BOOT /etc/default
cp /usr/share/limine/BOOTX64.EFI /boot/EFI/limine/BOOTX64.EFI
cp /usr/share/limine/BOOTX64.EFI /boot/EFI/BOOT/BOOTX64.EFI
cp "$REPO/arch/limine/limine.conf.tmpl" /boot/limine.conf

cat > /etc/default/limine <<LIMDEF
TARGET_OS_NAME="Starling"
ESP_PATH="/boot"
KERNEL_CMDLINE[default]="$KCMD"
BOOT_ORDER="*, *fallback, Snapshots"
FIND_BOOTLOADERS=yes
LIMDEF

if [[ $ROOT_FSTYPE == btrfs ]]; then
  cat > /etc/limine-snapper-sync.conf <<LSS
TARGET_OS_NAME="Starling"
ESP_PATH="/boot"
SNAPPER_CONFIG_NAME="root"
ROOT_SUBVOLUME_PATH="/@"
ROOT_SNAPSHOTS_PATH="/@snapshots"
RESTORE_METHOD=replace
TERMINAL="foot"
TERMINAL_ARG="-e"
EXCLUDE_SNAPSHOT_ENTRIES="*fallback, Windows*, windows*"
SNAPSHOT_FORMAT_CHOICE=2
LSS
fi

# 6. Install prebuilt Limine hook & Snapper sync packages offline (after configs are in place)
shopt -s nullglob
limine_pkgs=("$REPO"/aur-repo/limine-*.pkg.tar.*)
shopt -u nullglob
if ((${#limine_pkgs[@]})); then
  pacman -U --noconfirm --needed "${limine_pkgs[@]}"
  rm -rf "$REPO/aur-repo"
fi

# 6b. Apply installer compositor selection (niri | hyprland | both)
COMP=$(cat /etc/starling/default-compositor 2>/dev/null || echo "niri")
if [[ $COMP == niri ]]; then
  pacman -Rns --noconfirm hyprland xdg-desktop-portal-hyprland 2>/dev/null || true
fi

# 7. Apply Starling overlay (CLIs, plugins, themes, Plymouth, clean greetd without live autologin, locale-aware DMS defaults)
"$REPO/arch/sync.sh"

# 7. mkinitcpio HOOKS (add sd-btrfs-overlayfs for bootable read-only snapshots)
if [[ $ROOT_FSTYPE == btrfs && -f /usr/lib/initcpio/install/sd-btrfs-overlayfs ]]; then
  MKINIT_HOOKS="${MKINIT_HOOKS/filesystems/filesystems sd-btrfs-overlayfs}"
fi
sed -i "s/^HOOKS=.*/HOOKS=($MKINIT_HOOKS)/" /etc/mkinitcpio.conf

# Remove any archiso-specific mkinitcpio preset overrides if present
if [[ -f /etc/mkinitcpio.d/linux.preset.pacnew ]]; then
  mv /etc/mkinitcpio.d/linux.preset.pacnew /etc/mkinitcpio.d/linux.preset
fi

# 8. Build initramfs + generate Limine boot entries + UEFI entry
if command -v limine-update >/dev/null 2>&1; then
  limine-update
else
  cat >> /boot/limine.conf <<LENTRY

/Starling
    protocol: linux
    kernel_path: boot():/vmlinuz-linux
    module_path: boot():/initramfs-linux.img
    cmdline: $KCMD
LENTRY
  mkinitcpio -P
fi

# 9. Initial Snapper baseline snapshot
if [[ $ROOT_FSTYPE == btrfs ]]; then
  snapper --no-dbus -c root create -d "Initial Starling install" 2>/dev/null || true
fi

# 10. Enable Flathub + core services + libvirt default NAT
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null || true

systemctl enable NetworkManager.service bluetooth.service greetd.service \
  power-profiles-daemon.service fprintd.service iio-sensor-proxy.service \
  libvirtd.socket virtqemud.socket virtnetworkd.socket virtstoraged.socket 2>/dev/null || true

if [[ $ROOT_FSTYPE == btrfs ]]; then
  systemctl enable snapper-timeline.timer snapper-cleanup.timer limine-snapper-sync.service 2>/dev/null || true
fi

mkdir -p /etc/libvirt/qemu/networks/autostart
if [[ -f /etc/libvirt/qemu/networks/default.xml ]]; then
  ln -sf /etc/libvirt/qemu/networks/default.xml /etc/libvirt/qemu/networks/autostart/default.xml
fi

# Ensure pacman ParallelDownloads is set on installed system
sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf

echo "==> Starling Calamares post-install complete!"
