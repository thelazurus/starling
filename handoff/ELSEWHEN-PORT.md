# Handoff: Port Omarchy's "Elsewhen" world clock to Dux Shell (DMS)

**Goal:** Clone Omarchy's `elsewhen` world-clock bar widget (time in several cities + a
spinnable Canvas globe) into a Dux Shell / DankMaterialShell (DMS) plugin on Starling.

**Status:** Source staged, not yet ported. This is a fresh task for Codex/Antigravity.

---

## Source (already copied locally)

`~/starling-handoff/elsewhen-omarchy-source/` — a verbatim copy of
`/usr/share/omarchy/shell/plugins/panels/elsewhen/` from an Omarchy install.
~6,500 lines, 20 files. MIT licensed (author: Jason Fried) — reuse OK;
keep the license/attribution.

| File | Lines | Port action |
|---|---|---|
| `Model.js` | 1399 | **Copy verbatim** — pure JS: tz parsing, formatting, row model, city resolution |
| `Greetings.js` | 978 | **Copy verbatim** — greeting phrase dataset + lookup |
| `GlobeModel.js` | 300 | **Copy verbatim** — globe projection math (imported as `Solar`) |
| `Sun.js` | 110 | **Copy verbatim** — sun position / daylight |
| `Arc.js` | 52 | **Copy verbatim** |
| `world.json` | — | **Copy verbatim** — globe coastline polygons (array of lon/lat rings) |
| `cities.json` | — | **Copy verbatim** — city DB (name, tz, coords) |
| `Panel.qml` | 1309 | **Port** — main orchestrator; most Omarchy-coupled. Becomes the DMS `PluginComponent`. |
| `Globe.qml` | 686 | **Port** — spinnable Canvas globe (heaviest piece) |
| `CityRow.qml` | 477 | **Port** |
| `DaylightStrip.qml` | 235 | **Port** |
| `HeroTitle.qml` | 165 | **Port** |
| `MiniGlobe.qml` | 142 | **Port** |
| `CitySearch.qml` | 135 | **Port** |
| `GlobeFooter.qml` | 130 | **Port** |
| `CityMatches.qml` | 115 | **Port** |
| `Avatar.qml` | 91 | **Port** |
| `ArcText.qml` | 88 | **Port** |
| `MoonDot.qml` | 48 | **Port** |

Pure JS + JSON (~3,400 lines) drops in unchanged. The ~12 QML files (~2,900 lines) need
their imports/theme/widget calls remapped from Omarchy's API to DMS's.

---

## The core porting work: Omarchy API → DMS API

Both shells are **quickshell** and share the `qs.` import namespace, but the submodules
differ. Elsewhen's QML uses:

```qml
import QtQuick              // unchanged
import Quickshell.Io        // unchanged (Process, etc. — used for the tz probe)
import qs.Commons           // Omarchy theme/appearance  → map to DMS qs.Common
import qs.Ui                // Omarchy styled widgets     → map to DMS qs.DCommon.Widgets
import "Model.js" as Model  // unchanged
import "GlobeModel.js" as Solar
```

**DMS equivalents** (confirmed on this box; study the live shell at
`/run/user/1000/dms-shell/<hash>/` — path changes per boot; `ls /run/user/1000/dms-shell/`):
- `qs.Common` — `Theme` (colors: `Theme.primary`, `Theme.error`, `Theme.surfaceVariantText`,
  `Theme.surface`, etc.), `Proc` (`Proc.runCommand(id,[argv],cb,debounceMs)` for capturing
  output), fonts.
- `qs.Services` — shell services.
- `qs.DCommon.Widgets` — `DIcon`, `DButton`, `DTextField`, `StyledText`, `StyledRect`.
- `qs.Modules.Plugins` — `PluginComponent` (base class), `PopoutComponent`.

Map Omarchy's theme color names → nearest DMS `Theme.*`. Map Omarchy styled text/buttons →
the `qs.DCommon.Widgets` equivalents. `Quickshell.Io.Process` works in both; the tz probe
(`timedatectl` / zone offset discovery in `Model.probeCommand`) is fine to keep.

### Widget shape must change to DMS's PluginComponent

Omarchy manifest: `kinds:["bar-widget"]`, `entryPoints.barWidget: "Panel.qml"`, config via
`manifest.barWidget.schema` (keys: `hour24`, `offsetMode`, `units`, `globeEnabled`,
`smoothMotion`).

DMS plugin instead needs:
- `plugin.json` (see the working examples below) with `type:"widget"`,
  `capabilities:["dankbar-widget"]`, `component:"./WorldClock.qml"`,
  `permissions:["process"]` (for the tz probe).
- The root QML must be a `PluginComponent` exposing `horizontalBarPill` (and ideally
  `verticalBarPill`) as the bar face, and `popoutContent` + `popoutWidth`/`popoutHeight`
  for the globe/city panel. `triggerPopout()` / `closePopout()` open/close it.
  `PluginComponent` provides `iconSize`, `widgetThickness`, and plugin settings access.
- Elsewhen's `Panel.qml` is effectively the whole popout + bar face in one; split it:
  bar pill = compact (e.g. home city time, or a small globe/clock), popout = the rich panel
  (HeroTitle + Globe + CityRow list + CitySearch + DaylightStrip + GlobeFooter).

### Working DMS plugin examples to copy conventions from (on this machine)

- `~/.config/dms/plugins/starlingIndicators/` — a non-trivial plugin: `plugin.json` +
  `StarlingIndicators.qml`. Shows PluginComponent usage, `horizontalBarPill`/`verticalBarPill`,
  `popoutContent` with `PopoutComponent`, `DButton`/`DTextField`, `Proc.runCommand`,
  `Quickshell.execDetached`, and the chromeless trick (iterate `root.children`, set
  `widgetBackground=false` on BasePill children — plugins can't use per-widget `background:false`).
- `~/.config/dms/plugins/starlingSpacer/` — minimal PluginComponent.

---

## Install / reload / test loop

```bash
# put files in ~/.config/dms/plugins/elsewhen/  (plugin.json + ported QML + copied js/json)
dms ipc call plugin-scan scan           # discover a NEW plugin dir
dms ipc call plugins enable elsewhen    # enable it
dms ipc call plugins reload elsewhen    # after each edit
# QML errors surface in: journalctl --user -n 50 | grep -iE 'qml|elsewhen|error'
# (plugin console.log is suppressed in the journal)
```

**Visual check** (no interactive screenshot tool; grim not installed):
`niri msg action screenshot-screen` → saves to `~/Pictures/Screenshots/` → read the PNG.

### Add it to the bar (⚠ clock-centering gotcha)

The bar is at `~/.config/dms/settings.json` (`barConfigs[0]`). **Back it up first.**
`centerWidgets` currently: `music, starlingIndicators, clock, weather, starlingSpacer` (5).

DMS `centeringMode` is `"index"`: it pins ONE center widget to true screen-center by
**count parity** — ODD count pins the middle widget's *center*; EVEN pins the *boundary*
between the two middle widgets (visibly shifts the clock). The `starlingSpacer` (invisible,
zero-width) exists solely to keep the count odd with the clock at the exact middle. **If you
add elsewhen to the center section you will break this** — re-balance (add/remove a spacer,
or drop elsewhen into the `right` section instead; Omarchy's own `defaultSection` is `right`).
Putting it in the right section avoids the parity problem entirely — recommended.

---

## Suggested order

1. Scaffold `plugin.json` + a stub `WorldClock.qml` PluginComponent that renders a bar pill
   and an empty popout. Get it loading with no QML errors.
2. Copy the JS + JSON files in; wire `Model.js` to render the city-row list in the popout
   (functional world clock — the 80% value).
3. Port `CityRow.qml`, `DaylightStrip.qml`, `HeroTitle.qml`, `CitySearch.qml`/`CityMatches.qml`.
4. Port `Globe.qml` + `MiniGlobe.qml` + `GlobeFooter.qml` + `GlobeModel.js`/`Sun.js`/`Arc.js`
   (the globe — do last; it's the biggest risk).
5. Map config schema keys to PluginComponent settings.

When done, tell the Starling-image agent so it can bake the plugin into the image recipe
(see `STARLING-RELEASE-NOTES.md`).
