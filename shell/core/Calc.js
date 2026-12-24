.pragma library

// The launcher's calculator: arithmetic and unit or currency conversion,
// parsed here by hand, never passed to eval.
//
//   12*7          84            3,5 * 2       7 (a comma between digits is a
//   2^10          1024                         decimal point)
//   sqrt(2)*pi    4.44288…      2(3+4)        14 (a number before a bracket
//   10 km to mi   6.21371 mi                   or a name multiplies)
//   100 f in c    37.7778 °C    50 usd to eur  (with rates, see compute)
//
// Operators + - * / ^ (and × ÷ **), brackets, the functions in _functions
// and the constants pi and e.

const _functions = {
    sqrt: Math.sqrt,
    cbrt: Math.cbrt,
    abs: Math.abs,
    round: Math.round,
    floor: Math.floor,
    ceil: Math.ceil,
    ln: Math.log,
    log: Math.log10,
    log2: Math.log2,
    exp: Math.exp,
    sin: Math.sin,
    cos: Math.cos,
    tan: Math.tan,
    asin: Math.asin,
    acos: Math.acos,
    atan: Math.atan
};
const _constants = {
    pi: Math.PI,
    "π": Math.PI,
    e: Math.E
};

function _tokenize(text) {
    const s = text.replace(/(\d),(\d)/g, "$1.$2").replace(/\*\*/g, "^").replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-");
    const tokens = [];
    let i = 0;
    while (i < s.length) {
        const c = s[i];
        if (/\s/.test(c)) {
            i++;
            continue;
        }
        const num = s.slice(i).match(/^(\d+\.?\d*|\.\d+)(e[+-]?\d+)?/i);
        if (num) {
            tokens.push({
                kind: "num",
                value: parseFloat(num[0])
            });
            i += num[0].length;
            continue;
        }
        const name = s.slice(i).match(/^([a-zA-Z_]\w*|π)/);
        if (name) {
            tokens.push({
                kind: "name",
                value: name[0].toLowerCase()
            });
            i += name[0].length;
            continue;
        }
        if ("+-*/^()".includes(c)) {
            tokens.push({
                kind: "op",
                value: c
            });
            i++;
            continue;
        }
        return null;
    }
    return tokens;
}

// Recursive descent over the tokens; throws on anything it doesn't know.
function _parse(tokens) {
    let pos = 0;
    const peek = () => tokens[pos];
    const isOp = v => peek() && peek().kind === "op" && peek().value === v;

    function expression() {
        let value = term();
        while (isOp("+") || isOp("-")) {
            const op = tokens[pos++].value;
            const right = term();
            value = op === "+" ? value + right : value - right;
        }
        return value;
    }
    function term() {
        let value = unary();
        while (true) {
            if (isOp("*") || isOp("/")) {
                const op = tokens[pos++].value;
                const right = unary();
                value = op === "*" ? value * right : value / right;
            } else if (peek() && (peek().kind === "name" || isOp("("))) {
                // 2pi, 2(3+4), 2 sqrt(9)
                value *= unary();
            } else {
                return value;
            }
        }
    }
    function unary() {
        if (isOp("-")) {
            pos++;
            return -unary();
        }
        if (isOp("+")) {
            pos++;
            return unary();
        }
        return power();
    }
    function power() {
        const base = primary();
        if (isOp("^")) {
            pos++;
            return Math.pow(base, unary());
        }
        return base;
    }
    function primary() {
        const t = tokens[pos++];
        if (!t)
            throw "end";
        if (t.kind === "num")
            return t.value;
        if (t.kind === "op" && t.value === "(") {
            const value = expression();
            if (!isOp(")"))
                throw "bracket";
            pos++;
            return value;
        }
        if (t.kind === "name") {
            if (_functions[t.value] && isOp("(")) {
                pos++;
                const arg = expression();
                if (!isOp(")"))
                    throw "bracket";
                pos++;
                return _functions[t.value](arg);
            }
            if (t.value in _constants)
                return _constants[t.value];
        }
        throw "unknown";
    }

    const value = expression();
    if (pos !== tokens.length)
        throw "trailing";
    return value;
}

// The value of an expression, or null when it isn't one.
function evaluate(text) {
    const tokens = _tokenize(text);
    if (!tokens || tokens.length === 0)
        return null;
    try {
        const value = _parse(tokens);
        return Number.isFinite(value) ? value : null;
    } catch (e) {
        return null;
    }
}

// Worth showing among other results: something was worked out, not just a
// number typed (a year, a port) or a word that happens to be a constant.
function looksLikeMath(text) {
    const tokens = _tokenize(text);
    if (!tokens)
        return false;
    return tokens.some(t => (t.kind === "op" && t.value !== "(" && t.value !== ")") || (t.kind === "name" && _functions[t.value]));
}

// The currencies the European Central Bank publishes daily rates for.
const currencies = ["AUD", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP", "HKD", "HUF", "IDR", "ILS", "INR", "ISK", "JPY", "KRW", "MXN", "MYR", "NOK", "NZD", "PHP", "PLN", "RON", "SEK", "SGD", "THB", "TRY", "USD", "ZAR"];

// ── Units ────────────────────────────────────────────────────────────
// Each unit: its kind and how many of the kind's base unit it is.
// Temperatures have their own formulas below.
const _units = {
    // length, in metres
    mm: ["length", 0.001], cm: ["length", 0.01], m: ["length", 1], km: ["length", 1000],
    in: ["length", 0.0254], inch: ["length", 0.0254], ft: ["length", 0.3048], feet: ["length", 0.3048],
    yd: ["length", 0.9144], mi: ["length", 1609.344], mile: ["length", 1609.344], miles: ["length", 1609.344],
    // mass, in kilograms
    mg: ["mass", 1e-6], g: ["mass", 0.001], kg: ["mass", 1], t: ["mass", 1000],
    oz: ["mass", 0.028349523125], lb: ["mass", 0.45359237], lbs: ["mass", 0.45359237],
    // volume, in litres
    ml: ["volume", 0.001], cl: ["volume", 0.01], l: ["volume", 1], gal: ["volume", 3.785411784],
    // time, in seconds
    ms: ["time", 0.001], s: ["time", 1], sec: ["time", 1], min: ["time", 60], h: ["time", 3600],
    hr: ["time", 3600], d: ["time", 86400], day: ["time", 86400], days: ["time", 86400], week: ["time", 604800], weeks: ["time", 604800],
    // speed, in metres per second
    "km/h": ["speed", 1 / 3.6], kmh: ["speed", 1 / 3.6], kph: ["speed", 1 / 3.6], mph: ["speed", 0.44704], "m/s": ["speed", 1],
    // data, in bytes
    b: ["data", 1], kb: ["data", 1e3], mb: ["data", 1e6], gb: ["data", 1e9], tb: ["data", 1e12],
    kib: ["data", 1024], mib: ["data", 1048576], gib: ["data", 1073741824], tib: ["data", 1099511627776],
    // temperature
    c: ["temp"], "°c": ["temp"], f: ["temp"], "°f": ["temp"], k: ["temp"]
};
const _unitLabels = {
    c: "°C", "°c": "°C", f: "°F", "°f": "°F", k: "K", kb: "KB", mb: "MB", gb: "GB", tb: "TB",
    kib: "KiB", mib: "MiB", gib: "GiB", tib: "TiB", b: "B", kmh: "km/h", kph: "km/h"
};

function _toCelsius(value, unit) {
    if (unit === "f" || unit === "°f")
        return (value - 32) * 5 / 9;
    if (unit === "k")
        return value - 273.15;
    return value;
}
function _fromCelsius(value, unit) {
    if (unit === "f" || unit === "°f")
        return value * 9 / 5 + 32;
    if (unit === "k")
        return value + 273.15;
    return value;
}

// "10 km to mi", "100 f in c", "5 gb σε mb", "50 usd to eur" (with rates:
// { EUR: 1, USD: 1.04, ... }, any base). null when it isn't a conversion;
// { needsRates: true } when it is between currencies and rates are missing.
function convert(text, rates) {
    const m = text.trim().match(/^(.+?)\s*([a-zA-Z°][a-zA-Z°\/]*)\s+(?:to|in|as|σε|se)\s+([a-zA-Z°][a-zA-Z°\/]*)$/i);
    if (!m)
        return null;
    const amount = evaluate(m[1]);
    if (amount === null)
        return null;
    const from = m[2].toLowerCase();
    const to = m[3].toLowerCase();

    const a = _units[from], b = _units[to];
    if (a && b && a[0] === b[0]) {
        const value = a[0] === "temp" ? _fromCelsius(_toCelsius(amount, from), to) : amount * a[1] / b[1];
        return {
            value: value,
            unit: _unitLabels[to] ?? to
        };
    }

    // Currencies: the ones the ECB publishes, which is what the rates are.
    if (currencies.includes(from.toUpperCase()) && currencies.includes(to.toUpperCase())) {
        if (!rates)
            return {
                needsRates: true
            };
        const rf = rates[from.toUpperCase()], rt = rates[to.toUpperCase()];
        if (rf === undefined || rt === undefined)
            return null;
        return {
            value: amount * rt / rf,
            unit: to.toUpperCase(),
            currency: true
        };
    }
    return null;
}

// Short and exact enough to read and to paste: up to 10 significant
// digits, no trailing zeros, money in two decimals.
function format(value, currency) {
    if (currency)
        return value.toFixed(2);
    if (Number.isInteger(value) && Math.abs(value) < 1e15)
        return String(value);
    const text = String(parseFloat(value.toPrecision(10)));
    return text;
}
