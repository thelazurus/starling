#!/usr/bin/env python3
"""vendor/omarchy -> Starling's agents panel.   usage: port.py <vendor/omarchy> <build/agents> <out dir>

Renames Omarchy to Starling, points the panel at Dux Shell instead of Omarchy's shell, and swaps in our own versions
(build/agents/bin) of the few commands that need Arch or Hyprland. Every edit must match exactly once (or the count
given), and the result is scanned for leftovers, so an Omarchy update that moves something stops here, not on a desktop.
"""
import os, pathlib, re, shutil, sys

src, ours, out = map(pathlib.Path, sys.argv[1:4])
RUN = "/usr/libexec/starling-run"
HOME = "/usr/share/starling/agents"
if out.exists(): shutil.rmtree(out)
shutil.copytree(src, out, ignore=shutil.ignore_patterns("README.md", "icons"))

# --- names. Links to Omarchy's own sites, registries and images stay what they are.
KEEP = re.compile(r"[\w.:/@-]*(?:omarchy\.org|omacom|basecamp)[\w.:/@%#?=&-]*")
def rename(t):
    held = []
    t = KEEP.sub(lambda m: held.append(m[0]) or f"\0{len(held)-1}\0", t)
    t = t.replace("omarchy", "starling").replace("Omarchy", "Starling").replace("OMARCHY", "STARLING")
    return re.sub(r"\0(\d+)\0", lambda m: held[int(m[1])], t)
for p in sorted(out.rglob("*"), key=lambda p: -len(p.parts)):
    if p.is_file() and p.name != "LICENSE":
        try: t = p.read_text()
        except UnicodeDecodeError: t = None
        if t is not None and (n := rename(t)) != t: p.write_text(n)
    if "omarchy" in p.name: p.rename(p.with_name(p.name.replace("omarchy", "starling")))

def edit(path, *pairs):
    p = out / path; t = p.read_text()
    for old, new, *count in pairs:
        want = count[0] if count else 1
        got = len(old.findall(t)) if isinstance(old, re.Pattern) else t.count(old)
        if got != want: sys.exit(f"{path}: expected {want} of {getattr(old, 'pattern', old)[:90]!r}, found {got}")
        t = old.sub(lambda m: new, t) if isinstance(old, re.Pattern) else t.replace(old, new)
    p.write_text(t)
def cut(path, start, tail="}\n"):
    p = out / path; t = p.read_text()
    if t.count(start) != 1: sys.exit(f"{path}: can't find where to cut: {start!r}")
    p.write_text(t[:t.index(start)].rstrip() + "\n" + tail)

# --- imports: Dux owns the qs. namespace, so ours are plain folders
for p in out.glob("shell/**/*.qml"):
    up = os.path.relpath(out / "shell", p.parent); t = p.read_text()
    t = re.sub(r"^import qs\.Commons as Commons$", f'import "{up}/Commons" as Commons', t, flags=re.M)
    t = re.sub(r"^import qs\.(Commons|Ui)$", lambda m: f'import "{up}/{m[1]}"', t, flags=re.M)
    if p.parent.name in ("Ui", "Commons"): t = t.replace(f'import "{up}/{p.parent.name}"\n', "")
    p.write_text(t)
single = {"Border", "Color", "I18n", "IpcRegistry", "Style", "Util"}
shutil.copy(ours / "qml" / "Button.qml", out / "shell/Ui/Button.qml")
for d in ("Ui", "Commons"):
    names = sorted(p.stem for p in (out / "shell" / d).glob("*.qml")) + (["Color"] if d == "Commons" else [])
    (out / "shell" / d / "qmldir").write_text("".join(f"{'singleton ' if n in single else ''}{n} 1.0 {n}.qml\n" for n in names))

# --- look: Dux's theme, font and corners
shutil.copy(ours / "qml" / "Color.qml", out / "shell/Commons/Color.qml")
edit("shell/Commons/Style.qml", ("import QtQuick\n", "import QtQuick\nimport qs.Common as Dux\n"),
     ("property int cornerRadius: 0", "property int cornerRadius: Dux.Theme.cornerRadius"),
     ('property string fontFamily: "monospace"', "property string fontFamily: Dux.Theme.monoFontFamily"),
     ('property string resolvedFontFamily: "monospace"', "property string resolvedFontFamily: Dux.Theme.monoFontFamily"),
     ("property int fontBaseSize: 12", "property int fontBaseSize: Dux.Theme.fontSizeSmall"))
cut("shell/Commons/Style.qml", "  property bool refreshPending: false")
edit("shell/Commons/I18n.qml", ('Quickshell.env("STARLING_PATH")', f'"{HOME}"'))
edit("shell/plugins/panels/elsewhen/Globe.qml", ('Quickshell.env("STARLING_PATH")', f'"{HOME}"'))
edit("shell/plugins/panels/elsewhen/MiniGlobe.qml", ('Quickshell.env("STARLING_PATH")', f'"{HOME}"'))
edit("shell/Commons/Util.qml", ("  function childEnvPrefix() {\n    var prefix = [\n", f'  function childEnvPrefix() {{\n    var prefix = [\n      "{RUN}",\n'))

# --- the panels: the bar draws the button, and every command goes through starling-run
p = out / "shell/plugins/agents/Panel.qml"; t = p.read_text()
a = t.index("  BarIconButton {\n    id: button\n"); b = t.index("  KeyboardPanel {\n", a)
p.write_text(t[:a] + "  Item {\n    id: button\n    anchors.fill: parent\n    readonly property string text: \"\U000f16a3\"\n  }\n\n" + t[b:])

p = out / "shell/plugins/panels/elsewhen/Panel.qml"; t = p.read_text()
a = t.index("  BarIconButton {\n    id: button\n"); b = t.index("  KeyboardPanel {\n", a)
p.write_text(t[:a] + "  Item {\n    id: button\n    anchors.fill: parent\n    readonly property string text: \"\U000f01e7\"\n  }\n\n" + t[b:])
edit("shell/plugins/panels/elsewhen/Panel.qml",
     ('Util.execArgv(["starling-notification-send", title])', 'Util.execArgv(["notify-send", "-a", "Starling", title])'))
edit("shell/plugins/panels/elsewhen/Model.js",
     ('sudo -n /usr/bin/starling-apply-timezone "$1" && starling-shell -q starling.clock refresh', 'timedatectl set-timezone "$1"'))
for f in ("shell/plugins/agents/Panel.qml", "shell/plugins/agents/Main.qml", "shell/plugins/local-models/Models.qml"):
    p = out / f; t = p.read_text()
    t = re.sub(r'(command(?::| =) )\["(starling-|bash)', rf'\1["{RUN}", "\2', t)
    t = re.sub(r'^(\s*)\["(starling-agent-account-add)"', rf'\1["{RUN}", "\2"', t, flags=re.M)
    p.write_text(t)
(out / "shell/plugins/local-models/Shared.qml").write_text(
    "pragma Singleton\nimport QtQuick\n\n// One follower of local models for every bar\nQtObject {\n  property Item models: Models {}\n}\n")
(out / "shell/plugins/local-models/qmldir").write_text("Models 1.0 Models.qml\nsingleton Shared 1.0 Shared.qml\n")

# --- agents ask before they act. Omarchy starts them with their permission prompts off; Starling doesn't.
edit("bin/starling-agent",
     ("command=(opencode --auto)", "command=(opencode)"), ("command=(agy --dangerously-skip-permissions)", "command=(agy)"),
     ("command=(copilot --allow-all)", "command=(copilot)"), ("command=(crush --yolo)", "command=(crush)"),
     ("command=(claude --permission-mode auto)", "command=(claude)"), ("command=(grok --permission-mode bypassPermissions)", "command=(grok)"),
     ("codex --approve-for-me", "codex", 3), ("command=(cursor-agent --yolo --trust)", "command=(cursor-agent)"),
     ("hermes chat --yolo --tui", "hermes chat --tui"), ("command=(hermes --yolo)", "command=(hermes)"),
     ("command=(muse --approval-mode never)", "command=(muse)"), ("command=(omp --auto-approve)", "command=(omp)"),
     ("command=(kimi --yolo)", "command=(kimi)"), ("command=(qwen --yolo)", "command=(qwen)"))
t = (out / "bin/starling-agent").read_text()
t = re.sub(r" --(dangerously-[a-z-]+|yolo|auto-approve|allow-all(?:-tools)?|approve-for-me|auto|trust)\b(?=[ )\"'])", "", "\n".join(
    l if l.lstrip().startswith("#") else l for l in t.splitlines()) + "\n")
code = "\n".join(l for l in t.splitlines() if not l.lstrip().startswith("#"))
bad = re.findall(r"--(?:dangerously\S*|yolo|auto-approve|allow-all\S*|approve-for-me|trust|auto)\b|bypassPermissions|approval-mode never", code)
if bad: sys.exit(f"starling-agent still skips permission prompts: {bad}")
(out / "bin/starling-agent").write_text(t)
edit("bin/starling-agent", ("# Agents launched from the keybinding or menu run unattended, so each one starts\n# with its own spelling of \"don't stop to ask\". Pi and Ori have none to skip.\n",
     "# Each agent starts with its own permission prompts on (see build/agents/port.py).\n"))

# --- games: no Game Vibes studio here, so a plain page
t = (out / "bin/starling-agent-make").read_text(); a = t.index("game)\n"); b = t.index("*)\n", a)
t = t[:a] + '''game) prompt="Make me a new game. Ask me what kind I'd like, then build it as one self-contained page, ~/Games/<name>/index.html, with a title screen, pause, sound and a saved best score. Try it on your own desktop (the starling-desktop skill), then open it for me with xdg-open." ;;\n''' + t[b:]
t = t.replace("following the starling-make-plugin skill and enable it", "reading the starling skill first, and enable it").replace("following the starling-make-app skill and install it so it shows up in the app launcher", "reading the starling skill first, and add a launcher so it shows up in the menu")
(out / "bin/starling-agent-make").write_text(t)
# An install started from Omarchy's Quake console moves windows with hyprctl; here the agent just opens
t = (out / "bin/starling-default-agent").read_text()
a = t.index('if [[ $installing == "true" ]]; then\n  # The installer\'s own window'); b = t.index("# An install started from the Quake console")
c = t.index('if [[ $installing == "true" && ${installer#* }', b); d = t.index('elif [[ $installing == "true" ]]; then', c)
(out / "bin/starling-default-agent").write_text(t[:a] + "if" + t[d + 4:])
for p in (out / "default/applications").glob("*.desktop"):
    t = p.read_text(); t = re.sub(r"^Exec=(starling-\S+)", rf"Exec={RUN} \1", t, flags=re.M); t = re.sub(r"^X-Starling.*\n", "", t, flags=re.M); p.write_text(t)

# --- our versions, the local model engine, the icons
for p in (ours / "bin").iterdir(): shutil.copy(p, out / "bin" / p.name)
(out / "bin/starling-local-ai").symlink_to("../local-ai/starling-local-ai")
shutil.copytree(src / "icons", out / "icons")
for p in (out / "icons").iterdir(): p.rename(p.with_name(p.name.replace("omarchy", "starling")))
for p in [*(out / "bin").iterdir(), out / "local-ai/starling-local-ai"]: p.chmod(0o755) if not p.is_symlink() else None

# --- nothing may point at something that isn't there
have = {p.name for p in (out / "bin").iterdir()} | {"starling-run", "starling-tools", "starling-desktop"}
optional = {"starling-install-hermes-cli", "starling-install-openclaw-cli", "starling-launch-openclaw"}  # checked for before use
missing, left = {}, []
for p in out.rglob("*"):
    if not p.is_file() or p.name == "LICENSE" or "local-ai" in p.parts or "i18n" in p.parts: continue
    try: t = p.read_text()
    except UnicodeDecodeError: continue
    t = "\n".join(l for l in t.splitlines() if not re.match(r"\s*(#|//)", l))
    if re.search(r"\bomarchy", KEEP.sub("", t), re.I): left.append(str(p))
    if "hyprctl" in t or re.search(r"\bpacman\b", t) and p.name != "starling-models": left.append(f"{p} (Arch/Hyprland)")
    for c in re.findall(r"(?<![\w./@-])starling-[a-z0-9]+(?:-[a-z0-9]+)*(?![\w.-]*[./:])", t):
        if c not in have | optional and re.search(rf"(?:^|[\s\"'(;|&$]){c}(?:[\s\"');]|$)", t, re.M): missing.setdefault(c, set()).add(p.name)
for c, w in sorted(missing.items()): print(f"note: {c} mentioned in {', '.join(sorted(w))}")
if left: sys.exit("leftovers: " + ", ".join(left))
print(f"ported {sum(1 for _ in (out/'bin').iterdir())} commands")
