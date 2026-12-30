#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — which system image fits this checkout (S13SYSIMG; docs/architecture.md "The system image").
#
#   tools/sysimage/image.sh facts          what an image of this checkout must record, one `key=value` a line
#   tools/sysimage/image.sh pick VERSION   the path of the image that fits this checkout and Julia VERSION (stdout, status 0);
#                                          status 1 and the reason on stderr when there is none
#   tools/sysimage/image.sh dir            the folder the images lie in: $LOGICKERNEL_SYSIMAGE_DIR, else <checkout>/.sysimage
#
# An image is <dir>/<commit>/ with image.info (`key=value`) and LogicKernel.so. tools/build_sysimage.jl writes the lines `facts`
# prints here into image.info and `pick` compares with the same lines, so both sides have one reader of the checkout.
#
# WHY THE CHECK: with an image, `using LogicKernel` answers the module the image holds and never looks at src/ (PackageCompiler's
# manual, "Drawbacks to custom sysimages"). An image of other sources would run without a word.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
DIR="${LOGICKERNEL_SYSIMAGE_DIR:-$ROOT/.sysimage}"
INPUTS=(src packages Project.toml)   # what the module LogicKernel is compiled from

facts() {
    local commit inputs="" p id changed clean=yes cpu=unknown
    commit="$(git -C "$ROOT" rev-parse --verify -q HEAD)" || { echo "sysimage: $ROOT is not a git checkout" >&2; return 1; }
    for p in "${INPUTS[@]}"; do
        id="$(git -C "$ROOT" rev-parse --verify -q "HEAD:$p")" || { echo "sysimage: the commit $commit has no $p" >&2; return 1; }
        inputs="$inputs${inputs:+:}$id"
    done
    changed="$(git -C "$ROOT" status --porcelain --untracked-files=all -- "${INPUTS[@]}")" || return 1
    [ -z "$changed" ] || clean=no
    if [ -r /proc/cpuinfo ]; then
        cpu="$(grep -m2 -E '^(model name|flags)' /proc/cpuinfo | sha256sum | cut -c1-16)"
    fi
    printf 'commit=%s\ninputs=%s\nclean=%s\ncpu=%s\n' "$commit" "$inputs" "$clean" "$cpu"
}

# value KEY — the value of KEY in the `key=value` lines on stdin
value() { sed -n "s/^$1=//p" | head -1; }

# misfit FOLDER FACTS VERSION — print why the image in FOLDER does not fit; nothing when it does
misfit() {
    local info so cpu_target size
    [ -r "$1/image.info" ] || { echo "no image.info in $1"; return; }
    info="$(cat "$1/image.info")"
    so="$1/LogicKernel.so"
    [ "$(value inputs <<< "$info")" = "$(value inputs <<< "$2")" ] ||
        { echo "built from other sources (commit $(value commit <<< "$info"))"; return; }
    [ "$(value julia <<< "$info")" = "$3" ] ||
        { echo "built with Julia $(value julia <<< "$info"), this is $3"; return; }
    cpu_target="$(value cpu_target <<< "$info")"
    if [ "$cpu_target" = native ] && [ "$(value cpu <<< "$info")" != "$(value cpu <<< "$2")" ]; then
        echo "built for the processor of another machine (cpu_target native)"
        return
    fi
    size="$(stat -c %s "$so" 2> /dev/null || stat -f %z "$so" 2> /dev/null)"
    [ -n "$size" ] && [ "$size" = "$(value size_bytes <<< "$info")" ] ||
        echo "LogicKernel.so is missing or not of the recorded size"
}

pick() {
    local now head why first="" d
    now="$(facts)" || return 1
    if [ "$(value clean <<< "$now")" != yes ]; then
        echo "sysimage: src/, packages/ or Project.toml has changes that are not committed" >&2
        return 1
    fi
    head="$(value commit <<< "$now")"
    # the folder of this commit first; then the others, as a commit that changes no source keeps the image
    for d in "$DIR/$head" "$DIR"/*; do
        [ -d "$d" ] || continue
        case "$d" in *.part) continue ;; esac            # a build that has not ended
        why="$(misfit "$d" "$now" "$1")"
        if [ -z "$why" ]; then
            printf '%s\n' "$d/LogicKernel.so"
            return 0
        fi
        [ -n "$first" ] || first="$(basename "$d"): $why"
    done
    echo "sysimage: ${first:-there is no image in $DIR}" >&2
    return 1
}

case "${1:-}" in
    facts) facts ;;
    dir) printf '%s\n' "$DIR" ;;
    pick) [ $# -eq 2 ] || { echo "usage: tools/sysimage/image.sh pick VERSION" >&2; exit 64; }; pick "$2" ;;
    *) echo "usage: tools/sysimage/image.sh facts | dir | pick VERSION" >&2; exit 64 ;;
esac
