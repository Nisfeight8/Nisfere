#!/usr/bin/env bash
#
# style-check.sh: finds styling in the shell's modules that doesn't follow
# the Theme.
#
# The rule: every corner, outline and color comes from the Theme (and so
# from the shell style and the palette), never a number or a color written
# in place. A module may style things itself where the code isn't worth
# reusing; what is repeated belongs in a component in shell/core.
#
# By default it lists what breaks the rule, in shell/modules:
#
#   radius: 6   border.width: 2   strokeWidth: 2   a number, with or
#   without uiScale, also as one side of a condition (x ? 0 : 2)
#   "#1e1e2e"   "white"   Qt.rgba(0, 0, 0, 0.6)   a color not from the Theme
#   Theme.style.x   Theme.enableWidgetBorders   Theme.filledControls
#                   a module asking the style itself; the Theme has a value
#                   for it (Theme.wash, strongBorderWidth...) or a core
#                   component does it
#
# --all lists every line that styles something, Theme or not (corners,
# outlines, fills, hover colors, Theme.style), as a help to spot code that
# repeats and could become a component. It doesn't fail.
#
# Exceptions:
#   - a module that draws something no component could, such as a canvas,
#     a ring or the screen's border, says so near its top and is skipped:
#         // style-check: draws <what>
#   - one line that has to be as it is (black over a picture, which must
#     stay dark on any palette) ends with:
#         // style-check: ok <why>
# Comment lines are never counted.
#
# Usage:
#   ./style-check.sh [-v] [--all] [FILE or FOLDER...]
#     -v     each line, not only the counts
#
# Without --all it exits 1 while anything is left, so it can gate a commit.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

NUM='[0-9]+(\.[0-9]+)?([[:space:]]*\*[[:space:]]*[[:alnum:]_.]*uiScale)?[[:space:]]*(//.*)?$'
# A number as one side of a condition: "? 0 : 2", "? 5 : Theme.radius".
COND='[?:][[:space:]]*[1-9][0-9.]*([[:space:]]*\*[[:space:]]*[[:alnum:]_.]*uiScale)?[[:space:]]*($|:|//)'
HARDCODED="(^|[^.[:alnum:]_])radius:[[:space:]]*$NUM|(border\.width|strokeWidth):[[:space:]]*$NUM|((^|[^.[:alnum:]_])radius|border\.width|strokeWidth):[^/]*\?.*$COND|\"#[0-9a-fA-F]{3,8}\"|:[[:space:]]*\"(white|black|red|green|blue|gray|grey|yellow|orange|purple)\"|Qt\.rgba\([[:space:]]*[0-9.]+[[:space:]]*,[[:space:]]*[0-9.]+[[:space:]]*,[[:space:]]*[0-9.]+|Theme\.style\.|Theme\.(enableWidgetBorders|filledControls)([^[:alnum:]_]|$)"
ALL='(^|[^.[:alnum:]_])radius:|border\.(width|color)[[:space:]]*:|Theme\.style\.|Theme\.(tint|hoverFill|buttonFill|hoverText)\(|Qt\.tint\(|Theme\.(widgetBorderWidth|enableWidgetBorders|hoverBorderWidth|borderColor|cardColor)'
MARKER='^[[:space:]]*//[[:space:]]*style-check:[[:space:]]*draws'
LINE_OK='//[[:space:]]*style-check:[[:space:]]*ok'

verbose=0
all=0
targets=()
for arg in "$@"; do
    case "$arg" in
    -v) verbose=1 ;;
    --all) all=1 ;;
    *) targets+=("$arg") ;;
    esac
done
[[ ${#targets[@]} -eq 0 ]] && targets=(shell/modules)

if [[ $all -eq 1 ]]; then
    pattern="$ALL"
    what="styling lines"
else
    pattern="$HARDCODED"
    what="lines not from the Theme"
fi

total=0
files=0
skipped=()
report=()

while IFS= read -r -d '' file; do
    if head -n 20 "$file" | command grep -Eq "$MARKER"; then
        skipped+=("$file")
        continue
    fi
    # Matches that aren't comment lines or marked as fine.
    hits=$(command grep -nE "$pattern" "$file" | command grep -vE '^[0-9]+:[[:space:]]*//' | command grep -vE "$LINE_OK" || true)
    [[ -z "$hits" ]] && continue
    count=$(printf '%s\n' "$hits" | wc -l)
    total=$((total + count))
    files=$((files + 1))
    entry=$(printf '%5d  %s' "$count" "$file")
    if [[ $verbose -eq 1 ]]; then
        entry+=$'\n'"$(printf '%s\n' "$hits" | sed 's/^/         /')"
    fi
    report+=("$entry")
done < <(find "${targets[@]}" -name '*.qml' -print0 | sort -z)

if [[ ${#report[@]} -gt 0 ]]; then
    if [[ $verbose -eq 1 ]]; then
        printf '%s\n\n' "${report[@]}"
    else
        printf '%s\n' "${report[@]}" | sort -rn
    fi
fi

echo
echo "$total $what in $files files; ${#skipped[@]} files draw their own (style-check: draws)."
for f in "${skipped[@]}"; do
    echo "  skipped  $f"
done

[[ $all -eq 1 || $total -eq 0 ]]
