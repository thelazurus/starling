# What Omarchy has and Starling doesn't, yet

Compared on 2026-12-19 by reading Omarchy 4.6.1 (menu: `default/omarchy/omarchy-menu.jsonc`, hotkeys: `default/hypr`, skills:
`default/agents/skills`) next to Starling's `menu.json`, `starling.kdl` and skills. Tick things off here, and look at newer Omarchy versions too.

**Look in Dux first.** `dms ipc list` shows everything it can do. Version 2.2 already has, for example: do not disturb for a set time, dismissing and
reopening notifications, night light with a schedule, display profiles, staying awake for a set time, bar and dock position and hiding, screenshots
with drawing and scrolling capture, QR codes (also for Wi-Fi), audio output switching, power profiles, a notepad and window rules. Those need a
hotkey or menu entry, not new code.

**1. Agent skills.** Omarchy: `omarchy` (332 lines + guides hyprland,
shell, theming, apps, system, hooks, capture), make-theme, make-plugin, make-app (scaffold + templates), make-game (template), diagnose-crash,
contribute. Starling: `starling`, `starling-desktop`, `make-theme`, `diagnose-crash`. Missing: full topic guides rewritten for niri + Dux + Arch/Snapper,
make-plugin, make-app, make-game, contribute, a password prompt that shows the agent's reason, `starling commands --json`.

**2. Hotkeys:** emoji, capture/toggle/hardware menus, hide bar, transparency, gaps, notification keys (dismiss/history/silence), idle lock, laptop display
off/mirror, colour picker, share, show time/battery/weather, audio/bluetooth/display/network/power panels, calendar,
zoom, app keys (music, mail, calendar, editor, calculator), pop out, minimize, resize steps, universal copy/paste, push-to-talk, close all windows.
Conflict: Omarchy Super+Ctrl+S = Share; ours sends to the scratchpad (Omarchy: Super+Alt+S).

**3. Capture:** QR codes, transcode (native `gpu-screen-recorder` and `starling-ocr` are now included).

**4. Trigger:** emoji, clipboard history entry, share (clipboard/file/folder/receive), speed tests (network, disk), laptop display, mirroring,
touchpad and touchscreen on/off, screensaver (reminders are now included).

**5. Look:** bar position/background/clock formats/battery %, dock position/background/visibility, gaps, corners, opacity, text/logo for the screensaver,
workspace layout, extra themes/icons/fonts to install.

**6. Setup:** default terminal/editor/dictation, plugins (add, clone, remove), git, FIDO2, SSH on/off, SSH agent, passwordless login, keyboard
inputs and input methods, language/formats/timezone, DNS, hostname, Wi-Fi QR code (fingerprint, howdy, Secure Boot, and LUKS2 TPM2 unlock are now included).

**7. Install + Remove** (Starling has no Remove menu): terminals, editors, development languages, Docker databases, services (1Password, Bitwarden, Dropbox,
Signal, Slack, Tailscale...), gaming (Steam, Epic, Heroic, Lutris, RetroArch, GeForce NOW, Xbox, Moonlight, Battle.net, Minecraft), desktop AI apps, more
AI CLIs, TUIs, fonts. Arch installs natively via `pacman`/`yay` (plus Flatpak).

**8. Small touches:** hooks (theme-set, font-set, battery-low, post-boot, post-update), screensaver, themes that also colour browser, VS Code, Obsidian, Claude,
tmux, keyboard lights; low battery notices; captive portal; restart entries (shell, audio, Wi-Fi, Bluetooth, trackpad); reboot to BIOS;
hibernate; factory reset; debug info.

**Same already:** all 25 themes, agents panel, Elsewhen world clock, local models, agent launcher and installers, crash notices, menu, dock, theme picker, web apps, native pacman/AUR, Limine + Snapper bootable snapshots, KVM/QEMU virtualization.

**Doesn't carry over:** Apple/Snapdragon hardware fixes, China edition, Basecamp/HEY/X shortcuts.
