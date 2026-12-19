#!/usr/bin/env python3
"""themes/*.toml (Omarchy's palette format) -> Dux Shell theme + foot terminal colours.

usage: themes.py <toml dir> <out dir>      Fails if a palette is incomplete or unreadable.
Also runs on a user's own palette: starling theme build <file.toml>
"""
import json, pathlib, sys, tomllib

def rgb(h): h = h.lstrip("#"); return [int(h[i:i+2], 16) for i in (0, 2, 4)]
def hexa(c): return "#" + "".join(f"{round(x):02x}" for x in c)
def mix(a, b, t): return hexa([x + (y - x) * t for x, y in zip(rgb(a), rgb(b))])
def lum(h):
    c = [x / 255 for x in rgb(h)]
    c = [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c]
    return .2126 * c[0] + .7152 * c[1] + .0722 * c[2]
def contrast(a, b):
    x, y = sorted((lum(a), lum(b)), reverse=True); return (x + .05) / (y + .05)
def readable(c, on, want):
    """c, pushed towards black or white only as far as needed to be legible on `on`"""
    end = max(("#ffffff", "#000000"), key=lambda e: contrast(e, on))
    for i in range(21):
        m = mix(c, end, i / 20)
        if contrast(m, on) >= want: return m
    return end

def convert(path):
    p = tomllib.loads(path.read_text())
    need = "mode accent background lighter_background foreground red green yellow blue magenta cyan".split()
    miss = [k for k in need if k not in p]
    if miss: raise SystemExit(f"{path.name}: missing {', '.join(miss)}")
    g = lambda k, d: p.get(k, p[d])
    bg, fg, acc = p["background"], g("bright_foreground", "foreground"), p["accent"]
    fg = readable(fg, bg, 7)
    prim = readable(acc, bg, 3)
    top = mix(bg, fg, .15)
    second = next((p[k] for k in ("magenta", "blue", "cyan") if p[k].lower() != acc.lower()), acc)
    cont = mix(bg, prim, .30)
    name = path.stem.replace("-", " ").title()
    theme = {
        "name": name, "primary": prim, "primaryText": readable(bg, prim, 4.5), "primaryContainer": cont,
        "primaryContainerText": readable(fg, cont, 4.5), "secondary": readable(second, bg, 3),
        "surface": bg, "surfaceText": fg, "surfaceVariant": mix(bg, fg, .18),
        "surfaceVariantText": readable(p["foreground"], top, 4.5), "surfaceTint": prim,
        "background": bg, "backgroundText": fg, "outline": readable(g("dark_foreground", "foreground"), bg, 3),
        "surfaceContainerLowest": g("dark_background", "background"), "surfaceContainerLow": mix(bg, fg, .03),
        "surfaceContainer": mix(bg, fg, .06), "surfaceContainerHigh": mix(bg, fg, .10), "surfaceContainerHighest": top,
        "error": readable(p["red"], bg, 3), "warning": readable(p["yellow"], bg, 3),
        "info": readable(p["blue"], bg, 3), "success": readable(p["green"], bg, 3), "matugen_type": "scheme-tonal-spot",
    }
    for a, b, w in (("surfaceText", "surface", 7), ("surfaceText", "surfaceContainerHighest", 4.5),
                    ("surfaceVariantText", "surfaceContainerHighest", 4.5), ("primaryText", "primary", 4.5), ("primary", "surface", 3)):
        if contrast(theme[a], theme[b]) < w - .05: raise SystemExit(f"{path.name}: {a} on {b} is hard to read")
    order = "red green yellow blue magenta cyan".split()
    light = p["mode"] == "light"
    black, white = (fg, mix(bg, fg, .25)) if light else (mix(bg, fg, .12), p["foreground"])
    x = lambda c: c.lstrip("#")
    foot = [f"# {name}", "[colors-dark]", f"foreground={x(p['foreground'])}", f"background={x(bg)}",
            f"selection-foreground={x(readable(fg, p.get('selection', cont), 4.5))}", f"selection-background={x(p.get('selection', cont))}",
            f"cursor={x(bg)} {x(prim)}", f"regular0={x(black)}"]
    foot += [f"regular{i}={x(p[c])}" for i, c in enumerate(order, 1)] + [f"regular7={x(white)}", f"bright0={x(g('muted', 'lighter_background'))}"]
    foot += [f"bright{i}={x(p.get('bright_' + c, p[c]))}" for i, c in enumerate(order, 1)] + [f"bright7={x(fg)}"]
    return theme, "\n".join(foot) + "\n", p["mode"]

if __name__ == "__main__":
    src, out = map(pathlib.Path, sys.argv[1:3])
    files = [src] if src.is_file() else sorted(src.glob("*.toml"))
    if not files: raise SystemExit(f"no palettes in {src}")
    for f in files:
        theme, foot, mode = convert(f); d = out / f.stem; d.mkdir(parents=True, exist_ok=True)
        (d / "theme.json").write_text(json.dumps(theme, indent=2) + "\n"); (d / "foot.ini").write_text(foot); (d / "mode").write_text(mode + "\n")
        line = dict(x.split("=", 1) for x in foot.splitlines() if "=" in x)
        (d / "preview.json").write_text(json.dumps({"id": f.stem, "name": theme["name"], "mode": mode, "bg": theme["surface"], "fg": theme["surfaceText"],
            "primary": theme["primary"], "colors": ["#" + line[f"regular{i}"] for i in range(1, 7)]}) + "\n")
    print(f"{len(files)} themes ready")
