#!/usr/bin/env bash
# ORIGINAL: the vendoring of swipl-devel's boot/, library/ (R2 LB4 chunk a, audit D-0286 item 1), app/ (S13APPS), customize/, demo/ (S13FOLD1), libtai's vectors and scripts/upload-pack (S13FOLD2) and tests/ (S13TGTN) — no swipl-devel counterpart.
# tools/vendor_swipl.sh — writes vendor/swipl-devel from the pinned swipl-devel commit, byte for byte:
#
#   tools/vendor_swipl.sh manifest      tools/swipl_vendor_blobs.txt: `git ls-tree -r <pin> app boot customize demo library LICENSE` and the single files below
#                                       (the generated INDEX.pl lines, below its GENERATED marker, are kept)
#   tools/vendor_swipl.sh boot          vendor/swipl-devel/boot/*.pl, LICENSE and PIN
#   tools/vendor_swipl.sh library       vendor/swipl-devel/library/**
#   tools/vendor_swipl.sh app           vendor/swipl-devel/app/*
#   tools/vendor_swipl.sh take COMMIT PATH…  the given files of boot/, library/ or tests/ as they are in COMMIT, a commit AFTER the pin whose
#                                       changes are being ported: the file is written and its row of the list replaced or added. Until the pin
#                                       moves to that commit `verify` and test/test_vendored_swipl.jl's comparison with the pin name these files
#   tools/vendor_swipl.sh customize     vendor/swipl-devel/customize/*
#   tools/vendor_swipl.sh demo          vendor/swipl-devel/demo/*
#   tools/vendor_swipl.sh libtai        vendor/swipl-devel/src/libtai/{check.in,check.out,leapsecs.txt}: the vectors of libtai's check program and its table
#   tools/vendor_swipl.sh scripts       vendor/swipl-devel/scripts/upload-pack
#   tools/vendor_swipl.sh bench         vendor/swipl-bench: the files of upstream's submodule bench/ (at the commit the pinned tree names) whose own
#                                       text gives a BSD licence or the public domain, and tools/swipl_bench_blobs.txt; the others are not copied
#   tools/vendor_swipl.sh tests PATH…   vendor/swipl-devel/tests/…: the given files of upstream's tests/ (not the whole tree; `manifest`
#                                       lists those that are there)
#   tools/vendor_swipl.sh scan-list PATH…  print tools/swipl_test_blobs.txt for the given files of tests/: one row a file, blob id, upstream's
#                                       path and the path here (a PATH that is not one file of the pinned tree is an error)
#   tools/vendor_swipl.sh scan-sum      the SHA-256 line of tools/githooks/dterm.sh for the list as it is (printed, not written)
#   tools/vendor_swipl.sh scan-check    the committed list, line for line, is what upstream's tree gives for its own rows
#   tools/vendor_swipl.sh verify [PATH…]  every vendored file's (or those under the PATHs) `git hash-object --no-filters` against `git ls-tree`
#
# THE PIN is `commit:` of tools/SWIPL_VERSION for boot, library, app, customize, demo, libtai, scripts and bench; every other command reads the commit those files were copied
# from, vendor/swipl-devel/PIN (`boot` writes it), so that what stands beside them is of the same commit. The upstream checkout is ~/dev-zone/swipl-devel or
# LOGICKERNEL_UPSTREAM_SWIPL_DEVEL (its HEAD is NOT the pin: every file is read with `git show <pin>:<path>`, never from the working tree).
# A vendored file is NEVER edited (test/test_vendored_swipl.jl holds each to the manifest): a fix goes in the port, or in a D-entry naming the
# upstream change. A BUMP of the pin re-runs this script, then tools/gen_library_index.sh, in the sync's own commit.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
up="${LOGICKERNEL_UPSTREAM_SWIPL_DEVEL:-$HOME/dev-zone/swipl-devel}"
pin="$(sed -n 's/^commit:[[:space:]]*//p' "$root/tools/SWIPL_VERSION" | tr -d '[:space:]')"
case "${1:-}" in
boot | library | app | customize | demo | libtai | scripts | bench) ;;
*) if [[ -f "$root/vendor/swipl-devel/PIN" ]]; then pin="$(sed -n 's/^commit:[[:space:]]*//p' "$root/vendor/swipl-devel/PIN" | tr -d '[:space:]')"; fi ;;
esac
version="$(sed -n 's/^version:[[:space:]]*//p' "$root/tools/SWIPL_VERSION" | tr -d '[:space:]')"
dest="$root/vendor/swipl-devel"
manifest="$root/tools/swipl_vendor_blobs.txt"
marker='# GENERATED'
# the files vendored one by one, not with their folder
libtai=(src/libtai/check.in src/libtai/check.out src/libtai/leapsecs.txt)
scripts=(scripts/upload-pack)
single=("${libtai[@]}" "${scripts[@]}")

[[ "$pin" =~ ^[0-9a-f]{40}$ ]] || { echo "vendor_swipl: no commit: in the pin file" >&2; exit 2; }
git -C "$up" cat-file -e "$pin^{commit}" || { echo "vendor_swipl: $up has no commit $pin" >&2; exit 2; }

# upstream's test files that are vendored: those under vendor/swipl-devel/tests
tests() { (cd "$dest" && [[ ! -d tests ]] || find tests -type f | LC_ALL=C sort); }

# the upstream blobs of one pathspec: `mode blob id<TAB>path`
tree() { git -C "$up" ls-tree -r "$pin" -- "$@"; }

# write one upstream path into the vendor tree, binary-safe (no EOL conversion, no filters)
put() {
    local path="$1"
    mkdir -p "$dest/$(dirname "$path")"
    git -C "$up" show "$pin:$path" > "$dest/$path"
    case "$(git -C "$up" ls-tree "$pin" -- "$path")" in 100755*) chmod 755 "$dest/$path" ;; esac
}

# tools/swipl_test_blobs.txt for the given files of upstream's tests/, never a directory or a pattern
scanlist="$root/tools/swipl_test_blobs.txt"
scan_list() {
    (( $# )) || { echo "vendor_swipl: scan-list needs the upstream paths (tests/…)" >&2; return 2; }
    echo "# SWI-Prolog/swipl-devel $pin — upstream's own test files at the pinned commit, unchanged, that lie under vendor/swipl-devel/tests and"
    echo "# whose text the term scan (tools/githooks/dterm.sh) does not read, one row a file: mode, type, blob id, upstream's path, the path here."
    echo "# A file whose blob id is another one is read again. Written by tools/vendor_swipl.sh scan-list; dterm.sh pins this file's SHA-256."
    local p row
    while read -r p; do
        row="$(git -C "$up" ls-tree "$pin" -- ":(literal)$p")"
        [[ "$row" =~ ^100(644|755)\ blob\ [0-9a-f]{40}$'\t'tests/ && "${row#*$'\t'}" == "$p" ]] || {
            echo "vendor_swipl: not one file of tests/ in the pinned tree: $p" >&2
            return 2
        }
        printf '%s\tvendor/swipl-devel/%s\n' "$row" "$p"
    done < <(printf '%s\n' "$@" | LC_ALL=C sort -u)
}

case "${1:-}" in
scan-list) shift; scan_list "$@" ;;
scan-sum) echo "D0164_TESTS_LIST_SHA256='$(sha256sum < "$scanlist" | cut -d' ' -f1)'" ;;
scan-check)
    mapfile -t rows < <(grep -v '^#' "$scanlist" | cut -f2)
    want="$(scan_list "${rows[@]}")" && [[ "$want" == "$(cat "$scanlist")" ]] || {
        echo "vendor_swipl: tools/swipl_test_blobs.txt is not upstream's tree at $pin"
        exit 1
    }
    echo "vendor_swipl: ${#rows[@]} rows of tools/swipl_test_blobs.txt, each one upstream's at $pin"
    ;;
manifest)
    keep=""
    if [[ -f "$manifest" ]] && grep -qF "$marker" "$manifest"; then
        keep="$(sed -n "/^$marker/,\$p" "$manifest")"
    fi
    {
        echo "# SWI-Prolog/swipl-devel $pin — every file vendored at vendor/swipl-devel, as \`git ls-tree -r\` lists it: mode, type, blob id,"
        echo "# path (upstream's own path: app/, boot/, customize/, demo/, library/, scripts/, src/, tests/, LICENSE). Written by tools/vendor_swipl.sh; test/test_vendored_swipl.jl holds the"
        echo "# vendored files to these blob ids (git's SHA-1 of \"blob <size>\\0<content>\")."
        mapfile -t tests < <(tests)
        tree app boot customize demo library LICENSE "${single[@]}" "${tests[@]}"
        if [[ -n "$keep" ]]; then
            echo "$keep"
        else
            echo "$marker — not in upstream's tree: the five INDEX.pl files (tools/gen_library_index.sh)"
        fi
    } > "$manifest"
    ;;
boot)
    tree boot | cut -f2 | while read -r p; do put "$p"; done
    put LICENSE
    {
        echo "# The upstream commit the files beside this one were copied from, byte for byte (tools/vendor_swipl.sh)."
        echo "commit: $pin"
        echo "version: $version"
        echo "upstream: https://github.com/SWI-Prolog/swipl-devel"
    } > "$dest/PIN"
    ;;
tests)
    shift
    (( $# )) || { echo "vendor_swipl: tests needs the upstream paths (tests/…)" >&2; exit 2; }
    tree "$@" | cut -f2 | while read -r p; do put "$p"; done
    ;;
take)
    shift
    (( $# > 1 )) || { echo "vendor_swipl: take needs a commit and the upstream paths" >&2; exit 2; }
    pin="$(git -C "$up" rev-parse --verify "$1^{commit}")"
    shift
    for p in "$@"; do
        row="$(git -C "$up" ls-tree "$pin" -- ":(literal)$p")"
        [[ "$row" =~ ^100644\ blob\ [0-9a-f]{40}$'\t'(boot|library|tests)/ && "${row#*$'\t'}" == "$p" ]] || {
            echo "vendor_swipl: not one file of boot/, library/ or tests/ in $pin: $p" >&2
            exit 2
        }
        put "$p"
        # the header, the rows in git's order with this path's row put in, the GENERATED section
        {
            sed -n '/^#/!q;p' "$manifest"
            { sed "/^$marker/,\$d" "$manifest" | grep -v '^#' | awk -F'\t' -v p="$p" '$2 != p'; echo "$row"; } | LC_ALL=C sort -t $'\t' -k2,2
            sed -n "/^$marker/,\$p" "$manifest"
        } > "$manifest.new"
        mv "$manifest.new" "$manifest"
    done
    ;;
app | customize | demo)
    tree "$1" | cut -f2 | while read -r p; do put "$p"; done
    ;;
libtai)
    for p in "${libtai[@]}"; do put "$p"; done
    ;;
scripts)
    for p in "${scripts[@]}"; do put "$p"; done
    ;;
bench)
    # `programs.pl` there is ours (its counts are run.pl's own --calibrate): upstream's has no licence text
    files=(run.pl port/swi.pl)
    for p in derive det divide10 eval fib log10 moded_path nreverse ops8 qsort queens_clpfd query serialise sieve times10; do
        files+=("programs/$p.pl")
    done
    bpin="$(git -C "$up" ls-tree "$pin" bench | awk '$2 == "commit" { print $3 }')"
    git -C "$up/bench" cat-file -e "$bpin^{commit}" || { echo "vendor_swipl: $up/bench has no commit $bpin" >&2; exit 2; }
    {
        echo "# SWI-Prolog/bench $bpin (the submodule bench/ of swipl-devel $pin): every file vendored at vendor/swipl-bench, as"
        echo "# \`git ls-tree -r\` lists it. Written by tools/vendor_swipl.sh bench; test/core_lang/test_s13fold2_bench_swipl.jl holds the files to it."
        git -C "$up/bench" ls-tree -r "$bpin" -- "${files[@]}"
    } > "$root/tools/swipl_bench_blobs.txt"
    for p in "${files[@]}"; do
        mkdir -p "$root/vendor/swipl-bench/$(dirname "$p")"
        git -C "$up/bench" show "$bpin:$p" > "$root/vendor/swipl-bench/$p"
    done
    ;;
library)
    tree library | cut -f2 | while read -r p; do put "$p"; done
    ;;
verify)
    bad=0
    while IFS=$'\t' read -r meta path; do
        id="$(awk '{print $3}' <<< "$meta")"
        got="$(git hash-object --no-filters "$dest/$path" 2>/dev/null || echo missing)"
        [[ "$got" == "$id" ]] || { echo "DIFFERS: $path ($got, upstream $id)"; bad=1; }
    done < <(shift; if (($# )); then tree "$@"; else mapfile -t tests < <(tests); tree app boot customize demo library LICENSE "${single[@]}" "${tests[@]}"; fi)
    exit $bad
    ;;
*)
    sed -n '2,31p' "${BASH_SOURCE[0]}" >&2
    exit 2
    ;;
esac
