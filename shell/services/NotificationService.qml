pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.services

Singleton {
    id: root

    property bool dndEnabled: false

    // ── Image cache (for notifications sent with raw pixmap data instead
    //    of a file path — e.g. anything using the image-data hint) ──────
    readonly property string imageCacheDir: Paths.cacheFile("notif-images")

    Process {
        command: ["mkdir", "-p", root.imageCacheDir]
        running: true
    }

    function deleteCachedImage(notifData) {
        if (!notifData || !notifData.nImage)
            return;
        const prefix = "file://" + root.imageCacheDir + "/";
        if (notifData.nImage.startsWith(prefix)) {
            const path = notifData.nImage.substring("file://".length);
            Quickshell.execDetached(["rm", "-f", path]);
        }
    }

    Component {
        id: imageCacherComp

        QtObject {
            id: cacher

            property string sourceUrl: ""
            property string cacheDir: ""
            property bool grabbed: false

            signal done(string path)

            property PanelWindow win: PanelWindow {
                implicitWidth: 128
                implicitHeight: 128
                color: "transparent"
                mask: Region {}
                visible: true

                Image {
                    id: img
                    width: 128
                    height: 128
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    opacity: 0
                    source: cacher.sourceUrl

                    function tryGrab() {
                        if (cacher.grabbed)
                            return;
                        if (status === Image.Error) {
                            cacher.grabbed = true;
                            cacher.done("");
                            return;
                        }
                        if (status !== Image.Ready || width < 1 || height < 1)
                            return;

                        cacher.grabbed = true;
                        const fileName = cacher.cacheDir + "/" + Date.now() + "-" + Math.floor(Math.random() * 100000) + ".png";
                        grabToImage(function (result) {
                            const ok = result && result.saveToFile(fileName);
                            cacher.done(ok ? ("file://" + fileName) : "");
                        });
                    }

                    onStatusChanged: tryGrab()
                    onWidthChanged: tryGrab()
                    onHeightChanged: tryGrab()
                }
            }

            // Safety net: if for whatever reason we never manage to grab
            // (bad handle, window never maps, etc.) don't leave the
            // notification stuck waiting forever.
            property Timer giveUpTimer: Timer {
                interval: 800
                running: true
                onTriggered: {
                    if (!cacher.grabbed) {
                        cacher.grabbed = true;
                        cacher.done("");
                    }
                }
            }
        }
    }

    property FileView historyFile: FileView {
        blockLoading: true
        path: Paths.cacheFile(Compositor.nested ? "notifications-nested.json" : "notifications.json")

        adapter: JsonAdapter {
            id: jsonAdapter

            property var savedNotifications: []
        }

        onAdapterUpdated: writeAdapter()
        onLoaded: {
            if (jsonAdapter.savedNotifications) {
                root.notifications = jsonAdapter.savedNotifications.map(n => {
                    n.rawObj = null;
                    n.uid = n.uid || root.newUid();
                    // In-memory image handles die with the old process.
                    if (n.nImage && n.nImage.startsWith("image://qsimage"))
                        n.nImage = "";
                    return n;
                });
            }
        }
    }
    property var notifications: []

    // Server ids restart at 1 every session, so they can't identify
    // entries that were restored from the history file.
    function newUid() {
        return Date.now() + "-" + Math.floor(Math.random() * 1e9);
    }

    // Turns an icon/image value from a notification (theme icon name,
    // absolute path or URL) into an Image source, "" if there is none.
    function resolveImage(value) {
        if (!value)
            return "";
        const themed = "image://icon/";
        if (value.startsWith(themed) && !value.includes("?"))
            value = value.substring(themed.length);
        if (value.includes("://"))
            return value;
        if (value.startsWith("/"))
            return "file://" + value;
        return Quickshell.iconPath(value, true);
    }

    // The notification's own picture first, then the app icon.
    function imageFor(notif) {
        if (!notif)
            return "";
        return resolveImage(notif.nImage) || resolveImage(notif.nAppIcon);
    }

    // True for a real picture (avatar, album art), false for icons.
    // Goes by the resolved source: pictures sent as a file path arrive as
    // "image://icon//path", the same prefix theme icons have.
    function hasPicture(notif) {
        const source = notif ? resolveImage(notif.nImage) : "";
        if (source === "" || source.startsWith("image://icon/"))
            return false;
        return !/\/(icons|pixmaps)\/|\.svgz?$/i.test(source);
    }

    property NotificationServer server: NotificationServer {
        actionsSupported: true
        // Without this, apps see no image support and don't send one.
        imageSupported: true

        onNotification: notification => {
            notification.tracked = true;
            const appName = notification.appName || "System";

            // Wire up close handling immediately so we don't miss a fast
            // close/replace that happens while an image is being cached.
            root.bindClose(notification, appName);

            const rawImage = notification.image;

            function finishNotification(resolvedImage) {
                const existingIndex = root.findIndex(notification, appName);
                const timeToUse = (existingIndex >= 0) ? root.notifications[existingIndex].timeReceived : Qt.formatTime(new Date(), "HH:mm");

                const isCritical = notification.hints && notification.hints.urgency === 2;

                if (existingIndex >= 0) {
                    // Replacing an existing notif — clean up its old cached
                    // image if it had a different one, so updates (e.g. a
                    // media player swapping album art) don't leak files.
                    const old = root.notifications[existingIndex];
                    if (old.nImage !== resolvedImage)
                        root.deleteCachedImage(old);
                }

                const notif = {
                    uid: (existingIndex >= 0) ? root.notifications[existingIndex].uid : root.newUid(),
                    notifId: notification.id,
                    nAppName: appName,
                    nAppIcon: notification.appIcon,
                    nSummary: notification.summary,
                    nBody: notification.body,
                    nImage: resolvedImage,
                    timeReceived: timeToUse,
                    isCritical: isCritical,
                    actions: notification.actions,
                    rawObj: notification
                };

                if (existingIndex >= 0) {
                    root.notifications[existingIndex] = notif;
                } else {
                    root.notifications.unshift(notif);
                }

                root.notificationsChanged();
                root.saveHistory();

                // Critical ones (a battery about to run out) show even in
                // Do Not Disturb.
                if ((!root.dndEnabled || isCritical) && !notification.lastGeneration) {
                    root.showPopup(notif);
                }
            }

            if (rawImage && rawImage.startsWith("image://") && !rawImage.startsWith("image://icon/")) {
                // Raw pixmap handle (image-data hint) — bake it to a real
                // file before it can go stale, then proceed.
                const cacher = imageCacherComp.createObject(root, {
                    sourceUrl: rawImage,
                    cacheDir: root.imageCacheDir
                });
                cacher.done.connect(path => {
                    cacher.destroy();
                    finishNotification(path || rawImage);
                });
            } else {
                // Already a real path, or a stable themed-icon reference —
                // nothing to cache.
                finishNotification(rawImage);
            }
        }
    }

    signal showPopup(var notifData)

    function bindClose(notification, appName) {
        notification.closed.connect(() => {
            const index = root.notifications.findIndex(n => n.rawObj === notification);
            if (index >= 0) {
                root.deleteCachedImage(root.notifications[index]);
                root.notifications.splice(index, 1);
                root.notificationsChanged();
                root.saveHistory();
            }
        });
    }
    function clearAll() {
        dismissMany(root.notifications);
    }
    function dismissMany(items) {
        // Take them off the list first: dismissing fires the closed
        // handler, which would otherwise modify it during the loop.
        root.notifications = root.notifications.filter(n => !items.includes(n));
        items.forEach(item => {
            deleteNotif(item);
            root.deleteCachedImage(item);
        });
        root.saveHistory();
    }
    function deleteNotif(notifData) {
        if (notifData.rawObj) {
            try {
                notifData.rawObj.dismiss();
            } catch (e) {
                console.log("OS Notification already destroyed, cleaning up local list...");
            }
        }
    }
    function dismissNotification(notifData) {
        deleteNotif(notifData)

        let idx = root.notifications.findIndex(n => n.uid === notifData.uid);
        if (idx >= 0) {
            root.deleteCachedImage(root.notifications[idx]);
            root.notifications.splice(idx, 1);
            root.notificationsChanged();
            root.saveHistory();
        }
    }
    function findIndex(notification, appName) {
        // rawObj: only entries from this session have a meaningful id.
        let idx = root.notifications.findIndex(n => n.rawObj && n.notifId === notification.id && n.nAppName === appName);
        if (idx >= 0)
            return idx;
        return root.notifications.findIndex(n => n.nAppName === appName && n.nSummary === notification.summary && n.nBody === notification.body);
    }
    function saveHistory() {
        const serializable = root.notifications.map(function (item) {
            return {
                uid: item.uid,
                notifId: item.notifId,
                nAppName: item.nAppName,
                nAppIcon: item.nAppIcon,
                nSummary: item.nSummary,
                nBody: item.nBody,
                nImage: item.nImage,
                timeReceived: item.timeReceived,
                isCritical:   item.isCritical
            };
        });

        jsonAdapter.savedNotifications = serializable;
    }
    function toggleDnd() {
        root.dndEnabled = !root.dndEnabled;
    }
}