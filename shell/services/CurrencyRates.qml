pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Exchange rates for the launcher's calculator: the European Central Bank's
// daily rates, from frankfurter.dev (free, no key, nothing sent but the
// request). Fetched only once a currency is asked for, then kept a day in
// ~/.cache/nisfere/rates.json; an old copy is used when offline.
Singleton {
    id: root

    // { EUR: 1, USD: 1.04, ... }, or null until loaded.
    property var rates: null
    property string date: ""
    readonly property bool loading: _fetch.running

    function ensure() {
        if (rates === null && !_fetch.running)
            _fetch.running = true;
    }

    property Process _fetch: Process {
        command: ["sh", "-c", `
            dir="$1"; file="$dir/rates.json"
            mkdir -p "$dir"
            if [ -z "$(find "$file" -mmin -1440 2>/dev/null)" ]; then
                curl -sfL --max-time 10 "https://api.frankfurter.dev/v1/latest?base=EUR" -o "$file.part" && mv "$file.part" "$file"
                rm -f "$file.part"
            fi
            cat "$file" 2>/dev/null`, "sh", Paths.cache]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const rates = Object.assign({}, data.rates);
                    rates[data.base ?? "EUR"] = 1;
                    root.date = data.date ?? "";
                    root.rates = rates;
                } catch (e) {
                    console.warn("CurrencyRates: no rates", e);
                }
            }
        }
    }
}
