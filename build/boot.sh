#!/usr/bin/env bash
# The boot screen. Its own layer, before our other files: the initramfs is large and only needs
# rebuilding when the base or this folder changes.
set -euxo pipefail
src=/tmp/boot t=/usr/share/plymouth/themes
mkdir "$t/starling"; cp "$t"/spinner/*.png "$t/starling/"; install -m644 "$src/watermark.png" "$t/starling/watermark.png"
# Fedora's own theme: the computer maker's logo (from the firmware, BGRT), a spinner, and our small logo at the bottom.
# Without a maker's logo it is just the spinner and ours. The disk password box clears the maker's logo.
sed -e '/^Name\[/d' -e 's/^Name=.*/Name=Starling/' -e 's/^Description=.*/Description=The maker'"'"'s logo, a spinner and Starling/' \
  -e "s#^ImageDir=.*#ImageDir=$t/starling#" "$t/bgrt/bgrt.plymouth" > "$t/starling/starling.plymouth"
grep -q "^ImageDir=$t/starling$" "$t/starling/starling.plymouth"; [[ $(grep -c '^UseFirmwareBackground=true' "$t/starling/starling.plymouth") -ge 3 ]]
sed -i 's/^Theme=.*/Theme=starling/' /usr/share/plymouth/plymouthd.defaults
[[ $(plymouth-set-default-theme) == starling ]]
install -m644 "$src/watermark.png" "$t/spinner/watermark.png"
# Logos other programs look up by Fedora's names
for f in fedora-logo.png fedora-logo-small.png system-logo-white.png; do install -m644 "$src/logo-small.png" "/usr/share/pixmaps/$f"; done
install -m644 "$src/logo.svg" /usr/share/pixmaps/fedora-logo-sprite.svg

k=$(basename /usr/lib/modules/*); i=/usr/lib/modules/$k/initramfs.img
lsinitrd -m "$i" | grep -vE '^(Image|Version|Arguments|=)' | sort > /tmp/before
install -d -m700 /var/roothome   # /root points here; the emergency shell wants it
dracut --force "$i" --kver "$k"     # the base's own command; its settings are in /usr/lib/dracut
chmod 600 "$i"
lsinitrd -m "$i" | grep -vE '^(Image|Version|Arguments|=)' | sort > /tmp/after
diff /tmp/before /tmp/after         # same boot modules as the base, or stop
lsinitrd "$i" > /tmp/list; grep -q 'themes/starling/watermark.png' /tmp/list; grep -q 'themes/starling/starling.plymouth' /tmp/list
rmdir /var/roothome; rm -f /tmp/before /tmp/after /tmp/list; rm -rf /var/tmp/dracut* /var/log/dracut.log
