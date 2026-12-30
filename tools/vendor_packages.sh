#!/usr/bin/env bash
# ORIGINAL: the list of upstream's package files this repository holds (S13SLICE4, audit D-1671 item 3) — no swipl-devel counterpart.
# tools/vendor_packages.sh — writes and checks tools/package_blobs.txt: every file under packages/ (packages/plunit has its own
# list, tools/plunit_blobs.txt) that is a byte-identical copy of a file of the pinned upstream tree, as `git ls-tree -r` lists it there.
#
#   tools/vendor_packages.sh manifest < ROWS    print the list for ROWS, one per line: `<upstream path>`, or `<upstream path><TAB><path here>`
#                                               for a file that lies at another path here (dterm.sh then exempts it at that path only)
#   tools/vendor_packages.sh check              the committed list, line for line, is what upstream's tree gives for its own rows
#                                               (exit 0 equal, 1 it differs, 3 no upstream checkout: nothing was compared)
#   tools/vendor_packages.sh take PACKAGE COMMIT [PATH...]
#                                               the files of packages/PACKAGE that are upstream's copies here, at a later COMMIT of the package
#                                               (and new ones, PATH relative to the package): written byte for byte, their rows and the
#                                               package's SUBMODULE line brought to it. The pin stays, so `check` and the test of the list name
#                                               the package until the pin moves. A copy without a row is printed: test/test_vendored_packages.jl
#                                               (_VK_NOROW) holds its blob id. No other command writes a file under packages/.
#
# The commit is `commit:` of vendor/swipl-devel/PIN, the one the vendored files were copied from (tools/SWIPL_VERSION's in a tree without that
# file, as tools/githooks/dterm.sh reads it), each package's commit the gitlink of that commit. The checkout is
# LOGICKERNEL_UPSTREAM_SWIPL_DEVEL or ~/dev-zone/swipl-devel, with its submodules. The list's readers: test/test_vendored_packages.jl
# (each file here is its blob, and the list is upstream's tree) and tools/githooks/dterm.sh, which pins the list's SHA-256
# (D0164_LIST_SHA256): after a change of the list, that pin changes too.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
list="$root/tools/package_blobs.txt"
up="${LOGICKERNEL_UPSTREAM_SWIPL_DEVEL:-$HOME/dev-zone/swipl-devel}"
pinfile="$root/vendor/swipl-devel/PIN"
[ -e "$pinfile" ] || pinfile="$root/tools/SWIPL_VERSION"
pin="$(sed -n 's/^commit: \([0-9a-f]*\)$/\1/p' "$pinfile")"
[ "${#pin}" = 40 ] || { echo "vendor_packages: no commit in ${pinfile#"$root/"}" >&2; exit 2; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# manifest — ROWS on stdin, the list on stdout; a row whose upstream path is not in the pinned tree is an error
manifest() {
    LC_ALL=C sort -u > "$work/rows"
    [ -s "$work/rows" ] || { echo "vendor_packages: no rows" >&2; return 2; }
    : > "$work/tree"
    : > "$work/links"
    local p id
    while read -r p; do
        id="$(git -C "$up" ls-tree "$pin" "packages/$p" | awk '$2 == "commit" { print $3 }')"
        [ -n "$id" ] || { echo "vendor_packages: packages/$p is no submodule of $pin" >&2; return 2; }
        echo "# SUBMODULE packages/$p $id" >> "$work/links"
        git -C "$up/packages/$p" ls-tree -r "$id" | sed "s|	|	packages/$p/|" >> "$work/tree"
    done < <(cut -d/ -f2 "$work/rows" | LC_ALL=C sort -u)
    echo "# SWI-Prolog/swipl-devel $pin — the upstream files of packages/ this repository holds, byte for byte, as \`git ls-tree -r\` lists"
    echo "# them in the package commits below (the submodules of that commit): mode, type, blob id, upstream's path, which is the path here too. A line"
    echo "# with a second path is a file that lies at that path here. Written by tools/vendor_packages.sh; read by test/test_vendored_packages.jl"
    echo "# and by tools/githooks/dterm.sh, which pins this file's SHA-256."
    cat "$work/links"
    awk -F'\t' 'NR == FNR { at[$2] = $1; next }
        !($1 in at) { print "vendor_packages: not in the pinned tree: " $1 > "/dev/stderr"; bad = 1; next }
        { print at[$1] "\t" $0 }
        END { exit bad }' "$work/tree" "$work/rows"
}

# take PACKAGE COMMIT [PATH...]
take() {
    local pkg="$1" want="$2" sub="$up/packages/$1" old id p up_path here blob now mode
    shift 2
    id="$(git -C "$sub" rev-parse --verify -q "$want^{commit}")" || { echo "vendor_packages: packages/$pkg has no commit $want" >&2; return 2; }
    old="$(sed -n "s|^# SUBMODULE packages/$pkg \([0-9a-f]*\)\$|\1|p" "$list")"
    [ "${#old}" = 40 ] || { echo "vendor_packages: packages/$pkg has no SUBMODULE line" >&2; return 2; }
    git -C "$sub" ls-tree -r "$id" > "$work/new"
    git -C "$sub" ls-tree -r "$old" > "$work/old"
    cp "$list" "$work/list"
    for p in "$@"; do
        now="$(awk -F'\t' -v p="$p" '$2 == p { print $1 }' "$work/new")"
        [ -n "$now" ] || { echo "vendor_packages: packages/$pkg/$p is not in $id" >&2; return 2; }
        awk -F'\t' -v p="packages/$pkg/$p" '!/^#/ && $2 == p { bad = 1 } END { exit bad }' "$work/list" || continue
        printf '%s\tpackages/%s/%s\n' "$now" "$pkg" "$p" >> "$work/list"
    done
    # the rows of the list: a file whose blob is another one at COMMIT is written
    while IFS=$'\t' read -r _ up_path here; do
        p="${up_path#"packages/$pkg/"}"
        here="${here:-$up_path}"
        blob="$(awk -F'\t' -v p="$p" '$2 == p { split($1, f, " "); print f[3] }' "$work/new")"
        [ -n "$blob" ] || { echo "vendor_packages: packages/$pkg/$p is not in $id" >&2; return 2; }
        [ -f "$root/$here" ] && [ "$(git -C "$root" hash-object --no-filters "$root/$here")" = "$blob" ] && continue
        mkdir -p "$(dirname "$root/$here")"
        git -C "$sub" cat-file blob "$blob" > "$root/$here"
        echo "taken: $here"
    done < <(awk -F'\t' -v pre="packages/$pkg/" '!/^#/ && index($2, pre) == 1' "$work/list")
    # copies without a row: a file here with the blob id its path has at the old commit
    while IFS=$'\t' read -r mode p; do
        [ -f "$root/packages/$pkg/$p" ] || continue
        blob="${mode##* }"
        now="$(awk -F'\t' -v p="$p" '$2 == p { split($1, f, " "); print f[3] }' "$work/new")"
        [ "$now" = "$blob" ] && continue
        awk -F'\t' -v p="packages/$pkg/$p" '!/^#/ && $2 == p { bad = 1 } END { exit bad }' "$work/list" || continue
        [ "$(git -C "$root" hash-object --no-filters "$root/packages/$pkg/$p")" = "$blob" ] || continue
        [ -n "$now" ] || { echo "vendor_packages: packages/$pkg/$p is not in $id" >&2; return 2; }
        git -C "$sub" cat-file blob "$now" > "$root/packages/$pkg/$p"
        echo "taken, no row: packages/$pkg/$p $blob -> $now"
    done < "$work/old"
    awk -F'\t' -v pkg="packages/$pkg" -v id="$id" 'NR == FNR { at[pkg "/" $2] = $1; next }
        index($0, "# SUBMODULE " pkg " ") == 1 { print "# SUBMODULE " pkg " " id; next }
        /^#/ || index($2, pkg "/") != 1 { print; next }
        { printf "%s\t%s%s\n", at[$2], $2, (NF > 2 ? "\t" $3 : "") }' "$work/new" "$work/list" > "$work/out"
    { grep '^#' "$work/out"; grep -v '^#' "$work/out" | LC_ALL=C sort -t"$(printf '\t')" -k2; } > "$list"
}

case "${1:-}" in
manifest) manifest ;;
take)
    [ $# -ge 3 ] || { echo "usage: tools/vendor_packages.sh take PACKAGE COMMIT [PATH...]" >&2; exit 2; }
    shift
    take "$@"
    ;;
check)
    [ -d "$up/.git" ] || [ -f "$up/.git" ] || { echo "vendor_packages: no upstream checkout at \$LOGICKERNEL_UPSTREAM_SWIPL_DEVEL or ~/dev-zone/swipl-devel: nothing was compared"; exit 3; }
    grep -v '^#' "$list" | cut -f2- | manifest > "$work/want"
    if cmp -s "$work/want" "$list"; then
        echo "vendor_packages: $(grep -vc '^#' "$list") lines, each one upstream's at $pin"
    else
        echo "vendor_packages: tools/package_blobs.txt is not upstream's tree at $pin:"
        diff "$work/want" "$list" | cut -c1-200 | awk 'NR <= 20'
        exit 1
    fi
    ;;
*) echo "usage: tools/vendor_packages.sh manifest < ROWS | check | take PACKAGE COMMIT [PATH...]" >&2; exit 2 ;;
esac
