#!/usr/bin/env bash
# Install the published Starling onto a USB stick, or an image for one: a normal install that keeps changes and updates itself.
# ERASES THE GIVEN DEVICE. Run as root on a Starling machine:   make-usb.sh /dev/sdX
#   LOGIN=name PASSWORD=...   the account to create        SCALE=1.6   scale for a laptop's built-in screen
#   LOCALE=en_US.UTF-8
#   KEY=file.pub              SSH key for that account; the SSH server stays off until you turn it on
set -euo pipefail
dev=${1:?which device?} login=${LOGIN:-starling} pw=${PASSWORD:?set PASSWORD} img=ghcr.io/thelazurus/starling:latest
[[ $EUID == 0 && -b $dev && $login =~ ^[a-z][a-z0-9_-]*$ ]] || { echo "Needs root, a disk and a simple login name" >&2; exit 1; }
[[ $(lsblk -dno TYPE "$dev") == disk ]] || { echo "$dev isn't a whole disk" >&2; exit 1; }
! lsblk -nro MOUNTPOINTS "$dev" | grep -q . || { echo "$dev is in use" >&2; exit 1; }
if [[ ! ${SETUP_ONLY:-} ]]; then   # SETUP_ONLY=1 redoes just the part below on a stick that is already installed
podman pull -q "$img"      # this system's policy checks the signature
podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t -v /dev:/dev -v /var/lib/containers:/var/lib/containers \
  "$img" bootc install to-disk --generic-image --filesystem btrfs --wipe --enforce-container-sigpolicy --target-imgref "$img" "$dev"
fi
udevadm settle; root=$(lsblk -nrpo NAME,FSTYPE "$dev" | awk '$2=="btrfs"{print $1}')
m=$(mktemp -d); mount "$root" "$m"; trap 'umount -R "$m" && rmdir "$m"' EXIT
d=$(echo "$m"/ostree/deploy/default/deploy/*.0); v=$m/ostree/deploy/default/var; [[ -d $d/etc && -d $v ]]
# Updates must be signed, whatever the installer wrote
sed -i "s#^container-image-reference=.*#container-image-reference=ostree-image-signed:docker://$img#" "$d.origin"; grep -q '^container-image-reference=ostree-image-signed:' "$d.origin"
# The account
chroot "$d" id "$login" >/dev/null 2>&1 || chroot "$d" useradd -M -d "/var/home/$login" -G wheel -s /bin/bash "$login"
chroot "$d" usermod -p "$(openssl passwd -6 -stdin <<<"$pw")" "$login"   # chpasswd needs a running system
h=$v/home/$login; install -d -m755 "$v/home"; cp -rT "$d/etc/skel" "$h"; mkdir -p "$h/.config/niri"
if [[ ${KEY:-} ]]; then
  install -d -m700 "$h/.ssh"; install -m600 "$KEY" "$h/.ssh/authorized_keys"
  printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' > "$d/etc/ssh/sshd_config.d/00-keys-only.conf"
fi
if [[ ${SCALE:-} ]]; then
  o=$(printf 'output "eDP-1" {\n    scale %s\n}\n' "$SCALE"); echo "$o" > "$h/.config/niri/local.kdl"; echo "$o" > "$d/etc/greetd/niri_overrides.kdl"
fi
# Go straight to this account's password: the login screen's user list needs a mouse or touch
g=$v/cache/dms-greeter; install -d -m750 "$g"; install -d "$g/.local/state"; printf '{"lastSuccessfulUser": "%s"}\n' "$login" > "$g/.local/state/memory.json"
chown -R "$(chroot "$d" id -u greeter):$(chroot "$d" id -g greeter)" "$g"
chown -R "$(chroot "$d" id -u "$login"):$(chroot "$d" id -g "$login")" "$h"; chmod 700 "$h"
# Everything the first-start questions ask for is set here; root stays locked, use sudo
chroot "$d" usermod -p '!*' root; ln -sfn /dev/null "$d/etc/systemd/system/systemd-firstboot.service"; echo "LANG=${LOCALE:-en_US.UTF-8}" > "$d/etc/locale.conf"
echo starling-usb > "$d/etc/hostname"; ln -sfn ../usr/share/zoneinfo/"$(timedatectl show -p Timezone --value)" "$d/etc/localtime"
# Fill the stick on the first start. That start also resets every service to its preset, so this needs one.
mkdir -p "$d/etc/starling-grow.d" "$d/etc/systemd/system-preset"; echo "enable starling-grow.service" > "$d/etc/systemd/system-preset/00-starling-usb.preset"; printf '[Partition]\nType=root\n' > "$d/etc/starling-grow.d/root.conf"
cat > "$d/etc/systemd/system/starling-grow.service" <<'U'
[Unit]
Description=Use all of this USB stick
DefaultDependencies=no
After=var.mount systemd-udevd.service
Before=local-fs.target flatpak-preinstall.service
ConditionPathExists=!/var/lib/starling-grown
[Service]
Type=oneshot
ExecStart=/bin/sh -c 'p=$(findmnt -nvo SOURCE /var) && systemd-repart --dry-run=no --definitions=/etc/starling-grow.d "/dev/$(lsblk -ndo PKNAME "$p")"'
ExecStart=/usr/lib/systemd/systemd-growfs /var
ExecStart=/usr/bin/touch /var/lib/starling-grown
[Install]
WantedBy=local-fs.target
U
rm -f "$d/etc/systemd/system/local-fs.target.wants/starling-grow.service"
mount --bind "$v" "$d/var"; setfiles -F -r "$d" "$d/etc/selinux/targeted/contexts/files/file_contexts" "$d/etc" "$d/var/home" "$d/var/cache/dms-greeter"; umount "$d/var"
echo "Done: $dev, log in as $login"; df -h "$m" | tail -1
