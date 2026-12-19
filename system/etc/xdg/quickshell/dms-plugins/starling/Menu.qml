import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modals.Common
import qs.Modules.Plugins

// The Starling menu. Entries: /usr/share/starling/menu.json, plus your own in ~/.config/starling/menu.json
PluginComponent {
    id: root

    property var tree: []
    property var trail: []          // the submenus we are inside, outermost first
    property string query: ""
    readonly property var here: trail.length ? trail[trail.length - 1] : null

    function parse(view) {
        try {
            const t = view.text();
            return t && t.trim() ? JSON.parse(t) : [];
        } catch (e) {
            console.warn("starling menu:", e.message);
            ToastService.showError("The Starling menu file has a mistake", e.message);
            return [];
        }
    }
    function rebuild() {
        tree = parse(systemFile).concat(parse(ownFile));
    }

    FileView {
        id: systemFile
        path: "/usr/share/starling/menu.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.rebuild()
    }
    FileView {
        id: ownFile
        path: Quickshell.env("HOME") + "/.config/starling/menu.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.rebuild()
    }

    function appRow(app) {
        return {
            label: app.name || "",
            hint: app.comment || app.genericName || "",
            image: app.icon || "",
            app: app
        };
    }
    function find(id, list) {
        for (const i of list) {
            if (i.id === id)
                return [i];
            const below = i.items ? find(id, i.items) : null;
            if (below)
                return [i].concat(below);
        }
        return null;
    }
    // 0 = no match. Whole label beats a word start, which beats anywhere, which beats keywords.
    function score(item, q) {
        const l = item.label.toLowerCase();
        if (l === q)
            return 100;
        if (l.startsWith(q))
            return 80;
        if (l.split(/[\s-]+/).some(w => w.startsWith(q) && !["the", "a", "an", "to", "of", "or", "and", "my", "from", "with"].includes(w)))
            return 60;
        if ((item.keys || "").split(" ").some(k => k.startsWith(q)))
            return 50;
        return q.length > 2 && l.includes(q) ? 30 : 0;
    }
    function search(q) {
        const hits = [];
        const walk = (list, parent) => {
            for (const i of list) {
                const s = score(i, q);
                if (s)
                    hits.push({
                        s: s,
                        row: Object.assign({}, i, {
                            hint: parent
                        })
                    });
                if (i.items)
                    walk(i.items, i.label);
            }
        };
        if (!here?.apps)
            walk(here?.items ?? tree, here?.label ?? "");
        hits.sort((a, b) => b.s - a.s);
        const apps = !here || here.apps ? AppSearchService.searchApplications(q).slice(0, here ? 40 : 6).map(appRow) : [];
        const strong = hits.filter(h => h.s >= 60).map(h => h.row);
        const weak = hits.filter(h => h.s < 60).map(h => h.row);
        return strong.concat(apps, weak);
    }
    readonly property var rows: {
        const q = query.trim().toLowerCase();
        if (q)
            return search(q);
        if (!here)
            return tree;
        if (here.apps)
            return AppSearchService.getVisibleApplications().map(appRow).sort((a, b) => a.label.localeCompare(b.label));
        return here.items;
    }

    function run(item) {
        if (!item)
            return;
        if (item.items || item.apps) {
            trail = trail.concat([item]);
            return;
        }
        if (item.confirm) {
            trail = trail.concat([
                {
                    label: item.label,
                    items: [
                        {
                            icon: "check",
                            label: item.confirm,
                            cmd: item.cmd,
                            term: item.term
                        },
                        {
                            icon: "close",
                            label: "Cancel",
                            back: true
                        }
                    ]
                }
            ]);
            return;
        }
        if (item.back) {
            trail = trail.slice(0, -1);
            return;
        }
        modal.close();
        if (item.app)
            SessionService.launchDesktopEntry(item.app);
        else if (item.term)
            Quickshell.execDetached(["xdg-terminal-exec", "bash", "-lc", item.term + "; echo; read -rsn1 -p 'Press any key to close'"]);
        else if (item.cmd)
            Quickshell.execDetached(["sh", "-c", item.cmd]);
    }
    function show(route) {
        const found = route && route !== "root" ? find(route, tree) : [];
        if (!found)
            return "NO_SUCH_MENU";
        query = "";
        trail = found;
        modal.open();
        return "OPEN";
    }

    Themes {
        id: themes
    }

    IpcHandler {
        target: "starling"

        function themes(): string {
            if (themes.opened)
                themes.hide();
            else
                themes.show();
            return "OK";
        }

        function menu(route: string): string {
            if (modal.shouldBeVisible) {
                modal.close();
                return "CLOSED";
            }
            return root.show(route);
        }
        // Your browser goes first in the dock, in place of any other browser there
        function browser(id: string): string {
            const all = ["org.mozilla.firefox", "brave-origin", "com.brave.Browser", "app.zen_browser.zen", "org.chromium.Chromium", "com.google.Chrome"];
            if (!all.includes(id))
                return "UNKNOWN";
            SessionData.setDockPins("dock", [id].concat(SessionData.getDockPins("dock").filter(p => !all.includes(p))));
            return "OK";
        }
        function state(): string {
            return JSON.stringify({
                open: modal.shouldBeVisible,
                at: root.trail.map(t => t.label),
                query: root.query,
                rows: root.rows.map(r => r.label)
            });
        }
    }

    DModal {
        id: modal

        layerNamespace: "dms:starling-menu"
        modalWidth: 460
        modalHeight: 560
        animationType: "fade"
        onDialogClosed: {
            root.trail = [];
            root.query = "";
        }

        content: Component {
            FocusScope {
                id: body
                anchors.fill: parent
                focus: true

                function back() {
                    if (root.trail.length)
                        root.trail = root.trail.slice(0, -1);
                    else
                        modal.close();
                }
                Component.onCompleted: Qt.callLater(() => search.forceActiveFocus())
                Connections {
                    target: modal
                    function onOpened() {
                        search.text = "";
                        list.currentIndex = 0;
                        search.forceActiveFocus();
                    }
                }
                Connections {
                    target: root
                    function onTrailChanged() {
                        search.text = "";
                        list.currentIndex = 0;
                    }
                }

                Row {
                    id: top
                    x: Theme.spacingM
                    y: Theme.spacingM
                    width: parent.width - Theme.spacingM * 2
                    spacing: Theme.spacingS

                    DActionButton {
                        id: backButton
                        visible: root.trail.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "arrow_back"
                        Accessible.name: "Back"
                        onClicked: body.back()
                    }
                    DTextField {
                        id: search
                        width: parent.width - (backButton.visible ? backButton.width + parent.spacing : 0)
                        focus: true
                        leftIconName: "search"
                        placeholderText: root.here ? root.here.label : "Search apps and actions"
                        hidePlaceholderOnFocus: false
                        onTextChanged: {
                            root.query = text;
                            list.currentIndex = 0;
                        }
                        onAccepted: root.run(root.rows[list.currentIndex])
                        Keys.priority: Keys.BeforeItem
                        Keys.onPressed: event => {
                            const ctrl = event.modifiers & Qt.ControlModifier;
                            const n = root.rows.length;
                            event.accepted = true;
                            if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J) || event.key === Qt.Key_Tab)
                                list.currentIndex = n ? (list.currentIndex + 1) % n : 0;
                            else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K) || event.key === Qt.Key_Backtab)
                                list.currentIndex = n ? (list.currentIndex + n - 1) % n : 0;
                            else if (event.key === Qt.Key_Escape || (event.key === Qt.Key_Backspace && text === "" && root.trail.length) || (event.key === Qt.Key_Left && text === ""))
                                body.back();
                            else if (event.key === Qt.Key_Right && text === "" && (root.rows[list.currentIndex]?.items || root.rows[list.currentIndex]?.apps))
                                root.run(root.rows[list.currentIndex]);
                            else
                                event.accepted = false;
                        }
                    }
                }

                DListView {
                    id: list
                    anchors.top: top.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.spacingM
                    clip: true
                    model: root.rows
                    currentIndex: 0
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool current: ListView.isCurrentItem
                        readonly property bool opens: !!(modelData.items || modelData.apps)

                        width: ListView.view.width
                        height: 46
                        radius: Theme.cornerRadius
                        color: current ? Theme.primaryContainer : mouse.containsMouse ? Theme.surfaceHover : "transparent"
                        Accessible.role: Accessible.MenuItem
                        Accessible.name: modelData.label

                        Image {
                            id: picture
                            visible: !!row.modelData.image
                            x: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 24
                            sourceSize: Qt.size(48, 48)
                            source: row.modelData.image ? Quickshell.iconPath(row.modelData.image, "application-x-executable") : ""
                        }
                        DIcon {
                            visible: !picture.visible
                            x: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            name: row.modelData.icon || "chevron_right"
                            size: 24
                            color: row.current ? Theme.primary : Theme.surfaceVariantText
                        }
                        StyledText {
                            id: label
                            x: Theme.spacingM * 2 + 24
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, parent.width - x - 40)
                            elide: Text.ElideRight
                            text: row.modelData.label
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceText
                        }
                        StyledText {
                            anchors.left: label.right
                            anchors.leftMargin: Theme.spacingM
                            anchors.right: parent.right
                            anchors.rightMargin: row.opens ? 36 : Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            visible: root.query !== "" && !!row.modelData.hint
                            text: row.modelData.hint || ""
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                        DIcon {
                            visible: row.opens
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevron_right"
                            size: 18
                            color: Theme.surfaceVariantText
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.run(row.modelData)
                        }
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: list.count === 0
                        text: "Nothing matches"
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeMedium
                    }
                }
            }
        }
    }
}
