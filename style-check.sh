#!/usr/bin/env bash
#
# style-check.sh: lists where the shell's modules style things themselves.
#
# The rule: a component's look (corners, outlines, fills, hover colors, what
# each shell style changes) lives in shell/core, and modules only use core
# components. So in shell/modules none of these should appear:
#
#   radius:  border.width/color:  Theme.style.*
#   Theme.tint/hoverFill/buttonFill/hoverText()  Qt.tint()
#   Theme.widgetBorderWidth/enableWidgetBorders/hoverBorderWidth
#   Theme.borderColor/cardColor
#
# A module that draws something no component could, such as a canvas, a
# ring or the screen's border, says so near its top with a line like
#
#   // style-check: draws <what, and why no core component fits>
#
# and is skipped. Comment lines are never counted.
#
# Usage:
#   ./style-check.sh            files with styling, most first, and a total
#   ./style-check.sh -v         the same with each line
#   ./style-check.sh -v FILE..  only these files or folders
#
# Exits 1 while anything is left, so it can gate a commit later on.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

PATTERN='(^|[^.[:alnum:]_])radius:|border\.(width|color)[[:space:]]*:|Theme\.style\.|Theme\.(tint|hoverFill|buttonFill|hoverText)\(|Qt\.tint\(|Theme\.(widgetBorderWidth|enableWidgetBorders|hoverBorderWidth|borderColor|cardColor)'
MARKER='^[[:space:]]*//[[:space:]]*style-check:[[:space:]]*draws'

verbose=0
if [[ "${1:-}" == "-v" ]]; then
    verbose=1
    shift
fi
targets=("$@")
[[ ${#targets[@]} -eq 0 ]] && targets=(shell/modules)

total=0
files=0
skipped=()
report=()

while IFS= read -r -d '' file; do
    if head -n 20 "$file" | command grep -Eq "$MARKER"; then
        skipped+=("$file")
        continue
    fi
    # Line numbers of matches that aren't comment lines.
    hits=$(command grep -nE "$PATTERN" "$file" | command grep -vE '^[0-9]+:[[:space:]]*//' || true)
    [[ -z "$hits" ]] && continue
    count=$(printf '%s\n' "$hits" | wc -l)
    total=$((total + count))
    files=$((files + 1))
    report+=("$(printf '%5d  %s' "$count" "$file")")
    if [[ $verbose -eq 1 ]]; then
        report[-1]+=$'\n'"$(printf '%s\n' "$hits" | sed 's/^/         /')"
    fi
done < <(find "${targets[@]}" -name '*.qml' -print0 | sort -z)

if [[ ${#report[@]} -gt 0 ]]; then
    if [[ $verbose -eq 1 ]]; then
        printf '%s\n\n' "${report[@]}"
    else
        printf '%s\n' "${report[@]}" | sort -rn
    fi
fi

echo
echo "$total styling lines in $files files; ${#skipped[@]} files draw their own (style-check: draws)."
for f in "${skipped[@]}"; do
    echo "  skipped  $f"
done

[[ $total -eq 0 ]]
