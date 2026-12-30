# ORIGINAL: the mutants of tools/sysimage (S13SYSIMG): each lets an image be used that does not fit, or refuses one that does.
# tools/mutants/S13SYSIMG.py — format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/test_sysimage_tool.jl"]
TARGETS = T
I = "tools/sysimage/image.sh"
MUTANTS = [
    dict(id="SYSIMG-1 the sources are not compared", file=I, targets=T,
         old='    [ "$(value inputs <<< "$info")" = "$(value inputs <<< "$2")" ] ||\n',
         new='    [ -n "$(value inputs <<< "$info")" ] ||\n'),
    dict(id="SYSIMG-2 the Julia version is not compared", file=I, targets=T,
         old='    [ "$(value julia <<< "$info")" = "$3" ] ||\n', new='    [ -n "$3" ] ||\n'),
    dict(id="SYSIMG-3 changes that are not committed pass", file=I, targets=T,
         old='    [ -z "$changed" ] || clean=no\n', new=""),
    dict(id="SYSIMG-4 a new file is not a change", file=I, targets=T,
         old="--untracked-files=all", new="--untracked-files=no"),
    dict(id="SYSIMG-5 every image is tied to the processor that built it", file=I, targets=T,
         old='[ "$cpu_target" = native ] && ', new=""),
    dict(id="SYSIMG-6 a build that has not ended is taken", file=I, targets=T,
         old="        case \"$d\" in *.part) continue ;; esac            # a build that has not ended\n", new=""),
    dict(id="SYSIMG-7 the switch `off` still looks for an image", file="bin/swipl", targets=T,
         old='if [ "$LOGICKERNEL_SYSIMAGE" != off ]; then', new="if true; then"),
    dict(id="SYSIMG-8 the reason for no image is said unasked", file="bin/swipl", targets=T,
         old='      image=`"$root/tools/sysimage/image.sh" pick "$running" 2>/dev/null`\n',
         new='      image=`"$root/tools/sysimage/image.sh" pick "$running"`\n'),
    dict(id="SYSIMG-9 the package directory is the compiled-in one", file="src/pl-main.jl", targets=T,
         old='        isfile(joinpath(dir, "src", "LogicKernel.jl")) && return dir\n',
         new='        isfile(joinpath(dir, "src", "LogicKernel.jl")) && return built\n'),
    dict(id="SYSIMG-10 an allowed folder is reported", file="tools/sysimage/check_image.py", targets=T,
         old="and not any(under(path, a) for a in allow)", new="and True"),
    dict(id="SYSIMG-11 the named variable is not looked for", file="tools/sysimage/check_image.py", targets=T,
         old="if secret and data.find(secret) >= 0:", new="if False:"),
]
