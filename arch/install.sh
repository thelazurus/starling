#!/usr/bin/env bash
# arch/install.sh — Starling Arch Linux installer (Btrfs + Snapper + Limine + optional LUKS2).
# Runs from the Arch live ISO (interactive by default; set STARLING_UNATTENDED=1 + vars for CI/VM tests).
set -euo pipefail

if [[ $(id -u) -ne 0 ]]; then
  echo "Run as root from the Arch live environment." >&2
  exit 1
fi
[[ -d /sys/firmware/efi ]] || { echo "UEFI boot is required." >&2; exit 1; }

REPO=$(realpath "$(dirname "$0")/..")
UNATTENDED=${STARLING_UNATTENDED:-0}

ask() {
  local prompt=$1 default=${2:-} val
  if [[ -n $default ]]; then
    read -rp "$prompt [$default]: " val </dev/tty
    echo "${val:-$default}"
  else
    read -rp "$prompt: " val </dev/tty
    echo "$val"
  fi
}
ask_secret() {
  local prompt=$1 p1 p2
  while :; do
    read -rsp "$prompt: " p1 </dev/tty; echo >&2
    read -rsp "Confirm $prompt: " p2 </dev/tty; echo >&2
    [[ -n $p1 && $p1 == "$p2" ]] && { printf '%s' "$p1"; return; }
    echo "Did not match or empty; try again." >&2
  done
}

if [[ $UNATTENDED == 1 ]]; then
  DISK=${STARLING_DISK:?STARLING_DISK required}
  HOSTNAME=${STARLING_HOSTNAME:-starling}
  TIMEZONE=${STARLING_TZ:-UTC}
  USERNAME=${STARLING_USER:?STARLING_USER required}
  USERPASS=${STARLING_PASS:?STARLING_PASS required}
  ENCRYPT=${STARLING_ENCRYPT:-1}
  LUKSPASS=${STARLING_LUKS_PASS:-}
  INSTALL_AUR=${STARLING_INSTALL_AUR:-1}
  ENABLE_SSH=${STARLING_ENABLE_SSH:-0}
  COMPOSITOR=${STARLING_COMPOSITOR:-niri}
  EXTRA_PKGS=${STARLING_EXTRA_PKGS:-}
else
  clear || true
  cat <<'BANNER'
========================================
  Starling (Arch Linux) Installer
  Btrfs + Snapper + Limine + DMS
========================================
BANNER
  echo "Available disks:"
  lsblk -d -o NAME,SIZE,MODEL,TRAN | grep -v '^loop'
  echo
  DISK=$(ask "Target disk (e.g. /dev/nvme0n1 or /dev/sda)")
  [[ -b $DISK ]] || { echo "Not a block device: $DISK" >&2; exit 1; }
  HOSTNAME=$(ask "Hostname" "starling")
  TIMEZONE=$(ask "Timezone (e.g. America/New_York, Europe/London, UTC)" "UTC")
  USERNAME=$(ask "Username")
  [[ -n $USERNAME ]] || { echo "Username is required." >&2; exit 1; }
  USERPASS=$(ask_secret "Password for $USERNAME")
  COMPOSITOR=$(ask "Desktop compositor (niri / hyprland / both)" "niri")
  case $COMPOSITOR in
    niri|hyprland|both) ;;
    *) echo "Invalid compositor: $COMPOSITOR (choose niri, hyprland, or both)" >&2; exit 1 ;;
  esac
  read -rp "Encrypt disk with LUKS2? [Y/n] " enc </dev/tty
  if [[ -z $enc || $enc == [yY]* ]]; then
    ENCRYPT=1
    LUKSPASS=$(ask_secret "Disk encryption passphrase")
  else
    ENCRYPT=0
    LUKSPASS=""
  fi
  INSTALL_AUR=1
  ENABLE_SSH=${STARLING_ENABLE_SSH:-0}
  EXTRA_PKGS=${STARLING_EXTRA_PKGS:-}
  echo
  echo "WARNING: ALL DATA ON $DISK WILL BE ERASED!"
  echo "  Disk:       $DISK (encrypt=$ENCRYPT)"
  echo "  Host:       $HOSTNAME ($TIMEZONE)"
  echo "  User:       $USERNAME (sudo/wheel)"
  echo "  Compositor: $COMPOSITOR"
  read -rp "Type YES to erase $DISK and install Starling: " confirm </dev/tty
  [[ $confirm == YES ]] || { echo "Aborted."; exit 1; }
fi

# Partition naming (nvme0n1p1 vs sda1)
part() {
  if [[ $DISK =~ (nvme|mmcblk|loop) ]]; then echo "${DISK}p$1"; else echo "${DISK}$1"; fi
}
EFI_PART=$(part 1)
ROOT_PART=$(part 2)

echo "==> Partitioning $DISK (GPT: 2 GiB EFI /boot + Btrfs root)..."
umount -R /mnt 2>/dev/null || true
cryptsetup close cryptroot 2>/dev/null || true
wipefs -af "$DISK"
sgdisk --zap-all "$DISK"
sgdisk -n 1:0:+2G -t 1:ef00 -c 1:"EFI" "$DISK"
sgdisk -n 2:0:0   -t 2:8300 -c 2:"STARLING" "$DISK"
partprobe "$DISK"; udevadm settle

mkfs.fat -F 32 -n EFI "$EFI_PART"

if [[ $ENCRYPT == 1 ]]; then
  echo "==> Formatting LUKS2 container on $ROOT_PART..."
  printf '%s' "$LUKSPASS" | cryptsetup luksFormat --type luks2 --batch-mode --key-file - "$ROOT_PART"
  printf '%s' "$LUKSPASS" | cryptsetup open --key-file - "$ROOT_PART" cryptroot
  BTRFS_DEV=/dev/mapper/cryptroot
else
  BTRFS_DEV=$ROOT_PART
fi

echo "==> Creating Btrfs filesystem and subvolumes..."
mkfs.btrfs -f -L starling "$BTRFS_DEV"
mount "$BTRFS_DEV" /mnt
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home
btrfs subvolume create /mnt/@log
btrfs subvolume create /mnt/@pkg
btrfs subvolume create /mnt/@snapshots
umount /mnt

BTRFS_OPTS="noatime,compress=zstd:1,space_cache=v2"
mount -o "$BTRFS_OPTS,subvol=@" "$BTRFS_DEV" /mnt
mkdir -p /mnt/{boot,home,var/log,var/cache/pacman/pkg,.snapshots}
mount -o "$BTRFS_OPTS,subvol=@home" "$BTRFS_DEV" /mnt/home
mount -o "$BTRFS_OPTS,subvol=@log" "$BTRFS_DEV" /mnt/var/log
mount -o "$BTRFS_OPTS,subvol=@pkg" "$BTRFS_DEV" /mnt/var/cache/pacman/pkg
mount -o "$BTRFS_OPTS,subvol=@snapshots" "$BTRFS_DEV" /mnt/.snapshots
mount -o umask=0077 "$EFI_PART" /mnt/boot

echo "==> Installing Arch base + Starling packages via pacstrap..."
sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
if [[ $COMPOSITOR == niri ]]; then
  mapfile -t PKGS < <(grep -vE '^\s*(#|$)|^(hyprland|xdg-desktop-portal-hyprland)$' "$REPO/arch/packages.txt")
else
  mapfile -t PKGS < <(grep -vE '^\s*(#|$)' "$REPO/arch/packages.txt")
fi
if [[ -n $EXTRA_PKGS ]]; then
  # shellcheck disable=SC2206
  PKGS+=($EXTRA_PKGS)
fi
pacstrap -K /mnt "${PKGS[@]}"
sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 10/' /mnt/etc/pacman.conf

genfstab -U /mnt > /mnt/etc/fstab

# Copy Starling repo into installed system so `starling update` works out of the box
mkdir -p /mnt/usr/share/starling/repo
cp -a "$REPO/." /mnt/usr/share/starling/repo/

ROOT_UUID=$(blkid -s UUID -o value "$ROOT_PART")
BTRFS_UUID=$(blkid -s UUID -o value "$BTRFS_DEV")

if [[ $ENCRYPT == 1 ]]; then
  KCMD="rd.luks.name=${ROOT_UUID}=cryptroot root=UUID=${BTRFS_UUID} rootflags=subvol=@,compress=zstd:1 rw quiet splash"
  MKINIT_HOOKS="base systemd autodetect microcode modconf kms keyboard sd-vconsole plymouth block sd-encrypt filesystems fsck"
else
  KCMD="root=UUID=${BTRFS_UUID} rootflags=subvol=@,compress=zstd:1 rw quiet splash"
  MKINIT_HOOKS="base systemd autodetect microcode modconf kms keyboard sd-vconsole plymouth block filesystems fsck"
fi

echo "==> Configuring installed system in arch-chroot..."
arch-chroot /mnt env \
  HOSTNAME="$HOSTNAME" TIMEZONE="$TIMEZONE" USERNAME="$USERNAME" \
  KCMD="$KCMD" MKINIT_HOOKS="$MKINIT_HOOKS" EFI_PART="$EFI_PART" DISK="$DISK" \
  INSTALL_AUR="$INSTALL_AUR" ENABLE_SSH="$ENABLE_SSH" COMPOSITOR="$COMPOSITOR" \
  bash -s <<'CHROOT'
set -euo pipefail

ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
hwclock --systohc || true
sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
printf 'LANG=en_US.UTF-8\n' > /etc/locale.conf
printf 'KEYMAP=us\n' > /etc/vconsole.conf
printf '%s\n' "$HOSTNAME" > /etc/hostname

# Admin user (wheel + libvirt for passwordless VM management)
useradd -m -G wheel,libvirt -s /bin/bash "$USERNAME"
printf '%%wheel ALL=(ALL:ALL) ALL\n' > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel

# Enable Flathub remote for optional Flatpak apps
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null || true

# Snapper root config (works offline via --no-dbus)
umount /.snapshots 2>/dev/null || true
rmdir /.snapshots 2>/dev/null || true
snapper --no-dbus -c root create-config /
btrfs subvolume delete /.snapshots 2>/dev/null || true
mkdir -p /.snapshots
mount -a || true
chmod 750 /.snapshots

# Pre-configure Limine + Snapper sync BEFORE installing limine-mkinitcpio-hook
mkdir -p /boot/EFI/limine /boot/EFI/BOOT /etc/default
cp /usr/share/limine/BOOTX64.EFI /boot/EFI/limine/BOOTX64.EFI
cp /usr/share/limine/BOOTX64.EFI /boot/EFI/BOOT/BOOTX64.EFI
cp /usr/share/starling/repo/arch/limine/limine.conf.tmpl /boot/limine.conf

cat > /etc/default/limine <<LIMDEF
TARGET_OS_NAME="Starling"
ESP_PATH="/boot"
KERNEL_CMDLINE[default]="$KCMD"
BOOT_ORDER="*, *fallback, Snapshots"
FIND_BOOTLOADERS=no
LIMDEF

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

# Optional AUR packages: use prebuilt ISO packages if present (instant), else build via yay
if [[ $INSTALL_AUR == 1 ]]; then
  shopt -s nullglob
  prebuilt=(/usr/share/starling/repo/aur-repo/*.pkg.tar.*)
  shopt -u nullglob
  if ((${#prebuilt[@]})); then
    echo "==> Installing prebuilt AUR packages (${#prebuilt[@]})..."
    pacman -U --noconfirm --needed "${prebuilt[@]}"
    rm -rf /usr/share/starling/repo/aur-repo
  else
    printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$USERNAME" > /etc/sudoers.d/99-starling-install-tmp
    chmod 440 /etc/sudoers.d/99-starling-install-tmp
    su - "$USERNAME" -c '
      set -euo pipefail
      w=$(mktemp -d); trap "rm -rf $w" EXIT
      git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$w/yay-bin"
      (cd "$w/yay-bin" && makepkg -si --noconfirm)
      mapfile -t aur < <(grep -vE "^\s*(#|$)|^yay-bin$" /usr/share/starling/repo/arch/aur-packages.txt)
      if ((${#aur[@]})); then
        yay -S --noconfirm --needed --answerclean None --answerdiff None "${aur[@]}"
      fi
    '
    rm -f /etc/sudoers.d/99-starling-install-tmp
  fi
fi

# Record compositor choice before sync.sh configures greetd/greeter defaults
install -d /etc/starling
printf '%s\n' "$COMPOSITOR" > /etc/starling/default-compositor

# Apply Starling overlay, plugins, themes, agents, Elsewhen, Plymouth, greetd, /etc/os-release, user defaults
/usr/share/starling/repo/arch/sync.sh

# mkinitcpio (systemd + plymouth + optional sd-encrypt + sd-btrfs-overlayfs for snapshot boots)
if [[ -f /usr/lib/initcpio/install/sd-btrfs-overlayfs ]]; then
  MKINIT_HOOKS="${MKINIT_HOOKS/filesystems/filesystems sd-btrfs-overlayfs}"
fi
sed -i "s/^HOOKS=.*/HOOKS=($MKINIT_HOOKS)/" /etc/mkinitcpio.conf

# Rebuild initramfs with Plymouth + Starling theme and populate Limine boot entries
if command -v limine-update >/dev/null 2>&1; then
  limine-update
else
  efibootmgr --create --disk "$DISK" --part 1 --label "Starling" --loader '\EFI\limine\BOOTX64.EFI' --unicode 2>/dev/null || true
  cat >> /boot/limine.conf <<LENTRY

/Starling
    protocol: linux
    kernel_path: boot():/vmlinuz-linux
    module_path: boot():/initramfs-linux.img
    cmdline: $KCMD
LENTRY
  mkinitcpio -P
fi

# Initial baseline snapshot
snapper --no-dbus -c root create -d "Initial Starling install" 2>/dev/null || true

# Enable core services
systemctl enable NetworkManager.service bluetooth.service greetd.service \
  power-profiles-daemon.service fprintd.service iio-sensor-proxy.service \
  libvirtd.socket virtqemud.socket virtnetworkd.socket virtstoraged.socket \
  snapper-timeline.timer snapper-cleanup.timer 2>/dev/null || true
systemctl enable limine-snapper-sync.service 2>/dev/null || true
if [[ $ENABLE_SSH == 1 ]]; then
  systemctl enable sshd.service 2>/dev/null || true
fi
if systemctl list-unit-files qemu-guest-agent.service >/dev/null 2>&1; then
  systemctl enable qemu-guest-agent.service 2>/dev/null || true
fi

# Enable libvirt default NAT network autostart
mkdir -p /etc/libvirt/qemu/networks/autostart
if [[ -f /etc/libvirt/qemu/networks/default.xml ]]; then
  ln -sf /etc/libvirt/qemu/networks/default.xml /etc/libvirt/qemu/networks/autostart/default.xml
fi
CHROOT

# Set user password cleanly without putting it in environment variables
printf '%s:%s\n' "$USERNAME" "$USERPASS" | arch-chroot /mnt chpasswd

sync
echo
echo "========================================"
echo "  Starling (Arch) installed cleanly!"
echo "  Remove the USB and reboot."
echo "========================================"
