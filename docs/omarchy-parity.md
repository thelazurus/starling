# What Omarchy has and Starling doesn't, yet

Compared on 2026-12-19 by reading Omarchy 4.6.1 (menu: `default/omarchy/omarchy-menu.jsonc`, hotkeys: `default/hypr`, skills:
`default/agents/skills`) next to Starling's `menu.json`, `starling.kdl` and skills. Tick things off here, and look at newer Omarchy versions too.

**Look in Dux first.** `dms ipc list` shows everything it can do. Version 2.2 already has, for example: do not disturb for a set time, dismissing and
reopening notifications, night light with a schedule, display profiles, staying awake for a set time, bar and dock position and hiding, screenshots
with drawing and scrolling capture, QR codes (also for Wi-Fi), audio output switching, power profiles, a notepad and window rules. Those need a
hotkey or menu entry, not new code.

**1. Agent skills.** Omarchy: `omarchy` (332 lines + guides hyprland,
shell, theming, apps, system, hooks, capture), make-theme, make-plugin, make-app (scaffold + templates), make-game (template), diagnose-crash,
contribute. Starling: `starling` (only 30 lines), starling-desktop (ours), make-theme, diagnose-crash. Missing: the topic guides rewritten for niri + Dux +
bootc, make-plugin, make-app, make-game, contribute, a password prompt that shows the agent's reason, `starling commands --json`, linking for Hermes.

**2. Hotkeys:** emoji, capture/toggle/hardware menus, hide bar, transparency, gaps, notification keys (dismiss/history/silence), idle lock, laptop display
off/mirror, screen recording, colour picker, OCR, share, reminders, show time/battery/weather, audio/bluetooth/display/network/power panels, calendar,
zoom, app keys (music, mail, calendar, editor, calculator), pop out, minimize, resize steps, universal copy/paste, push-to-talk, close all windows.
Conflict: Omarchy Super+Ctrl+S = Share; ours sends to the scratchpad (Omarchy: Super+Alt+S).

**3. Capture:** screen recording (none / desktop audio / + mic / + webcam), QR codes, transcode. No recorder in the image yet.

**4. Trigger:** emoji, clipboard history entry, reminders, share (clipboard/file/folder/receive), speed tests (network, disk), laptop display, mirroring,
touchpad and touchscreen on/off, screensaver.

**5. Look:** bar position/background/clock formats/battery %, dock position/background/visibility, gaps, corners, opacity, text/logo for the screensaver and
About, workspace layout, extra themes/icons/fonts to install.

**6. Setup:** default terminal/editor/dictation, plugins (add, clone, remove), git, fingerprint, FIDO2, SSH on/off, SSH agent, passwordless login, keyboard
inputs and input methods, language/formats/timezone, DNS, hostname, Wi-Fi QR code.

**7. Install + Remove** (Starling has no Remove menu): terminals, editors, development languages, Docker databases, services (1Password, Bitwarden, Dropbox,
Signal, Slack, Tailscale...), gaming (Steam, Epic, Heroic, Lutris, RetroArch, GeForce NOW, Xbox, Moonlight, Battle.net, Minecraft), desktop AI apps, more
AI CLIs, TUIs, a Windows VM (possible now that VM support is in), fonts. Fedora images install by Flatpak/Homebrew/containers, not pacman/AUR.

**8. Small touches:** hooks (theme-set, font-set, battery-low, post-boot, post-update), screensaver, themes that also colour browser, VS Code, Obsidian, Claude,
tmux, keyboard lights; low battery notices; captive portal; restart entries (shell, audio, Wi-Fi, Bluetooth, trackpad); snapshots list; reboot to BIOS;
hibernate; factory reset; debug info.

**Same already:** all 24 Omarchy themes, agents panel, local models, agent launcher and installers, crash notices, menu, dock, theme picker, web apps.

**Doesn't carry over:** pacman/AUR, kernel and release channels, Limine, Apple/Snapdragon hardware fixes, China edition, Basecamp/HEY/X shortcuts.
