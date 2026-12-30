# ORIGINAL: the program tools/build_sysimage.jl traces (S13SYSIMG): what bin/swipl runs, `start_swipl`, on this program's arguments;
# no swipl-devel counterpart.
using LogicKernel

exit(
    LogicKernel.start_swipl(
        String["swipl"; ARGS], joinpath(@__DIR__, "..", "..", "bin", "swipl")
    )
)
