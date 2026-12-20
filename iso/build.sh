#!/usr/bin/env bash
# Runs inside the live image's build. After Titanoboa's Zirconium example and the setups of Zirconium and Bluefin.
set -euxo pipefail
mkdir -p "$(realpath -m /root)"
dnf -y install --setopt=install_weak_deps=False anaconda-live anaconda-webui slitherer libblockdev-{btrfs,lvm,dm,crypto} \
  dracut-live livesys-scripts grub2-efi-x64-cdboot rsync cage

# Anaconda's package brings its own, empty, version of this file, so ours goes in after it. Without ours, Anaconda
# copies the live USB itself and fails (rsync, status 23)
install -m644 /usr/share/starling-live/installer.ks /usr/share/anaconda/interactive-defaults.ks
grep -q '^bootc --source-imgref=oci:/usr/lib/starling/install/oci' /usr/share/anaconda/interactive-defaults.ks

# What gets installed, so it works without internet
mkdir -p /usr/lib/starling/install; cp -r /payload /usr/lib/starling/install/oci; [[ -s /usr/lib/starling/install/oci/index.json ]]
# Anaconda mounts the target on /mnt/sysroot; with /mnt a symlink (as in bootc images), systemd 262 refuses to label files there
if [[ -L /mnt ]]; then rm /mnt; mkdir -m755 /mnt; fi

# The live session: straight to the desktop, the installer opens by itself
echo 'livesys_session="niri"' > /etc/sysconfig/livesys; chmod 755 /usr/libexec/livesys/sessions.d/livesys-niri /usr/libexec/starling-live-session
systemctl enable livesys.service livesys-late.service var-tmp.mount
systemctl disable uupd.timer flatpak-preinstall.timer bootloader-update.service; systemctl mask systemd-firstboot.service
systemctl --global enable starling-live-installer.service; systemctl --global disable starling-first-run.service
rm -f /etc/localtime; systemd-firstboot --timezone UTC

# Our name and logo in the installer
for d in starling fedora; do mkdir -p "/usr/share/cockpit/branding/$d"; cp /usr/share/cockpit/branding/starling/logo-white.svg "/usr/share/cockpit/branding/$d/logo.svg"; done   # white: the bar behind it is in our colours
cp /usr/share/cockpit/branding/starling/branding.css /usr/share/cockpit/branding/fedora/branding.css
sed -i 's/ANACONDA_PRODUCTVERSION=.*/ANACONDA_PRODUCTVERSION=""/' "$(realpath "$(command -v liveinst)")"
sed -i -e 's/^Name=.*/Name=Install Starling/' -e 's/^Icon=.*/Icon=starling/' /usr/share/applications/liveinst.desktop

# Starting from a USB stick, with Fedora's signed boot files
k=$(basename /usr/lib/modules/*)
DRACUT_NO_XATTR=1 dracut --force --zstd --reproducible --no-hostonly --add "dmsquash-live dmsquash-live-autooverlay" "/usr/lib/modules/$k/initramfs.img" "$k"
lsinitrd "/usr/lib/modules/$k/initramfs.img" > /tmp/list; grep -q dmsquash /tmp/list; grep -q themes/starling/watermark.png /tmp/list; rm /tmp/list
mkdir -p /boot/efi; cp -a /usr/lib/efi/*/*/EFI /boot/efi/; cp /boot/efi/EFI/fedora/grubx64.efi /boot/efi/EFI/BOOT/fbx64.efi
[[ -s /boot/efi/EFI/fedora/gcdx64.efi && -s /boot/efi/EFI/fedora/shimx64.efi ]]
dnf clean all; rm -rf /run/dnf /var/cache/libdnf5 /var/log/dnf* /var/lib/dnf
