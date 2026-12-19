---
name: starling-make-theme
description: Make a new Starling colour theme from a mood, picture or description, and switch to it. Use when asked to create or design a theme or colour scheme.
---
<!-- Palette format from Omarchy (MIT), so its themes work here too. -->
# Making a theme

1. Ask for the look if it wasn't given. Dark or light?
2. Copy a palette with the same mode from `/usr/share/starling/palettes/` to `~/.config/starling/palettes/<name>.toml` (lower case, dashes) and change the colours. Keep every key. Use six-digit hex.
3. `starling theme build ~/.config/starling/palettes/<name>.toml` checks it, builds it and switches to it. It refuses palettes with missing colours or text that is hard to read: fix the palette, not the check.
4. Look at the result: `dms screenshot full --no-clipboard --dir /tmp --filename theme.png`, then open the picture. Adjust and build again if something clashes.
5. A wallpaper is optional. Use a picture the user has or one they approve; `dms ipc call wallpaper set <file>`.

Back to the previous look: `starling theme <old name>`, or `starling theme auto` for colours from the wallpaper.
