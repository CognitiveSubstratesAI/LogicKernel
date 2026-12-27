# ORIGINAL: the instructions of pl-vmi.c no compiler emits (S13DIVWAM; before it VMIPLAN3's stubs): `B_THROW` (4955) and the forms with the
# integer in its own words, `H_SMALLINTW` (487), `B_SMALLINTW` (962), `L_SMALLINTW` (2537), `A_INTEGERW` (3818), `T_TRY_SMALLINTW`
# (6622) and `T_SMALLINTW` (6628), at swipl-devel 18168e629eab. No upstream test file covers an instruction by name.
#   * The declarations are read off the `VMI()` lines of pl-vmi.c.
#   * `'$vm_assert'/3` and `'$fetch_vm'/4`: swipl 10.1.20's answers, probed 2026-12-23.
#   * The trie instructions: a compiled trie whose small-integer keys are rewritten to the `W` form answers as before (`t_const` gets
#     the same word). NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the instructions run in the run loop: src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))

const _VP_PROG = raw"""
:- dynamic(vw1/1).
vp_fetch(R, PC, L) :- ( '$fetch_vm'(R, PC, N, I) -> L = [I|T], vp_fetch(R, N, T) ; L = [] ).
vp_throw(L) :- '$vm_assert'(vw1/1, [i_enter, b_argvar(0), b_throw], R), vp_fetch(R, 0, L).
vp_b(ok) :- '$vm_assert'(vw3/0, [i_enter, b_smallintw(7), i_exit], _).
vp_l(ok) :- '$vm_assert'(vw4/0, [i_enter, l_smallintw(0, 7), i_exit], _).
vp_a(ok) :- '$vm_assert'(vw5/0, [i_enter, a_enter, a_integerw(7), i_exit], _).
vp_trie(L) :- trie_new(T), nb_setval(vp_trie, T),
    forall(member(K-V, [1-a, 2-b, -3-c, f(4)-d, f(5)-e, g(6)-h]), trie_insert(T, K, V)),
    vp_gen(L).
vp_gen(L) :- nb_getval(vp_trie, T), findall(K-V, trie_gen_compiled(T, K, V), L0), msort(L0, L).
"""

"A database holding `_VP_PROG`."
function _vp_db()::_RDB
    db = _RDB()
    f = joinpath(mktempdir(), "vp.pl")
    write(f, _VP_PROG)
    st, _ = LK.load_file!(db.gd, db.ld, f)
    @assert st === :ok "test_vmiplan2: the program did not load: $st"
    return db
end

"Call `name/arity` of module user in `db`, all arguments unbound."
function _vp_call(db::_RDB, name::Symbol, arity::Int)
    proc = LK.isCurrentProcedure(sym_key(_rs(name)), arity, db.user)
    @assert proc !== nothing
    av = LK.PL_new_term_refs(db.ld, arity)
    qid = LK.PL_open_query(db.gd, db.ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, av)
    return LK.PL_next_solution(db.gd, db.ld, qid)
end

"The compiled clause of the trie `tr` of `db`, or `nothing`."
function _vp_clause(db::_RDB, tr)
    (tr === nothing || tr.magic != LK.TRIE_MAGIC || tr.clause == 0) && return nothing
    cref = LK._trie_clause_cref(db.gd, tr, tr.clause)
    return cref === nothing ? nothing : cref.clause
end

@testset "the declarations (pl-vmi.c)" begin
    for (n, flags, kinds) in (
        (:H_SMALLINTW, 0x00, (LK.CA1_WORD,)),
        (:B_SMALLINTW, LK.VIF_LCO, (LK.CA1_WORD,)),
        (:L_SMALLINTW, 0x00, (LK.CA1_FVAR, LK.CA1_WORD)),
        (:A_INTEGERW, 0x00, (LK.CA1_WORD,)),
        (:B_THROW, 0x00, ()),
        (:T_TRY_SMALLINTW, 0x00, (LK.CA1_JUMP, LK.CA1_WORD)),
        (:T_SMALLINTW, 0x00, (LK.CA1_WORD,))
    )
        op = getfield(LK, n)
        @test op isa LK.code
        ci = LK.codeTable(op)
        @test ci.name === n
        @test ci.flags == flags
        @test ci.arguments == length(kinds)
        @test Tuple(k for k in ci.argtype if k != 0x00) == kinds
        @test n in LK.VMI_RUN
    end
    ci = LK.codeTable(LK.I_NOP)
    @test LK.I_NOP == LK.code(1) && ci.name === :I_NOP && ci.arguments == 0 &&
        :I_NOP in LK.VMI_RUN
end

@testset "a clause can be assembled of them, as in swipl" begin
    db = _vp_db()
    ours = _rlines(db, _R[_rf(n, _rv(70)) for n in ("vp_throw", "vp_b", "vp_l", "vp_a")])
    @test any(
        startswith("vp_throw([i_enter,b_argvar(0),b_throw])"), replace.(ours, " " => "")
    )
    @test all(n -> any(startswith("$n(ok)"), ours), ("vp_b", "vp_l", "vp_a"))
    # run: `assert(0)` of pl-vmi.c:969, and B_THROW's reference to the slot at `lTop`, which PL_raise_exception checks first (pl-fli.c:4992):
    # swipl 10.1.20 ends with an API error, the reference is out of range
    @test_throws AssertionError _vp_call(db, :vw3, 0)
    db2 = _vp_db()
    _rlines(db2, _R[_rf("vp_throw", _rv(70))])
    said = system_text(() -> _vp_call(db2, :vw1, 1), db2.ld)
    @test startswith(said, "API error: ") && endswith(said, " (out of range)")
end

@testset "T_SMALLINTW, T_TRY_SMALLINTW: the integer in its own word" begin
    db = _vp_db()
    before = _rlines(db, _R[_rf("vp_trie", _rv(70))])
    @test any(l -> occursin("-3", l) && occursin("5", l), before)
    n_try = n_one = 0
    entries = @atomic db.gd.tries.storage              # `nothing`: a destroyed trie
    for i in 1:length(db.gd.tries)
        cl = _vp_clause(db, entries[i])
        cl === nothing && continue
        cs = cl.codes
        pc = 1
        while pc <= length(cs)
            op = cs[pc]
            if op == LK.T_SMALLINT
                cs[pc] = LK.T_SMALLINTW
                cs[pc + 1] = reinterpret(LK.code, LK.valInt(LK.word(cs[pc + 1])))
                n_one += 1
            elseif op == LK.T_TRY_SMALLINT
                cs[pc] = LK.T_TRY_SMALLINTW
                cs[pc + 2] = reinterpret(LK.code, LK.valInt(LK.word(cs[pc + 2])))
                n_try += 1
            end
            pc += 1 + LK.codeTable(op).arguments
        end
    end
    # swipl's clause of this trie (vm_list/1): t_try_smallint for 1, 2, -3 and 4, t_smallint for 5 and 6. The rows below run both.
    @test (n_try, n_one) == (4, 2)
    after = _rlines(db, _R[_rf("vp_gen", _rv(70))])
    @test replace.(after, "vp_gen" => "vp_trie") == before
end
