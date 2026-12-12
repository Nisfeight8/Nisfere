pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Shared wrapper around Quickshell's DesktopEntries singleton:
//   1. Warm-up — touches DesktopEntries.applications once at shell
//      startup (Component.onCompleted), so the underlying .desktop file
//      scan/parse has already happened well before anything actually
//      needs it (e.g. before Overview's first open, which was
//      previously the first thing to trigger it, contributing to the
//      first-open icon-loading burst).
//   2. Memoized lookup — WorkspaceButton, OverviewWindow, and
//      SystemMonitorTool all independently call
//      DesktopEntries.heuristicLookup() for the same app classes.
//      Caching by class/appId avoids redoing that matching work
//      repeatedly across components.
//   3. toResultRow() — the single canonical mapping from a
//      DesktopEntry to the {id,title,subtitle,thumbnail,actions,action}
//      shape SearchResultRow expects. Used by both SearchProviders'
//      "apps" provider search() and AppLauncherPanel's browse-mode
//      list, so there's exactly one place that decides what an app
//      result row looks like (subtitle, favorite-star action, launch
//      behavior) instead of two independently-maintained copies.
Singleton {
    id: root

    property var _cache: ({})   // classOrName -> DesktopEntry | null

    function lookup(classOrName) {
        const key = classOrName ?? "";
        if (key === "")
            return null;
        if (root._cache.hasOwnProperty(key)) {
            return root._cache[key];
        }
        const entry = DesktopEntries.heuristicLookup(key);
        // Mutate in place — do NOT reassign root._cache to a new object.
        // This function runs as part of evaluating property bindings
        // (e.g. OverviewWindow's _iconPath), which read _cache. A
        // reassignment fires _cache's changed() signal, which
        // re-triggers evaluation of whatever binding is CURRENTLY
        // running mid-flight — a binding loop, evaluating itself while
        // still evaluating. Mutating the existing object's contents
        // doesn't touch the property reference itself, so no change
        // notification fires at all.
        root._cache[key] = entry ?? null;
        return entry ?? null;
    }

    property var _pathCache: ({})

    // Quickshell.iconPath() resolves an icon NAME (or absolute path) to
    // an Image source via theme lookup — also worth memoizing, since
    // many components request the SAME icon names repeatedly.
    //
    // Returns "" when the icon doesn't exist, so callers can show their
    // own placeholder instead of Qt's pink "missing texture" squares.
    // `fallbackName` (usually the desktop entry id) is tried second: some
    // apps point Icon= at a file that an update has since removed, while
    // the icon theme still has one under the app's id.
    // Failures are cached too, until the next desktop entry scan.
    function resolveIconPath(iconName, fallbackName) {
        const name = iconName || fallbackName || "";
        if (name === "")
            return "";
        const key = name + "\n" + (fallbackName ?? "");
        if (root._pathCache.hasOwnProperty(key)) {
            return root._pathCache[key];
        }
        let path = Quickshell.iconPath(name, true);
        if (path === "" && fallbackName)
            path = Quickshell.iconPath(fallbackName, true);
        // Mutate in place — same reasoning as _cache above, avoids a
        // binding-loop risk if this is ever called from inside a
        // property binding.
        root._pathCache[key] = path;
        return path;
    }

    // DesktopEntry -> SearchResultRow shape. `thumbnail` (not `icon`)
    // is used deliberately — apps have real icon file paths, not
    // Lucide icon names, and SearchResultRow renders `thumbnail` via
    // an actual rounded Image instead of a LucideIcon.
    function toResultRow(app) {
        return {
            id: "app-" + app.name,
            title: app.name,
            subtitle: (app.categories || [])[0] || "",
            icon: "app-window", // shown when there is no thumbnail
            thumbnail: root.resolveIconPath(app.icon, app.id),
            actions: [
                {
                    icon: AppUsageService.isFavorite(app.name) ? "star" : "star-off",
                    trigger: () => AppUsageService.toggleFavorite(app.name)
                }
            ],
            action: () => {
                app.execute();
                AppUsageService.recordLaunch(app.name);
            }
        };
    }

    // Emitted once after every scan (startup, app installed or removed).
    // Drops failed lookups and entries that no longer exist. Reassigning
    // is safe here, outside of any binding, and re-evaluates the users.
    Connections {
        target: DesktopEntries

        function onApplicationsChanged() {
            root._pathCache = {};
            root._cache = {};
        }
    }

    Component.onCompleted: {
        // Just touching .values triggers Quickshell's own internal scan
        // if it hasn't happened yet — we don't need the result here.
        DesktopEntries.applications.values;
    }
}
