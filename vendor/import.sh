#!/usr/bin/env bash
# Refresh our untouched copy of the Omarchy files behind the agents panel (MIT).
# usage: vendor/import.sh <omarchy checkout> <omarchy-local-ai checkout>     then build: build/agents/port.py checks the result
set -euo pipefail
om=$(realpath "$1") la=$(realpath "$2"); cd "$(dirname "$0")"; rm -rf omarchy; mkdir -p omarchy/{bin,shell/{Ui,Commons,plugins/panels/{elsewhen,tailscale}},default/{i18n,applications}}
cd omarchy
for f in "$om"/bin/omarchy-agent-{account-*,usage-*} "$om"/bin/omarchy-{agent,agent-instructions,agent-launcher,agent-logo,agent-make,agent-prompt,agent-cpu-supported,default-agent,i18n,models,models-launchers,models-warmup,launch-app,launch-tui,cmd-present,cmd-missing,hw-x86,hw-nvidia}; do cp -p "$f" bin/; done
cp -rp "$om"/shell/plugins/{agents,local-models} shell/plugins/
cp -p "$om"/shell/plugins/panels/elsewhen/Model.js shell/plugins/panels/elsewhen/; cp -p "$om"/shell/plugins/panels/tailscale/TailscaleIcon.qml shell/plugins/panels/tailscale/
for f in ConfirmDialog CursorSurface HeroButton KeyboardPanel Panel PanelActionButton PanelController PanelHero PanelKeyCatcher PanelSectionHeader PanelSeparator PanelToolTip TextField BorderSurface BorderOverlay; do cp -p "$om/shell/Ui/$f.qml" shell/Ui/; done
for f in Border.qml BorderGeometry.js I18n.qml IpcRegistry.qml Numbers.js Plural.js ShellIpc.qml Style.qml Util.qml WatchedFile.qml; do cp -p "$om/shell/Commons/$f" shell/Commons/; done
cp -rp "$om"/default/i18n/en default/i18n/; cp -p "$om"/default/i18n/locales.json default/i18n/; cp -p "$om"/default/applications/omarchy-agent-*.desktop default/applications/
mkdir -p icons; cp -p "$om"/applications/icons/omarchy-agent*.png icons/
cp -p "$om/LICENSE" LICENSE
mkdir local-ai; (cd "$la"; cp -rp agent_local.py omarchy-local-ai best.toml catalog.toml measurements recipes runtimes reviews LICENSE README.md "$OLDPWD/local-ai/" 2>/dev/null || true)
