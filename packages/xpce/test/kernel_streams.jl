# ORIGINAL: xpce inside LogicKernel, for the tests that need the kernel's streams, and such streams in memory. The streams of xpce are the
# kernel's (h/stream.jl); xpce alone, loaded by another test, has none. Included before booted_items.jl or bare_records.jl.
using LogicKernel
const LK = LogicKernel
if !isdefined(@__MODULE__, :XPCE)
    isdefined(LK, :XPCE) || Base.include(LK, joinpath(@__DIR__, "..", "src", "XPCE.jl"))
    const XPCE = LK.XPCE
end
XPCE.UNDER_KERNEL ||
    error("this test needs xpce inside LogicKernel (packages/xpce/test/on_package.jl)")
"A stream of the kernel that reads the bytes `s` from memory."
memory(s="") = LK.Sopenmem(
    Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(s)), Ref(ncodeunits(s)), "r"
)::LK.IOSTREAM
"Has `s` been closed? The kernel's Sclose() leaves this mark (pl-stream.c S__close)."
closed(s) = s.magic == LK.SIO_CMAGIC
