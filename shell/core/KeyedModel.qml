import QtQuick

// A list model of keys (an id, a name) that a list of things is kept in step
// with, instead of a new JS array each time it changes. Handing a list view a
// new array makes it throw away every row and build them all again, even when
// only their numbers changed; this only inserts what is new, removes what is
// gone and moves what changed places, so the rows that stay are kept. Each
// row looks its data up by its key in byKey, which holds the latest values.
//
// Usage:
//   KeyedModel { id: rows; items: DockerService.standaloneContainers; keyField: "id" }
//   Repeater { model: rows; delegate: ContainerRow { required property string key; cd: rows.byKey[key] ?? ({}) } }
ListModel {
    id: root

    // The things to show, each with a keyField that tells it apart.
    property var items: []
    property string keyField: "id"
    // The latest of each, by key.
    property var byKey: ({})

    // The keys as they are in the model, kept alongside so the model need
    // not be asked for each one.
    property var _keys: []

    onItemsChanged: {
        const map = {};
        const keys = [];
        for (const item of items ?? []) {
            const key = String(item[keyField]);
            if (key in map)
                continue; // the first of two with one key
            map[key] = item;
            keys.push(key);
        }
        _removeMissing(new Set(keys));
        // Between the two: rows on their way out never see their key gone,
        // and new ones find theirs.
        byKey = map;
        _place(keys);
    }

    function _removeMissing(want) {
        // From the end, so the indexes still hold.
        for (let i = _keys.length - 1; i >= 0; i--) {
            if (!want.has(_keys[i])) {
                remove(i);
                _keys.splice(i, 1);
            }
        }
    }
    function _place(keys) {
        for (let i = 0; i < keys.length; i++) {
            if (_keys[i] === keys[i])
                continue;
            const at = _keys.indexOf(keys[i], i + 1);
            if (at >= 0) {
                move(at, i, 1);
                _keys.splice(at, 1);
            } else {
                insert(i, {
                    key: keys[i]
                });
            }
            _keys.splice(i, 0, keys[i]);
        }
    }
}
