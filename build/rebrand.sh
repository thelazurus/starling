#!/usr/bin/env bash
# Renames the base's branding, folders and tools to Starling. What stays on purpose: licences and
# credits, the base's signing key and its policy (they verify the base image), and dictionaries.
set -euxo pipefail
shopt -s nullglob
base=/usr/share/starling/base
keep='^(/usr/share/(containers|pki|hunspell|dict|doc|licenses)/|/usr/share/starling/licenses/|/usr/share/starling/base/zdots/LICENSE$)'
scan() { grep -rIil --exclude-dir=locale --exclude-dir=sysimage --exclude-dir=ostree --exclude-dir=modules --exclude-dir=firmware zirconium /usr/bin /usr/lib /usr/libexec /usr/share /etc 2>/dev/null | grep -vE "$keep" || true; }

mv /usr/share/zirconium "$base"
rm -f "$base/zdots/.git" "$base/legally-distinct.txt" "$base/glorp.txt" /usr/bin/glorpfetch /usr/share/pixmaps/zirconium.svg
rm -f /etc/profile.d/zfunny.sh /usr/share/factory/etc/profile.d/zfunny.sh
sed -i '/zfunny/d' /usr/lib/tmpfiles.d/99-zirconium-factory.conf
mv "$base/zirconium.txt" /tmp/old-logo && rm /tmp/old-logo

# Text: folders first, then the name itself
mapfile -t files < <(scan)
sed -i --follow-symlinks -e 's#/usr/share/zirconium#/usr/share/starling/base#g' -e 's/ZIRCONIUM/STARLING/g' \
  -e 's/Zirconium/Starling/g' -e 's/zirconium/starling/g' "${files[@]}"

# File names, then any symlink that pointed at an old name
find /usr /etc -xdev -depth -iname '*zirconium*' 2>/dev/null | grep -vE "$keep" | while read -r f; do
  n=$(basename "$f"); mv "$f" "$(dirname "$f")/${n//zirconium/starling-base}"; done
sed -i 's#profile.d/starling-#profile.d/starling-base-#g' /usr/lib/tmpfiles.d/99-starling-base-factory*.conf
sed -i 's#system/niri/starling.kdl#system/niri/starling-base.kdl#' "$base/zdots/dot_config/niri/config.kdl"
find /usr /etc -xdev -type l -lname '*zirconium*' | while read -r l; do
  t=$(readlink "$l"); t=${t//\/usr\/share\/zirconium/$base}; ln -sfn "${t//zirconium/starling-base}" "$l"; done

# Tools: zjust -> starling-tools, zfetch -> starling-fetch, zmotd -> starling-motd (ours, in system/)
rm -f /usr/bin/zmotd /usr/bin/zfetch /usr/share/{bash-completion/completions/zjust,zsh/site-functions/_zjust,fish/vendor_completions.d/zjust.fish}
mv /usr/bin/zjust /usr/bin/starling-tools
for x in 'zjust:starling-tools' 'zfetch:starling-fetch' 'zmotd:starling-motd'; do
  grep -rlIw "${x%%:*}" /usr/bin /usr/lib/systemd /usr/lib/tmpfiles.d /usr/share/starling /usr/share/factory /usr/share/fish/vendor_conf.d /etc/profile.d 2>/dev/null \
    | xargs -r sed -i --follow-symlinks "s/\b${x%%:*}\b/${x##*:}/g" || true
done
find /usr/share/factory/etc/profile.d /etc/profile.d /usr/share/fish/vendor_conf.d \( -name 'zfetch.*' -o -name 'zmotd.*' \) | while read -r f; do
  n=$(basename "$f"); mv "$f" "$(dirname "$f")/starling-${n#z}"; done
find /etc/profile.d -type l | while read -r l; do t=$(readlink "$l")
  case $t in */zfetch.sh|*/zmotd.sh) ln -sfn "$(dirname "$t")/starling-$(basename "$t" | cut -c2-)" "$l" ;; esac; done

# Who am I
. /usr/lib/os-release
cat > /usr/lib/os-release <<O
NAME="Starling"
ID="starling"
ID_LIKE="fedora"
PRETTY_NAME="Starling"
FANCY_NAME="\033[0;38:2:47:181:160;1;49m★\033[0;38:2:47:181:160;49m Starling \033[0m"
VERSION="$VERSION_ID"
VERSION_ID="$VERSION_ID"
ANSI_COLOR="38:2:47:181:160;1;49"
ANSI_COLOR_REVERSE="48;2;47;181;160;1;30"
LOGO="starling"
DEFAULT_HOSTNAME="starling"
IMAGE_ID="Starling"
O
printf '\\e[38:2:47:181:160;1m★ Starling\\e[0m  kernel \\r on \\m (\\l)\n\n' > /usr/lib/issue
cp /usr/share/icons/hicolor/scalable/apps/starling.svg /usr/share/pixmaps/starling.svg

# Checks: nothing unexpected left, and nothing points nowhere
left=$(scan; find /usr /etc -xdev -iname '*zirconium*' 2>/dev/null | grep -vE "$keep" || true; find /usr /etc -xdev -type l -lname '*zirconium*' 2>/dev/null)
[[ -z $left ]] || { echo "STILL MENTIONED IN: $left"; exit 1; }
! grep -rnwE 'zjust|zfetch|zmotd' /usr/bin /usr/lib/systemd /usr/lib/tmpfiles.d /usr/share/starling /usr/share/factory 2>/dev/null
broken=$(find /etc/profile.d /usr/share/starling -xtype l); [[ -z $broken ]] || { echo "BROKEN LINKS: $broken"; exit 1; }
grep -ohE '/usr/share/(starling|factory)/[^ ]+' /usr/lib/tmpfiles.d/*starling*.conf /usr/lib/tmpfiles.d/99-dms-greeter.conf | sort -u | while read -r p; do test -e "$p" || { echo "MISSING $p"; exit 1; }; done
for p in $(grep -hE '^L' /usr/lib/tmpfiles.d/99-starling-base-factory*.conf | awk 'NF==2{print "/usr/share/factory"$2}'); do test -e "$p" || { echo "MISSING $p"; exit 1; }; done
just -f "$base/just/00-start.just" --list >/dev/null
