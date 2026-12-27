# ORIGINAL: white-box row of the pl-trie.c function LEFTROWS14c ported (`write_trie_ref`, the trie blob's `write` hook) — no swipl-devel
# counterpart: the hook is not callable from Prolog here (`PL_blob_t` has no `write` slot, `write` prints the blob itself).
# test/core_lang/test_trie_leftrows14c.jl — the expected value is what pl-trie.c at the pin 18168e62 writes: `Sfprintf(s, "<trie>(%p)", t)`
# (pl-trie.c:133-140); the `%p` is the trie's number in `gd.tries` here (DIVERGES in the port), in hex with `0x` as C's `%p` prints.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS14C.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the trie rides the term layer: src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _WT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"What `f(w)` wrote to a memory stream (UTF-8) and answered: `(answer, text)`."
function _wt_written(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    w.encoding = LK.ENC_UTF8
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? "" : String(copy(bufp[][1:sizep[]])))
end

@testset "write_trie_ref (pl-trie.c:133)" begin
    gd = LK.setupProlog(_WT)
    tr = LK.trie_create(_WT)
    aref = LK.trie_symbol(gd, tr)
    # `Sfprintf(s, "<trie>(%p)", t)` then `return true`; `%p` of the number `tr.serial` is `0x` and its hex digits
    r, txt = _wt_written(w -> LK.write_trie_ref(gd, w, aref, 0))
    @test r === true
    @test txt == "<trie>(0x" * string(tr.serial; base=16) * ")"
    # `flags` is unused (`(void)flags`)
    r2, txt2 = _wt_written(w -> LK.write_trie_ref(gd, w, aref, 12345))
    @test r2 === true && txt2 == txt
    # a second trie: its own number (the blob is read through `PL_blob_data(aref)`: the trie of THAT atom)
    tr2 = LK.trie_create(_WT)
    aref2 = LK.trie_symbol(gd, tr2)
    @test tr2.serial != tr.serial
    _, txt3 = _wt_written(w -> LK.write_trie_ref(gd, w, aref2, 0))
    @test txt3 == "<trie>(0x" * string(tr2.serial; base=16) * ")"
    @test txt3 != txt
    # a number above 15 has two hex digits: sixteen more tries
    last = tr2
    for _ in 1:16
        last = LK.trie_create(_WT)
        LK.trie_symbol(gd, last)
    end
    @test last.serial > 15
    _, txt4 = _wt_written(w -> LK.write_trie_ref(gd, w, last.symbol, 0))
    @test txt4 == "<trie>(0x" * string(last.serial; base=16) * ")" &&
        length(txt4) == length("<trie>(0x") + 2 + 1
end
