pragma Singleton
import QtQuick
import qs.services

// Material 3 motion tokens — durations and easing curves.
// These are the standard M3 motion-system constants (publicly documented
// spec numbers, not creative content) — reimplemented here as our own
// singleton so `Anim`/`AnimColor` can reference them.
QtObject {
    id: root

    // Each style has its own pace and bounce (templates/motion.json), and the user
    // can speed everything up or turn it off. Read straight from the state:
    // StyleSettings animates itself with these.
    readonly property var _motion: Styles.motionOf(ThemeState.shell.style)
    readonly property string _bounce: _motion.bounce
    readonly property bool enabled: ThemeState.shared.animationsEnabled ?? true
    readonly property real _factor: enabled ? _motion.time / Math.max(0.1, ThemeState.shared.animationSpeed ?? 1) : 0

    function _ms(normal) {
        return Math.round(normal * _factor);
    }

    // ── Durations (ms) ───────────────────────────────────────────
    readonly property int durationSmall: _ms(200)
    readonly property int durationNormal: _ms(400)
    readonly property int durationLarge: _ms(600)
    readonly property int durationExtraLarge: _ms(1000)

    readonly property int durationFastSpatial: _ms(350)
    readonly property int durationDefaultSpatial: _ms(400)
    readonly property int durationSlowSpatial: _ms(650)

    // Closing a drawer/popup: shorter than opening and accelerating, so
    // it leaves right away instead of creeping through a long tail.
    readonly property int durationSpatialExit: _ms(250)

    // Where what opens over the whole screen comes from: its scale there, and
    // how far below its place, in heights of the screen.
    readonly property real overlayScale: _motion.overlay.scale
    readonly property real overlayRise: _motion.overlay.rise

    // Widgets/rows that resize to fit their content.
    readonly property int durationResize: _ms(250)

    // Quick position slides that need to feel more immediate than the
    // general Spatial family (which starts at 350ms) — e.g. a toggle
    // switch's knob. Reuses curveStandardDecel below rather than a new
    // curve: same pure-decelerate character, just faster.
    readonly property int durationFastToggle: _ms(200)

    // Buttons that shrink while pressed and grow under the pointer.
    readonly property int durationPress: _ms(_bounce === "lots" ? 350 : 150)

    // One turn of a spinner. It shows that something is running, so it
    // never speeds up or stops.
    readonly property int durationSpin: 1000

    readonly property int durationFastEffects: _ms(150)
    readonly property int durationDefaultEffects: _ms(200)
    readonly property int durationSlowEffects: _ms(300)

    // Value-reveal animations (gauges, charts, sparklines filling in
    // to a new value) — not a spatial move, not a pure opacity/color
    // effect, so it gets its own bucket rather than being squeezed
    // into either. First introduced for CircularGauge's animatedValue.
    readonly property int durationDataReveal: _ms(800)

    // ── Curves — control points for Easing.BezierSpline ──────────
    // Single-segment curves: [c1x, c1y, c2x, c2y, endx, endy]
    // Multi-segment (emphasized): two segments concatenated (12 values)
    readonly property var curveStandard: [0.2, 0, 0, 1, 1, 1]
    readonly property var curveStandardAccel: [0.3, 0, 1, 1, 1, 1]
    readonly property var curveStandardDecel: [0, 0, 0, 1, 1, 1]

    readonly property var curveEmphasized: [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82, 0.25, 1, 1, 1]
    readonly property var curveEmphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
    readonly property var curveEmphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]

    // Points above 1 go past the target and come back.
    readonly property var curveFastSpatial: _bounce === "none" ? curveStandardDecel : [0.42, 1.67, 0.21, 0.9, 1, 1]
    readonly property var curveDefaultSpatial: _bounce === "lots" ? [0.38, 1.21, 0.22, 1, 1, 1] : [0.38, 1, 0.22, 1, 1, 1]
    readonly property var curveFastToggle: _bounce === "lots" ? [0.34, 1.4, 0.5, 1, 1, 1] : curveStandardDecel
    readonly property var curvePress: _bounce === "lots" ? [0.34, 1.8, 0.5, 1, 1, 1] : curveFastEffects
    // Opening a panel. Never past the target: it would come off its edge.
    readonly property var curveOpen: _motion.panels
    // What opens over the whole screen: as the windows of the style do.
    readonly property var curveOverlay: _motion.windows
    readonly property var curveSlowSpatial: [0.39, 1.29, 0.35, 0.98, 1, 1]

    readonly property var curveFastEffects: [0.31, 0.94, 0.34, 1, 1, 1]
    readonly property var curveDefaultEffects: [0.34, 0.8, 0.34, 1, 1, 1]
    readonly property var curveSlowEffects: [0.34, 0.88, 0.34, 1, 1, 1]
}
