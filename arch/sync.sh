#!/usr/bin/env bash
# arch/sync.sh — idempotent Starling overlay + config sync for Arch Linux.
# Used both during initial install (arch/install.sh) and on `starling update`.
set -euo pipefail

if [[ $(id -u) -ne 0 ]]; then
  echo "Run as root (sudo $0)" >&2
  exit 1
fi

REPO=$(realpath "$(dirname "$0")/..")
SHARE=/usr/share/starling

echo "==> Syncing Starling CLIs, plugins, themes, and assets from $REPO"

# 1. CLIs & libexec helpers
install -d /usr/bin /usr/libexec
for f in "$REPO"/system/usr/bin/* "$REPO"/arch/bin/*; do
  [[ -f $f ]] && install -m755 "$f" "/usr/bin/$(basename "$f")"
done
for f in "$REPO"/system/usr/libexec/*; do
  [[ -f $f ]] && install -m755 "$f" "/usr/libexec/$(basename "$f")"
done

# 2. DMS plugins (/etc/xdg/quickshell/dms-plugins/)
install -d /etc/xdg/quickshell/dms-plugins
cp -a "$REPO"/system/etc/xdg/quickshell/dms-plugins/. /etc/xdg/quickshell/dms-plugins/
for p in /etc/xdg/quickshell/dms-plugins/*/plugin.json; do
  jq -e . "$p" >/dev/null
done

# 3. Shared Starling assets, niri/hypr configs, menu, skills, licenses, icons
install -d "$SHARE/palettes" "$SHARE/niri" "$SHARE/hypr" "$SHARE/skills" "$SHARE/licenses" "$SHARE/keys"
cp -a "$REPO"/system/usr/share/starling/. "$SHARE/"
cp -a "$REPO"/themes/. "$SHARE/palettes/"
install -m644 "$REPO/arch/niri/base.kdl" "$SHARE/niri/base.kdl"
install -m644 "$REPO/arch/hypr/base.lua" "$SHARE/hypr/base.lua"
install -m644 "$REPO/build/themes.py" "$SHARE/themes.py"
python3 "$SHARE/themes.py" "$SHARE/palettes" "$SHARE/themes"

if [[ -d "$REPO/system/usr/share/icons" ]]; then
  cp -a "$REPO/system/usr/share/icons/." /usr/share/icons/
fi
if [[ -f "$REPO/build/boot/logo.svg" ]]; then
  install -Dm644 "$REPO/build/boot/logo.svg" /usr/share/icons/hicolor/scalable/apps/starling.svg
  install -Dm644 "$REPO/build/boot/logo.svg" /usr/share/pixmaps/starling.svg
fi

# 4. Port Omarchy agents panel, Elsewhen world clock, local models, and icons
python3 "$REPO/build/agents/port.py" "$REPO/vendor/omarchy" "$REPO/build/agents" "$SHARE/agents"
install -d /usr/share/icons/hicolor/256x256/apps
install -m644 -t /usr/share/icons/hicolor/256x256/apps "$SHARE"/agents/icons/*.png
rm -rf "$SHARE/agents/icons"
gtk-update-icon-cache -f /usr/share/icons/hicolor >/dev/null 2>&1 || true

# 5. System configs: /etc/niri/local.kdl (don't overwrite user edits), xdg-terminals, profile.d, environment.d, fontconfig, systemd user units
install -d /etc/niri /etc/xdg /etc/profile.d /etc/environment.d /etc/fonts/conf.d /usr/lib/systemd/user
[[ -e /etc/niri/local.kdl ]] || install -m644 "$REPO/system/etc/niri/local.kdl" /etc/niri/local.kdl
printf 'foot.desktop\n' > /etc/xdg/xdg-terminals.list
printf 'ELECTRON_OZONE_PLATFORM_HINT=auto\n' > /etc/environment.d/10-starling-wayland.conf
install -m644 "$REPO/system/etc/profile.d/starling-agents.sh" /etc/profile.d/starling-agents.sh
if [[ -f "$REPO/system/usr/share/fontconfig/conf.avail/45-starling.conf" ]]; then
  install -Dm644 "$REPO/system/usr/share/fontconfig/conf.avail/45-starling.conf" /usr/share/fontconfig/conf.avail/45-starling.conf
  ln -sf /usr/share/fontconfig/conf.avail/45-starling.conf /etc/fonts/conf.d/45-starling.conf
  fc-cache -s >/dev/null 2>&1 || true
fi

for u in starling-voxtype.service starling-crash-watch.service starling-skills.service starling-first-run.service starling-secureboot-resume.service; do
  [[ -f "$REPO/system/usr/lib/systemd/user/$u" ]] && install -m644 "$REPO/system/usr/lib/systemd/user/$u" "/usr/lib/systemd/user/$u"
done
systemctl --global enable dms.service dsearch.service starling-voxtype.service starling-crash-watch.service starling-skills.service starling-first-run.service starling-secureboot-resume.service 2>/dev/null || true

# 6. Plymouth Starling theme (BGRT maker logo + spinner + Starling watermark)
if [[ -d /usr/share/plymouth/themes/bgrt && -d /usr/share/plymouth/themes/spinner ]]; then
  t=/usr/share/plymouth/themes
  mkdir -p "$t/starling"
  cp -a "$t"/spinner/*.png "$t/starling/"
  install -m644 "$REPO/build/boot/watermark.png" "$t/starling/watermark.png"
  sed -e '/^Name\[/d' -e 's/^Name=.*/Name=Starling/' \
      -e "s/^Description=.*/Description=The maker's logo, a spinner and Starling/" \
      -e "s#^ImageDir=.*#ImageDir=$t/starling#" "$t/bgrt/bgrt.plymouth" > "$t/starling/starling.plymouth"
  plymouth-set-default-theme starling 2>/dev/null || true
fi

# 7. greetd (Dux greeter if installed, else tuigreet fallback) + Starling login theme cache
install -d /etc/greetd
def_comp=$(cat /etc/starling/default-compositor 2>/dev/null || echo "niri")
greeter_cmd="niri"
default_desktop="niri.desktop"
if [[ $def_comp == hyprland ]] && command -v Hyprland >/dev/null 2>&1; then
  greeter_cmd="hyprland"
  default_desktop="hyprland.desktop"
fi
if command -v dms-greeter >/dev/null 2>&1; then
  cat > /etc/greetd/config.toml <<GREETD
[terminal]
vt = 1

[default_session]
command = "/usr/bin/dms-greeter --command ${greeter_cmd} --cache-dir /var/cache/dms-greeter"
user = "greeter"
GREETD
  if getent group greeter >/dev/null 2>&1; then
    install -d -o greeter -g greeter -m 2770 /var/cache/dms-greeter /var/cache/dms-greeter/.local /var/cache/dms-greeter/.local/state
    [[ -f /var/cache/dms-greeter/settings.json ]] || install -o greeter -g greeter -m 660 "$REPO/arch/dms/settings.json" /var/cache/dms-greeter/settings.json
    [[ -f /var/cache/dms-greeter/session.json ]] || install -o greeter -g greeter -m 660 "$REPO/arch/dms/session.json" /var/cache/dms-greeter/session.json
    if [[ ! -f /var/cache/dms-greeter/.local/state/memory.json ]]; then
      cat > /var/cache/dms-greeter/.local/state/memory.json <<MEM
{
  "lastSessionId": "/usr/share/wayland-sessions/${default_desktop}",
  "lastSessionDesktopId": "${default_desktop}"
}
MEM
      chown greeter:greeter /var/cache/dms-greeter/.local/state/memory.json
      chmod 660 /var/cache/dms-greeter/.local/state/memory.json
      ln -sf /var/cache/dms-greeter/.local/state/memory.json /var/cache/dms-greeter/memory.json
    fi
  fi
elif command -v tuigreet >/dev/null 2>&1 && [[ ! -f /etc/greetd/config.toml ]]; then
  cat > /etc/greetd/config.toml <<'GREETD'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd niri-session"
user = "greeter"
GREETD
fi

# Interactive terminal MOTD (fastfetch + Starling shortcuts; toggle with `starling tools toggle-user-motd`)
if [[ -f /etc/bash.bashrc ]] && ! grep -q 'starling-motd' /etc/bash.bashrc; then
  cat >> /etc/bash.bashrc <<'MOTD'

# Starling interactive terminal MOTD
if [[ $- == *i* && -t 1 && -z ${STARLING_MOTD_SHOWN:-} ]] && command -v starling-motd >/dev/null 2>&1; then
  export STARLING_MOTD_SHOWN=1
  starling-motd
fi
MOTD
fi

# 8. Seed /etc/skel and any human user's missing Starling defaults (never clobber existing user configs)
dms_mm=$(pacman -Q dux-shell 2>/dev/null | awk '{print $2}' | grep -oE '^[0-9]+\.[0-9]+' || echo "2.2")

seed_home() {
  local home=$1 owner=$2
  install -d "$home/.config/niri/dms" "$home/.config/hypr/dms" "$home/.config/foot" "$home/.config/starling" \
    "$home/.config/dms" "$home/.config/dgop" "$home/.config/gtk-3.0" "$home/.config/gtk-4.0" \
    "$home/.local/state/dms" "$home/.local/share/color-schemes"
  if [[ ! -f "$home/.config/niri/config.kdl" ]]; then
    cat > "$home/.config/niri/config.kdl" <<'NIRI'
// Starling niri entrypoint — put your own tweaks in ~/.config/niri/local.kdl
include "/usr/share/starling/niri/base.kdl"
include optional=true "dms/colors.kdl"
include optional=true "local.kdl"
NIRI
  fi
  if [[ ! -f "$home/.config/hypr/hyprland.lua" ]]; then
    cat > "$home/.config/hypr/hyprland.lua" <<'HYPR'
-- Starling Hyprland entrypoint — put your own tweaks in ~/.config/hypr/local.lua
dofile("/usr/share/starling/hypr/base.lua")
pcall(require, "local")
HYPR
  fi
  if [[ ! -f "$home/.config/foot/foot.ini" ]]; then
    cat > "$home/.config/foot/foot.ini" <<'FOOT'
term=xterm-256color
title=foot
locked-title=yes
app-id=foot

font=JetBrainsMono Nerd Font:size=11
font-bold=JetBrainsMono Nerd Font:size=11
font-italic=JetBrainsMono Nerd Font:size=11
font-bold-italic=JetBrainsMono Nerd Font:size=11

[cursor]
style=block

[main]
include=~/.config/foot/dank-colors.ini
include=~/.config/starling/foot-colors.ini

[colors-dark]
alpha=0.85
FOOT
  fi
  [[ -f "$home/.config/starling/foot-colors.ini" ]] || install -m644 "$SHARE/themes/starling/foot.ini" "$home/.config/starling/foot-colors.ini"
  [[ -f "$home/.config/starling/theme" ]] || printf 'starling\n' > "$home/.config/starling/theme"
  if [[ ! -f "$home/.config/dms/settings.json" ]]; then
    local sys_lang; sys_lang=$(grep -E '^LANG=' /etc/locale.conf 2>/dev/null | cut -d= -f2 || echo "")
    if [[ $sys_lang == en_US* ]]; then
      jq '. + {clockFormat:"12h", showAmPm:true, useFahrenheit:true}' "$REPO/arch/dms/settings.json" > "$home/.config/dms/settings.json"
    else
      jq '. + {clockFormat:"24h", showAmPm:false, useFahrenheit:false}' "$REPO/arch/dms/settings.json" > "$home/.config/dms/settings.json"
    fi
    chmod 644 "$home/.config/dms/settings.json"
  fi
  [[ -f "$home/.config/dms/plugin_settings.json" ]] || install -m644 "$REPO/arch/dms/plugin_settings.json" "$home/.config/dms/plugin_settings.json"
  [[ -f "$home/.config/dms/.changelog-$dms_mm" ]] || printf '%s\n' "$dms_mm" > "$home/.config/dms/.changelog-$dms_mm"
  [[ -f "$home/.config/dms/.firstlaunch" ]] || printf '1\n' > "$home/.config/dms/.firstlaunch"
  [[ -f "$home/.local/state/dms/session.json" ]] || install -m644 "$REPO/arch/dms/session.json" "$home/.local/state/dms/session.json"
  if [[ -n $owner ]]; then
    chown -R "$owner" "$home/.config" "$home/.local"
    # Warn if a user directory shadows a Starling system plugin (triggers upstream DMS PluginService deadlock)
    for pid in starling starlingIndicators starlingWorkspaces starlingVolumeOsd elsewhen; do
      if [[ -d "$home/.config/DankMaterialShell/plugins/$pid" ]]; then
        echo "WARNING: $home/.config/DankMaterialShell/plugins/$pid shadows system plugin '$pid' (may deadlock in DMS 2.2.x; remove the user copy)." >&2
      fi
    done
  fi
}

seed_home /etc/skel ""
while IFS=: read -r u _ uid gid _ h _; do
  if ((uid >= 1000 && uid < 60000)) && [[ -d $h ]]; then
    seed_home "$h" "$uid:$gid"
    if getent group greeter >/dev/null 2>&1 && ! id -nG "$u" 2>/dev/null | grep -qw greeter; then
      usermod -aG greeter "$u" 2>/dev/null || true
    fi
  fi
done < /etc/passwd

# 9. Branding (/etc/os-release + /etc/issue)
ver=$(git -C "$REPO" rev-parse --short HEAD 2>/dev/null || echo "arch")
cat > /etc/os-release <<OSR
NAME="Starling"
PRETTY_NAME="Starling (Arch)"
ID="starling"
ID_LIKE="arch"
BUILD_ID="rolling"
IMAGE_VERSION="arch-$ver"
ANSI_COLOR="38;2;47;181;160"
HOME_URL="https://github.com/thelazurus/starling"
LOGO="starling"
OSR
printf '\\e[38;2;47;181;160;1m★ Starling\\e[0m  kernel \\r on \\m (\\l)\n\n' > /etc/issue

# 10. Validate configs
jq -e 'def ok: (.label|type=="string") and ((.items|type=="array") or .apps or .cmd or .term) and ((.items//[])|all(ok)); all(ok)' "$SHARE/menu.json" >/dev/null
command -v niri >/dev/null 2>&1 && niri validate -c "$SHARE/niri/base.kdl" >/dev/null
command -v niri >/dev/null 2>&1 && niri validate -c "$SHARE/niri/agent-desktop.kdl" >/dev/null

echo "==> Starling sync complete (arch-$ver)."
