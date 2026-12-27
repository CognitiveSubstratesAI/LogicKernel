# ORIGINAL: S13AGM8 — white-box test of the references that a holder outside the terms has on an atom, on every term type:
#   * pl-qlf.c: the entries of the XR table of a file being read (popXrIdTable), the identifier map and the saved XR table of a
#     file being written (freeMapping, freeXRSymbol, destroyXR);
#   * pl-term.c: the value of a string capability of the terminal (lookupEntry).
#   * pl-tabling.c: the trie of the current edge (idg_edge_state.deptrie_symbol); pl-thread.c: the key of a queued message
#     (thread_message.key). Upstream registers neither.
#   * pl-rec.c: the key of a record list; pl-file.c: the two prompts; pl-prologflag.c: the values of a `oneof` flag;
#     pl-flag.c: the key and the atom value of a `flag`.
# No swipl predicate shows a reference count of these atoms: the values are read from the C code at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom references of holders outside the terms: src/pl-qlf.jl, src/pl-term.jl, src/pl-thread.jl, src/pl-rec.jl, src/pl-flag.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A8T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_a8_count(gd, w) = Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(gd.atoms, w).references))

function _a8_engine()
    gd = LK.setupProlog(_A8T)
    return gd, LK.PL_local_data{_A8T}(gd)
end

"The word of the atom `name`, known to the engine `ld`."
_a8_atom(ld, name::String) = LK._atom_word!(ld, lk_sym(_A8T, Symbol(name)))

_a8_first() = LK.control_t{_A8T}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"The bytes `f(w)` writes to a memory stream."
function _a8_bytes(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    f(w)
    LK.Sclose(w)
    return bufp[][1:sizep[]]
end

"Write the XR entry of the text atom `name`: its code, its length, its bytes."
function _a8_put_atom(w, name::String)
    LK.Sputc(LK.XR_ATOM, w)
    LK.qlfPutInt64(Int64(ncodeunits(name)), w)
    foreach(b -> LK.Sputc(Int(b), w), codeunits(name))
    return nothing
end

@testset "pl-qlf.c popXrIdTable: every atom entry gives its reference back, in the first block and above it" begin
    gd, ld = _a8_engine()
    names = ["zzq_agm8_x$i" for i in 1:17]                  # the ids 1..7, the block of 8..15, the block of 16..31
    ws = [_a8_atom(ld, n) for n in names]
    n0 = [_a8_count(gd, w) for w in ws]
    bytes = _a8_bytes() do w
        foreach(n -> _a8_put_atom(w, n), names)
        LK.Sputc(LK.XR_REF, w)                              # a reference to an entry: no count
        LK.qlfPutUInt32(UInt32(1), w)
    end
    st = LK.wic_state{_A8T}()
    st.wicFd = LK.Sopen_string(bytes, length(bytes), "r")
    LK.pushXrIdTable(st)
    @test [LK.loadXR(ld, st) for _ in names] == ws
    @test LK.loadXR(ld, st) == ws[1]
    @test [_a8_count(gd, w) for w in ws] == n0 .+ 1         # getAtom's lookup, the table's reference
    LK.popXrIdTable(ld, st)
    @test st.XR === nothing
    @test [_a8_count(gd, w) for w in ws] == n0
end

@testset "pl-qlf.c popXrIdTable: `qlfInfo` pops the table of the module header" begin
    gd, ld = _a8_engine()
    w = _a8_atom(ld, "zzq_agm8_module")
    n0 = _a8_count(gd, w)
    mktempdir() do d0
        file = joinpath(realpath(d0), "m.qlf")
        write(
            file,
            _a8_bytes() do s
                foreach(b -> LK.Sputc(Int(b), s), codeunits("SWI-Prolog .qlf file\n\0"))
                foreach(
                    b -> LK.Sputc(b, s), (0x10, 0x81, 0x18, 0x44, 0x70, 0x5e, 0x9c) .|> Int
                )
                LK.qlfPutString(file, LK.STR_NOLEN, s)
                LK.Sputc(Int('Q'), s)
                LK.Sputc(Int('M'), s)
                _a8_put_atom(s, "zzq_agm8_module")
                LK.Sputc(Int('-'), s)
                LK.Sputc(Int('X'), s)
            end
        )
        minfo = LK.PL_new_term_ref(ld)
        @test LK.qlfInfo(ld, file, 0, 0, 0, 0, 0, 0, Int(LK.Q_MODULE), minfo)
    end
    @test _a8_count(gd, w) == n0
end

@testset "pl-qlf.c freeMapping: the end of the writer gives both atoms of a mapping back" begin
    gd, ld = _a8_engine()
    from, to = _a8_atom(ld, "zzq_agm8_from"), _a8_atom(ld, "zzq_agm8_to")
    n0 = (_a8_count(gd, from), _a8_count(gd, to))
    st = LK.wic_state{_A8T}()
    LK.initXR(st)
    ld.qlf_write_state = st
    t0 = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t0, lk_sym(_A8T, :zzq_agm8_from))
    LK.PL_put_atom(ld, t0 + 1, lk_sym(_A8T, :zzq_agm8_to))
    @test LK.pl_map_id2_va(ld, t0, 2, _a8_first()) == LK.FTRUE
    @test (_a8_count(gd, from), _a8_count(gd, to)) == n0 .+ 1
    @test LK.pl_map_id2_va(ld, t0, 2, _a8_first()) == LK.FTRUE       # the same mapping again: no count
    @test (_a8_count(gd, from), _a8_count(gd, to)) == n0 .+ 1
    LK.destroyXR(ld, st)
    ld.qlf_write_state = nothing
    @test st.idMap === nothing
    @test (_a8_count(gd, from), _a8_count(gd, to)) == n0
end

@testset "pl-qlf.c freeXRSymbol: a saved atom constant keeps the reference `savedXRConstant` took" begin
    gd, ld = _a8_engine()
    w = _a8_atom(ld, "zzq_agm8_saved")
    n0 = _a8_count(gd, w)
    st = LK.wic_state{_A8T}()
    LK.initXR(st)
    @test !LK.savedXRConstant(ld, st, w)
    @test _a8_count(gd, w) == n0 + 1
    @test !LK.isAtomW(w & ~UInt64(1))                       # the test of the hook, on the key with bit 0 cleared
    LK.destroyXR(ld, st)
    @test st.savedXRTable === nothing
    @test _a8_count(gd, w) == n0 + 1
end

@testset "pl-term.c lookupEntry: the entry of a string capability holds one reference on its value, none on its name" begin
    withenv("TERM" => "xterm") do
        _, ld1 = _a8_engine()
        e = LK.lookupEntry(ld1, lk_sym(_A8T, :cm), lk_sym(_A8T, :string))
        @test e !== nothing && e.value !== nothing          # swipl: '\u001B[%i%p1%d;%p2%dH'
        text = String(LK.sym_text(e.value))
        gd, ld = _a8_engine()
        value, name = _a8_atom(ld, text), _a8_atom(ld, "cm")
        n0 = (_a8_count(gd, value), _a8_count(gd, name))
        e = LK.lookupEntry(ld, lk_sym(_A8T, :cm), lk_sym(_A8T, :string))
        @test LK._atom_word!(ld, e.value) == value
        @test (_a8_count(gd, value), _a8_count(gd, name)) == n0 .+ (1, 0)
        LK.lookupEntry(ld, lk_sym(_A8T, :cm), lk_sym(_A8T, :string))        # remembered: no second reference
        @test (_a8_count(gd, value), _a8_count(gd, name)) == n0 .+ (1, 0)
    end
end

@testset "pl-tabling.c advance_idg_edge_state: the state takes no reference on the trie of its edge" begin
    gd, ld = _a8_engine()
    tries = map(1:2) do _
        tr = LK.trie_create(_A8T)
        LK.trie_symbol(gd, tr)
        tr.IDG = LK.idg_new(ld, tr)
        tr
    end
    child, parent = tries
    @test LK.idg_add_edge(ld, child, parent) == 1           # the child affects the parent
    n0 = _a8_count(gd, parent.symbol)
    st = LK.idg_edge_state{_A8T}()
    st.atrie = child
    st.dir = lk_sym(_A8T, :affected)
    st.set = child.IDG.affected
    st.en = LK.idg_set_enum_init(st.set)
    @test LK.advance_idg_edge_state(ld, st)
    @test st.deptrie_symbol == parent.symbol
    @test _a8_count(gd, parent.symbol) == n0
end

@testset "pl-thread.c create_thread_message: the key takes no reference, the record's mark reaches its atom" begin
    gd, ld = _a8_engine()
    w = _a8_atom(ld, "zzq_agm8_message")
    n0 = _a8_count(gd, w)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_A8T, :zzq_agm8_message))
    msg = LK.create_thread_message(ld, t)
    @test msg.key == w
    @test _a8_count(gd, w) == n0
    seen = LK.word[]
    LK.markAtomsRecord(ld, msg.message, a -> push!(seen, a))
    @test w in seen
    LK.free_thread_message!(msg)
    @test _a8_count(gd, w) == n0
end

@testset "pl-rec.c lookupRecordList: a new list takes one reference on its atom key, no call gives it back" begin
    gd, ld = _a8_engine()
    w = _a8_atom(ld, "zzq_agm9_key")
    n0 = _a8_count(gd, w)
    l = LK.lookupRecordList(gd, w)
    @test _a8_count(gd, w) == n0 + 1
    @test LK.lookupRecordList(gd, w) === l                  # the list is there: no second reference
    @test _a8_count(gd, w) == n0 + 1
    LK.cleanupRecords(gd)                                   # free_recordlist_symbol: the records only
    @test _a8_count(gd, w) == n0 + 1
end

@testset "pl-file.c prompt/2 and prompt1: the new prompt is registered, the old one given back" begin
    gd, ld = _a8_engine()
    a, b = _a8_atom(ld, "zzq_agm9_p1"), _a8_atom(ld, "zzq_agm9_p2")
    n0 = (_a8_count(gd, a), _a8_count(gd, b))
    function prompt2(name)
        t0 = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_atom(ld, t0 + 1, lk_sym(_A8T, name))
        return LK.pl_prompt2_va(ld, t0, 2, _a8_first())
    end
    @test prompt2(:zzq_agm9_p1) == LK.FTRUE
    @test (_a8_count(gd, a), _a8_count(gd, b)) == n0 .+ (1, 0)
    @test prompt2(:zzq_agm9_p2) == LK.FTRUE
    @test (_a8_count(gd, a), _a8_count(gd, b)) == n0 .+ (0, 1)
    LK.prompt1(ld, lk_sym(_A8T, :zzq_agm9_p1))
    @test (_a8_count(gd, a), _a8_count(gd, b)) == n0 .+ (1, 1)
    LK.prompt1(ld, lk_sym(_A8T, :zzq_agm9_p2))
    @test (_a8_count(gd, a), _a8_count(gd, b)) == n0 .+ (0, 2)
end

@testset "pl-prologflag.c create_oneof and free_oneof: one reference for each value, given back together" begin
    gd, ld = _a8_engine()
    ws = [_a8_atom(ld, "zzq_agm9_o1"), _a8_atom(ld, "zzq_agm9_o2")]
    n0 = [_a8_count(gd, w) for w in ws]
    list, head = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, list)
    for name in (:zzq_agm9_o2, :zzq_agm9_o1)
        LK.PL_put_atom(ld, head, lk_sym(_A8T, name))
        @test LK.PL_cons_list(ld, list, head, list)
    end
    of = LK.create_oneof(ld, list)
    @test of !== nothing
    @test [_a8_count(gd, w) for w in ws] == n0 .+ 1
    LK.free_oneof(ld, of)
    @test [_a8_count(gd, w) for w in ws] == n0
end

@testset "pl-flag.c flag: an atom key keeps its reference, an atom value gives it back when replaced" begin
    gd, ld = _a8_engine()
    ld.GD = gd
    key = _a8_atom(ld, "zzq_agm9_flag")
    v, w = _a8_atom(ld, "zzq_agm9_v"), _a8_atom(ld, "zzq_agm9_w")
    n0 = (_a8_count(gd, key), _a8_count(gd, v), _a8_count(gd, w))
    counts() = (_a8_count(gd, key), _a8_count(gd, v), _a8_count(gd, w))
    function set_flag2(value)
        t0 = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_atom(ld, t0, lk_sym(_A8T, :zzq_agm9_flag))
        LK.PL_put_atom(ld, t0 + 1, lk_sym(_A8T, value))
        return LK.pl_set_flag2_va(ld, t0, 2, _a8_first())
    end
    @test set_flag2(:zzq_agm9_v) == LK.FTRUE
    @test counts() == n0 .+ (1, 1, 0)
    @test set_flag2(:zzq_agm9_w) == LK.FTRUE
    @test counts() == n0 .+ (1, 0, 1)
end

@testset "pl-modul.c lookupModule: a new module takes one reference on its name, a `.qlf` load needs no other" begin
    gd, ld = _a8_engine()
    w = _a8_atom(ld, "zzq_agm9_mod")
    n0 = _a8_count(gd, w)
    m = LK.lookupModule(gd, lk_sym(_A8T, :zzq_agm9_mod))
    @test _a8_count(gd, w) == n0 + 1
    @test LK.lookupModule(gd, lk_sym(_A8T, :zzq_agm9_mod)) === m
    @test _a8_count(gd, w) == n0 + 1
end
