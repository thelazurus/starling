#!/usr/bin/env bash
# Last look at a finished image before it may be published.   usage: ci/test.sh [image]
set -euo pipefail
podman run --rm --network=none -i "${1:-localhost/starling:dev}" bash -s <<'T'
fail=0; ok() { if eval "$2" >/dev/null 2>&1; then echo "ok    $1"; else echo "FAIL  $1"; fail=1; fi; }
ok "is Starling"                     '. /usr/lib/os-release && [[ $ID == starling && $IMAGE_VERSION ]]'
ok "one kernel with its boot files"  '[[ $(ls -d /usr/lib/modules/*/vmlinuz | wc -l) == 1 ]] && [[ -s $(echo /usr/lib/modules/*/initramfs.img) ]]'
ok "bootc accepts it"                'bootc container lint'
ok "desktop settings are valid"      'niri validate -c /usr/share/starling/base/zdots/system/niri/starling-base.kdl && niri validate -c /usr/share/starling/niri/agent-desktop.kdl'
ok "login, updates, network enabled" 'for u in greetd.service uupd.timer NetworkManager.service flatpak-preinstall.timer; do systemctl is-enabled $u || exit 1; done; ! systemctl is-enabled flatpak-preinstall.service'
ok "the /boot workaround is there"   '[[ $(readlink /usr/lib/systemd/system/boot.automount) == /dev/null ]]'
ok "boot screen is ours"             '[[ $(plymouth-set-default-theme) == starling ]]'
ok "themes, menu and agents"         '[[ $(ls /usr/share/starling/themes | wc -l) -ge 25 ]] && jq -e . /usr/share/starling/menu.json && [[ -x /usr/share/starling/agents/bin/starling-agent ]]'
ok "bar plugins, CLIs and world clock" 'for b in starling-reminder starling-capture-screenrecording starling-cluster-state; do [[ -x /usr/bin/$b ]] || exit 1; done; for p in starling starlingIndicators starlingSpacer elsewhen; do jq -e . /etc/xdg/quickshell/dms-plugins/$p/plugin.json || exit 1; done; [[ -s /usr/share/starling/agents/shell/plugins/panels/elsewhen/Panel.qml && -s /usr/share/starling/agents/shell/plugins/panels/elsewhen/world.json && -s /usr/share/starling/agents/shell/Ui/Button.qml ]]'
ok "first-login theme and no What'\''s New" 'zd=/usr/share/starling/base/zdots/dot_config; mm=$(rpm -q dms --qf "%{version}" | grep -oE "^[0-9]+\.[0-9]+"); [[ -s $zd/DankMaterialShell/dot_changelog-$mm && -e $zd/DankMaterialShell/dot_firstlaunch && $(cat "$zd/starling/theme") == starling ]] && jq -e ".currentThemeName==\"custom\" and .customThemeFile==\"/usr/share/starling/themes/starling/theme.json\"" "$zd/DankMaterialShell/settings.json"'
ok "agents keep their permission prompts" '! grep -vE "^\s*#" /usr/share/starling/agents/bin/starling-agent | grep -E -- "--(dangerously|yolo|auto-approve|allow-all|approve-for-me|trust)|bypassPermissions"'
ok "virtual machines are set up"     'for u in virtqemud.socket virtnetworkd.socket virtstoraged.socket; do systemctl is-enabled $u || exit 1; done; command -v virt-manager && command -v swtpm_setup && command -v xfreerdp && command -v sdl-freerdp && [[ -e /etc/libvirt/qemu/networks/autostart/default.xml && -s /usr/share/edk2/ovmf/OVMF_CODE_4M.secboot.qcow2 ]]'
ok "licences are included"           '[[ -s /usr/share/starling/licenses/CREDITS.txt && -s /usr/share/starling/licenses/omarchy-MIT.txt && -s /usr/share/starling/agents/LICENSE ]]'
ok "no test login or SSH key"        '! getent passwd test && [[ $(awk -F: "\$3>=1000&&\$3<60000" /etc/passwd | wc -l) == 0 ]] && ! find / -xdev -name authorized_keys | grep . && ! ls /etc/ssh/ssh_host_*_key'
ok "SSH server is off"               '! systemctl is-enabled sshd.service'
ok "nobody has a password"           '! grep -E "^[^:]+:\\\$" /etc/shadow'
if [[ -e /usr/share/pki/containers/starling.pub ]]; then
ok "updates must be signed"          'jq -e ".transports.docker[\"ghcr.io/thelazurus/starling\"][0].type==\"sigstoreSigned\"" /usr/share/containers/policy.json'; else echo "note  no signing key in this image yet"; fi
exit $fail
T
