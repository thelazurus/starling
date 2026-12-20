# Starling — changes to bake into the next image release

Session date: 2026-12-19. These were applied to a live USB-booted Starling box
(image v20261219.3, niri 26.04, DMS/Dux Shell v2.2.0) in the user's **home dir**. They
work now but live in `~`, so they're lost on reinstall — the next image should ship them.
Everything below is additive and reversible.

We built an Omarchy-style hover **toggle cluster** on the bar plus
supporting CLIs, and fixed a few bar/keybind papercuts. A separate handoff
(`ELSEWHEN-PORT.md`) covers a world-clock plugin that is NOT yet built.

---

## 1. Bar plugins (new) → ship in the image

Currently at `~/.config/dms/plugins/`. Move into the image's default DMS plugin set.

### `starlingIndicators` — Omarchy "clock-left" toggle cluster
Five hover-reveal toggles next to the clock: **screen-record, set-reminder, night-light,
silence-notifications (DND), stay-awake**. Chromeless; collapses to an invisible hover zone
by the clock; expands leftward on hover (280 ms close delay); reminder icon opens a popout
with preset/custom minute buttons. Files: `plugin.json`, `StarlingIndicators.qml`.
- Reads state via: `dms ipc call night status`, `dms ipc call notifications getDoNotDisturb`,
  `dms ipc call inhibit status`, plus the two CLIs below (aggregated by `starling-cluster-state`).
- Toggles via: `dms ipc call night toggle`, `... notifications toggleDoNotDisturb`,
  `... inhibit toggle`, and the recorder/reminder CLIs.

### `starlingSpacer` — invisible layout balancer
Zero-width empty PluginComponent. Exists only to keep the center-section widget count ODD so
the clock pins to true center (see §4). Files: `plugin.json`, `Spacer.qml`. If the image
solves clock-centering a cleaner way, this can be dropped.

---

## 2. CLIs (new) → ship on PATH (`~/.local/bin` now; image should install to a real bindir)

- **`starling-reminder`** — replaces Omarchy's `omarchy-reminder`. `<minutes> [message]`,
  `show [-j|--json]`, `clear`. Uses `systemd-run --user --on-active=<n>m` timers firing
  `notify-send`; message files in `$XDG_RUNTIME_DIR/starling-reminders/`. Tested, working.
- **`starling-capture-screenrecording`** — `toggle` / `--status` / `--stop-recording`.
  Wraps gpu-screen-recorder: `flatpak run --command=gpu-screen-recorder
  com.dec05eba.gpu_screen_recorder -w portal -f 60 -a default_output -o ~/Videos/<ts>.mp4`;
  pidfile `$XDG_RUNTIME_DIR/starling-screenrec.pid`; SIGINT to finalize. ⚠ **See §3 —
  not yet end-to-end tested.**
- **`starling-cluster-state`** — aggregates all five toggle states to JSON
  `{night,dnd,stayAwake,recording,reminderCount}`. Tested, working.

Dependencies already present on the image: `notify-send`, `jq`, `systemd-run`, `~/Videos`,
`xdg-desktop-portal-gnome` (ScreenCast portal). Missing: grim/slurp/wf-recorder/ffmpeg.

---

## 3. Screen recorder — OPEN ISSUE for the image

`com.dec05eba.gpu_screen_recorder` (Flatpak) is the chosen recorder. Findings:
- Its default Flatpak command is the **GUI**; the CLI is invoked with
  `--command=gpu-screen-recorder` (already handled in the CLI).
- gpu-screen-recorder wants a **SYSTEM** Flatpak install (not `--user`) for its privileged
  KMS capture helper — a `--user` install triggers a "needs to be system installed" error.
  It needs `--filesystem=xdg-videos` (override already set for the user copy).
- Status this session: a `--user` copy (v7.0.1) is installed; the **system** install was
  attempted but **cancelled** (Flathub was ~20 kB/s). So recording is **UNVERIFIED**.
- **Image action:** pre-install the recorder **system-wide** in the image (or decide on an
  alternative capture backend for niri/wlroots), then verify `starling-capture-screenrecording
  toggle` records to `~/Videos` and stops cleanly. First portal use pops a ScreenCast picker.

---

## 4. DMS bar settings applied (`~/.config/dms/settings.json`, `barConfigs[0]`)

- `noBackground: true` — chromeless bar (no pill behind any widget). User wanted the whole
  top bar flat.
- `centerWidgets` order: `music, starlingIndicators, clock, weather, starlingSpacer`.
- Weather: `weatherEnabled: true` + `useAutoLocation: true` (IP-based geolocation; no manual
  location). Was previously off.
- **Clock-centering rule (document for future bar edits):** `centeringMode:"index"` pins one
  center widget to screen-center by count parity — ODD count → middle widget's center; EVEN →
  boundary between the two middle widgets (shifts the clock). Keep the clock the middle of an
  ODD set with equal counts each side; that's why `starlingSpacer` is present. Any image
  change to the default center widgets must preserve this.

---

## 5. niri keybind (`~/.config/niri/local.kdl`)

Remapped **Super+K** (was niri's non-scrolling fixed hotkey overlay) to Dux Shell's
**scrollable** keybinds viewer:
```kdl
Mod+K repeat=false hotkey-overlay-title="Keyboard shortcuts" { spawn "dms" "ipc" "call" "keybinds" "toggle" "niri"; }
```
Validated with `niri validate`. **Also:** the read-only `/usr/share/starling/menu.json`
"Shortcuts" entry still opens the OLD overlay — fix it in the image to point at the DMS
keybinds viewer too, for consistency.

---

## 6. Not done / handed off
- **World clock** ("elsewhen" port) — see `ELSEWHEN-PORT.md`. Source staged at
  `~/starling-handoff/elsewhen-omarchy-source/`. Being handed to Codex/Antigravity.

## Design note
User chose **niri + Dux over Hyprland** deliberately (Hyprland community controversies) —
don't propose Hyprland.
