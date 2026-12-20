#!/usr/bin/env bash
# Runs inside the image build. Any failure stops the build, so a bad image never ships.
set -euxo pipefail
chmod 755 /usr/libexec/starling-run /usr/libexec/starling-brave-origin /usr/libexec/starling-crash-watch /usr/libexec/starling-desktop /usr/bin/starling /usr/bin/starling-motd /usr/bin/starling-fetch /usr/bin/starling-reminder /usr/bin/starling-capture-screenrecording /usr/bin/starling-cluster-state

# Dictation: upstream binary, checked against the release checksums
work=$(mktemp -d); cd "$work"
u=https://github.com/peteonrails/voxtype/releases/download/v${VOXTYPE_VERSION}
f=voxtype-${VOXTYPE_VERSION}-linux-x86_64-avx2
# build/cache/ may hold copies (not in git); either way the checksum decides
for x in "$f" SHA256SUMS.txt; do
  if [[ -f /tmp/build/cache/$x ]]; then cp "/tmp/build/cache/$x" .
  else curl -fsSL --retry 5 --speed-limit 50000 --speed-time 20 -O "$u/$x"; fi
done
grep -E " \*?${f}\$" SHA256SUMS.txt | sha256sum -c -
install -m755 "$f" /usr/bin/voxtype

# The agents panel and its commands, converted from Omarchy's (MIT); port.py checks the result
python3 /tmp/build/agents/port.py /tmp/vendor/omarchy /tmp/build/agents /usr/share/starling/agents
for f in /usr/share/starling/agents/bin/*; do case $(head -n1 "$f") in *bash*) bash -n "$f" ;; *python*) python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read())' "$f" ;; esac; done
install -m644 -t /usr/share/icons/hicolor/256x256/apps /usr/share/starling/agents/icons/*.png
rm -rf /usr/share/starling/agents/icons
export HOME="$work/home"; mkdir -p "$HOME"   # these checks write state
/usr/libexec/starling-run starling-models list --json | jq -e . >/dev/null
for a in claude codex opencode local; do /usr/libexec/starling-run "starling-agent-usage-$a" | jq -e . >/dev/null; done
export HOME=/root

# Lock screen: Zirconium puts the clock just above the middle, where short screens push the
# date into the password box. Hang it from the top instead.
state=/usr/share/zirconium/zdots/private_dot_local/state/DankMaterialShell/session.json
jq '.desktopWidgetInstancePositions.lock_clock._synced = {x:0,y:0.12,anchorX:"center",anchorY:"start"} | .dockPins={dock:["org.mozilla.firefox","org.gnome.Nautilus","foot","org.gnome.TextEditor","io.github.kolunmi.Bazaar"]}' "$state" > "$work/session.json"
jq -e '.desktopWidgetInstancePositions.lock_clock._synced.anchorY == "start"' "$work/session.json"
install -m644 "$work/session.json" "$state"

bash /tmp/build/rebrand.sh

# Themes, and the terminal colours that go with them (Dux makes up its own otherwise)
install -m644 /tmp/build/themes.py /usr/share/starling/themes.py
python3 /usr/share/starling/themes.py /usr/share/starling/palettes /usr/share/starling/themes
zd=/usr/share/starling/base/zdots/dot_config
mkdir -p "$zd/starling"
cp /usr/share/starling/themes/starling/foot.ini "$zd/starling/foot-colors.ini"
echo starling > "$zd/starling/theme"
sed -i '\#^include=.*/foot/dank-colors.ini$#a include={{.chezmoi.homeDir}}/.config/starling/foot-colors.ini' "$zd/foot/foot.ini.tmpl"
grep -c '^include=' "$zd/foot/foot.ini.tmpl" | grep -qx 2

# Upstream bug (bootc #2622): when /boot is on the root partition, systemd's idle automount drops it and
# a staged update is silently lost at shutdown. Drop this once ostree #3690 is in the base.
ln -s /dev/null /usr/lib/systemd/system/boot.automount

# The default apps download in the background: as part of the boot, a slow Flathub kept it "starting" for 40 minutes
systemctl disable flatpak-preinstall.service; systemctl enable flatpak-preinstall.timer

systemctl --global enable starling-voxtype.service starling-crash-watch.service starling-skills.service starling-first-run.service
gtk-update-icon-cache -f /usr/share/icons/hicolor || true

# Starling plugins: on by default, chromeless bar with clock pinned to true center (odd centerWidgets count), and Super+Space menu
zd=/usr/share/starling/base/zdots/dot_config
sed -i '/Mod+Space hotkey-overlay-title="Application Launcher"/,/^    }/d' "$zd/niri/dms/binds.kdl"; ! grep -q 'Mod+Space' "$zd/niri/dms/binds.kdl"
jq -n '{starling:{enabled:true},starlingIndicators:{enabled:true},starlingSpacer:{enabled:true},elsewhen:{enabled:true}}' > "$zd/DankMaterialShell/plugin_settings.json"
# New accounts shouldn't get Dux's "What's New" modal behind our first-run browser picker
dms_mm=$(rpm -q dms --qf '%{version}' | grep -oE '^[0-9]+\.[0-9]+')
printf '%s\n' "$dms_mm" > "$zd/DankMaterialShell/dot_changelog-$dms_mm"
printf '1\n' > "$zd/DankMaterialShell/dot_firstlaunch"
jq '
  .currentThemeCategory = "custom" |
  .customThemeFile = "/usr/share/starling/themes/starling/theme.json" |
  .currentThemeName = "custom" |
  .weatherEnabled = true | .useAutoLocation = true |
  .barConfigs[0].noBackground = true |
  .barConfigs[0].centerWidgets |= [
    (.[] | select((type=="object" and .id=="music") or .=="music")),
    {id:"starlingIndicators",pluginId:"starlingIndicators",enabled:true,background:false},
    (.[] | select((type=="object" and .id=="clock") or .=="clock")),
    {id:"weather",enabled:true},
    {id:"starlingSpacer",pluginId:"starlingSpacer",enabled:true,background:false}
  ] |
  .barConfigs[0].rightWidgets |= ([{id:"starling",enabled:true},{id:"elsewhen",pluginId:"elsewhen",enabled:true}] + .) |
  .dockConfigs[0] |= (.enabled=true | .smartAutoHide=true | .launcherEnabled=true | .launcherLogoMode="os" | .spacing=8 | .itemSpacing=8 | .margin=8)
' "$zd/DankMaterialShell/settings.json" > "$work/settings.json"
jq -e '.currentThemeCategory=="custom" and .currentThemeName=="custom" and .customThemeFile=="/usr/share/starling/themes/starling/theme.json" and .weatherEnabled and .useAutoLocation and .barConfigs[0].noBackground and (.barConfigs[0].centerWidgets|map(.id)==["music","starlingIndicators","clock","weather","starlingSpacer"]) and .barConfigs[0].rightWidgets[0].id=="starling" and .barConfigs[0].rightWidgets[1].id=="elsewhen" and .dockConfigs[0].enabled' "$work/settings.json"
install -m644 "$work/settings.json" "$zd/DankMaterialShell/settings.json"

# One typeface for the bar, menus and terminal, like Omarchy; apps keep their normal font
font="JetBrainsMono Nerd Font"
jq --arg f "$font" '.fontFamily=$f | .monoFontFamily=$f' "$zd/DankMaterialShell/settings.json" > "$work/settings.json"; install -m644 "$work/settings.json" "$zd/DankMaterialShell/settings.json"
sed -i "s/Maple Mono NF:size=14/$font:size=11/" "$zd/foot/foot.ini.tmpl"; [[ $(grep -c "$font:size=11" "$zd/foot/foot.ini.tmpl") = 4 ]]
glib-compile-schemas --strict /usr/share/glib-2.0/schemas
fc-cache -s >/dev/null; [[ $(fc-match -f '%{family}' monospace) == *"$font"* ]]

# Updates: once there is a signing key, accept only images signed with it
if [[ -s /tmp/build/keys/starling.pub ]]; then
  repo=ghcr.io/thelazurus/starling policy=/usr/share/containers/policy.json
  install -m644 /tmp/build/keys/starling.pub /usr/share/pki/containers/starling.pub
  printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "$repo" > /usr/share/containers/registries.d/starling.yaml
  jq --arg r "$repo" '.transports.docker[$r]=[{type:"sigstoreSigned",keyPath:"/usr/share/pki/containers/starling.pub",signedIdentity:{type:"matchRepository"}}]' "$policy" > "$work/policy.json"
  install -m644 "$work/policy.json" "$policy"
fi

# Checks
jq -e 'def ok: (.label|type=="string") and ((.items|type=="array") or .apps or .cmd or .term) and ((.items//[])|all(ok)); all(ok)' /usr/share/starling/menu.json
bash -n /usr/bin/starling; bash -n /usr/bin/starling-reminder; bash -n /usr/bin/starling-capture-screenrecording; bash -n /usr/bin/starling-cluster-state; bash -n /usr/libexec/starling-brave-origin; bash -n /usr/libexec/starling-crash-watch; python3 -c "import ast;ast.parse(open('/usr/libexec/starling-desktop').read())"
for p in /etc/xdg/quickshell/dms-plugins/*/plugin.json; do jq -e . "$p" >/dev/null; done
niri validate -c /usr/share/starling/niri/agent-desktop.kdl
command -v dbus-run-session
[[ $(readlink -f /usr/lib/systemd/system/dbus.service /etc/systemd/system/dbus.service 2>/dev/null) == *dbus-broker* ]]  # still the system bus
for d in /usr/share/starling/themes/*/; do printf '[main]\ninclude=%sfoot.ini\n' "$d" > "$work/foot.ini"; foot --check-config -c "$work/foot.ini"; done
/usr/bin/voxtype --version
niri validate -c /usr/share/starling/base/zdots/system/niri/starling-base.kdl
cd /; dnf clean all; rm -rf "$work" /run/dnf /var/cache/* /var/log/dnf* /var/lib/dnf
