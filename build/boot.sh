#!/usr/bin/env bash
# The boot screen. Its own layer, before our other files: the initramfs is large and only needs
# rebuilding when the base or this folder changes.
set -euxo pipefail
src=/tmp/boot t=/usr/share/plymouth/themes
mkdir "$t/starling"; cp "$t"/spinner/*.png "$t/starling/"; install -m644 "$src/watermark.png" "$t/starling/watermark.png"
# Based on Plymouth's own spinner theme: bird above, spinner (or the disk password box) below, no maker's logo
sed -e '/^Name\[/d' -e 's/^Name=.*/Name=Starling/' -e 's/^Description=.*/Description=The Starling boot screen/' \
  -e "s#^ImageDir=.*#ImageDir=$t/starling#" -e 's/^DialogVerticalAlignment=.*/DialogVerticalAlignment=.75/' -e 's/^VerticalAlignment=.*/VerticalAlignment=.75/' \
  -e 's/^WatermarkVerticalAlignment=.*/WatermarkVerticalAlignment=.4/' -e 's/^Background\(Start\|End\)Color=.*/Background\1Color=0x11131c/' \
  -e 's/^ProgressBarForegroundColor=.*/ProgressBarForegroundColor=0x2fb5a0/' "$t/spinner/spinner.plymouth" > "$t/starling/starling.plymouth"
grep -q '^BackgroundStartColor=0x11131c' "$t/starling/starling.plymouth"; grep -q '^VerticalAlignment=.75' "$t/starling/starling.plymouth"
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
