# ORIGINAL: white-box rows for the faults S13WRITE found by reading src/pl-write.jl against pl-write.c.
# test/core_lang/test_s13write_wb.jl
#   * UNVERIFIED on the kernel: written without a Julia run, the gate decides;
#   * white-box where no Prolog text reaches the state (a released blob, a signal pending between two levels).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-write.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sw_sym(s::String) = lk_sym(_SW, Symbol(s))

function _sw_new()
    gd = LK.PL_global_data{_SW}()
    ld = LK.PL_local_data{_SW}(gd)
    ld.GD = gd
    return gd, ld
end

"What `f(stream)` answers and the text it writes to a memory stream."
function _sw_write(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(ld, bufp, sizep, "w")
    s.encoding = LK.ENC_UTF8
    r = f(s)
    LK.Sclose(s, ld)
    b = bufp[]
    return r, b === nothing ? "" : String(b[1:sizep[]])
end

"A term reference holding `x`."
function _sw_ref(ld, x::_SW)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x, LK.PutVarMap())
    return t
end

@testset "a released blob is written <Type>(freed), its write hook is not called (pl-write.c writeAtom)" begin
    # Expected by hand from pl-write.c:1123-1130 and :1300: Prolog cannot release a blob's data, so swipl has no run for it.
    gd, ld = _sw_new()
    tr = LK.trie_create(_SW)
    w = LK.trie_symbol(gd, tr)
    a = LK._fli_blob_symbol!(ld, w)
    r, txt = _sw_write(s -> LK.writeAtomToStream(gd, ld, s, a), ld)
    @test r && startswith(txt, "<trie>(0x")
    @test LK.PL_free_blob(ld, w)
    r, txt = _sw_write(s -> LK.writeAtomToStream(gd, ld, s, a), ld)
    @test r && txt == "<trie>(freed)"
end

@testset "a released blob is no candidate of blob(resolve) (pl-atom.c scanLiveBlobs)" begin
    gd, ld = _sw_new()
    hook(l, out, aref, flags) = (LK.Sfputs("<s13write_blob>(x)", out); true)
    type = LK.PL_blob_t(
        LK.PL_BLOB_NOCOPY, "s13write_blob", (ld, a) -> true, nothing, hook, nothing,
        nothing, nothing
    )
    b = LK.PL_new_blob(ld, UInt8[1, 2, 3, 4], 4, type)
    w = LK.blob_handle(b)
    name = LK._atom_word!(ld, _sw_sym("s13write_blob"))
    _, live = _sw_write(s -> LK.writeAtomToStream(gd, ld, s, b), ld)
    @test live == "<s13write_blob>(x)"
    text = Vector{UInt8}(live)
    @test LK.lookupLiveBlob(gd, ld, name, text, length(text)) == w      # it has data: found
    @test LK.PL_free_blob(ld, w)
    @test LK.lookupLiveBlob(gd, ld, name, text, length(text)) == 0      # released: not asked, its hook would write the text
    text = Vector{UInt8}("<s13write_blob>(freed)")
    @test LK.lookupLiveBlob(gd, ld, name, text, length(text)) == 0
end

"`name` written by `writeAtom` with the write flags `flags`."
function _sw_atom(gd, ld, name::String, flags::Int)
    r, txt = _sw_write(ld) do s
        o = LK.write_options(gd, ld, s)
        o.flags = flags
        return LK.writeAtom(_sw_sym(name), o)
    end
    return r != 0 ? txt : "FAILED"
end

@testset "allow_dot_in_atom: a dot between identifier characters needs no quotes (pl-write.c atomType, unquoted_text)" begin
    # Expected values: swipl 10.1.20, `writeq/1`, `$needs_quotes/1` and `write_canonical/1` of each atom with the flag on and off.
    gd, ld = _sw_new()
    old = ld.prolog_flag_mask
    bare = ["a.b", "a.b.c", "a.B", "a.1", "a._", "é.é", "ā.b", "aā.bā"]
    quoted = ["a.", "a..b", "a.+", "a.b c", "A.b", ".a", "_a.b", "ā.", "ā..b"]
    needs(name) = LK.needs_quotes(ld, _sw_ref(ld, _sw_sym(name)))
    try
        LK.setPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
        for name in bare
            @test _sw_atom(gd, ld, name, LK.PL_WRT_QUOTED) == name
            @test !needs(name)
            # write_canonical/1 passes PL_WRT_NODOTINATOM
            flags = LK.PL_WRT_QUOTED | LK.PL_WRT_NODOTINATOM
            @test _sw_atom(gd, ld, name, flags) == "'$name'"
        end
        for name in quoted
            @test _sw_atom(gd, ld, name, LK.PL_WRT_QUOTED) == "'$name'"
            @test needs(name)
        end
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
        for name in vcat(bare, quoted)
            @test _sw_atom(gd, ld, name, LK.PL_WRT_QUOTED) == "'$name'"
            @test needs(name)
        end
    finally
        ld.prolog_flag_mask = old
    end
end
