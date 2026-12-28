# ORIGINAL: the unit test of the changes of pl-wam.c, pl-vmi.c, pl-comp.c and pl-atom.c from V10.1.21 to af9e2e7e (11.1.0): `lTop` in S_STATIC,
# put_bound_var, open_call_frame, the integer paths of the arithmetic instructions, discardForeignFrame, the procedures and modules a clause
# counts, CL_DEF_REF, a loaded clause over an imported predicate, the empty chunks of local atoms. The numbers of syc4 are swipl's (10.1.20,
# `-O`); no Prolog goal shows the rest, whose expected values are read from the C function named in the testset
# (`git show af9e2e7e:src/<file>`).
# test/core_lang/test_sync1110_comp_swipl.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the clauses go through the term layer and run in the virtual machine: src/pl-comp.jl, src/pl-vmi.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SYC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _SYC_CTX = LK.control_t{_SYC}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_syca(x) = lk_sym(_SYC, Symbol(x))

"A database without a boot, its engine with a foreign frame open; `gc_code` is the level of the flag of that name."
function _syc_new(gc_code::Int=LK.GC_CODE_CLAUSE)
    gd = LK.PL_global_data{_SYC}()
    ld = LK.PL_local_data{_SYC}(gd)
    ld.GD = gd
    @atomic gd.modules.gc_sync.gc_level = gc_code
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
function _syc_load(gd, ld, text::String)
    f = joinpath(mktempdir(), "syc.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("load failed")
    return nothing
end
"The term `text` in a fresh term reference."
function _syc_read(ld, text::String)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) || error("read failed")
    return t
end
_syc_assert(gd, ld, text) =
    LK.assert_term!(gd, ld, _syc_read(ld, text), 0, LK.CL_END, nothing, nothing, 0, 0)
"The procedure `name/arity` of `user` as the table holds it: a lookup of the engine would pin it."
_syc_proc(gd, name, arity) = get(
    LK.MODULE_user(gd).procedures, (sym_key(_syca(name)), arity), nothing
)
_syc_refs(p) = Int(@atomic p.references)
_syc_flag(p, f) = (@atomic p.flags) & f != 0
"A foreign frame and a query for `name` on atoms, `nothing` for a variable."
function _syc_open(gd, ld, name, args...)
    proc = LK.lookupProcedure(_syca(name), length(args), LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, max(1, length(args)))
    for (i, x) in enumerate(args)
        x === nothing || (ld.slots[a + i] = LK._atom_word!(ld, _syca(x)))
    end
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    return LK.PL_open_query(gd, ld, nothing, flags, proc, a), fid
end
function _syc_close(ld, qid, fid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return nothing
end

@testset "syc1: lTop is at the end of the arguments when no clause matches (pl-vmi.c S_STATIC)" begin
    gd, ld = _syc_new()
    many = join(("syc_g(k$i, v)." for i in 1:20), "\n")
    _syc_load(
        gd,
        ld,
        """
:- dynamic syc_d/2.
syc_f(a). syc_f(b). syc_f(c).
syc_d(a, x). syc_d(b, y).
$many
"""
    )
    # the frame at 39, its 8 positions, the arguments, the 6 of the foreign frame (test/foreign/test_query.jl). syc_f: the common case of
    # first_clause_static; syc_d, syc_g: the general selection, a dynamic predicate and one with more clauses than MIN_CLAUSES_FOR_INDEX
    for (name, args) in ((:syc_f, (:z,)), (:syc_d, (:z, nothing)), (:syc_g, (:z, nothing)))
        for _ in 1:2                                        # the first call installs the supervisor
            qid, fid = _syc_open(gd, ld, name, args...)
            @test (name, LK.PL_next_solution(gd, ld, qid)) == (name, LK.PL_S_FALSE)
            t = LK.PL_new_term_ref(ld)
            LK.PL_reset_term_refs(ld, t)
            @test (name, t - qid) ==
                (name, 39 + LK.SIZEOF_LOCALFRAME + length(args) + LK.SIZEOF_FLIFRAME)
            _syc_close(ld, qid, fid)
        end
    end
end

# The goals and their errors are swipl 11.1.0's. The first call selects its clause the general way, which sets lTop; from the second call on the static
# fast path finds no clause and lTop is S_STATIC's to set, before the choice point of a frame that must not fail.
@testset "syc1 b: a det/1 and an SSU predicate without a matching clause raise their error at every call (pl-vmi.c S_STATIC)" begin
    vars = join(("_" for _ in 2:16), ",")
    args = join(("v$i" for i in 2:16), ",")
    program = """
:- det(syc_q/16).
syc_q(a,$vars). syc_q(b,$vars).
syc_s(a,$vars) => true.
syc_s(b,$vars) => true.
syc_dt :- catch(syc_q(z,$args), error(determinism_error(syc_q/16,det,fail,property),_), true).
syc_mr :- catch(syc_s(z,$args), error(existence_error(matching_rule,syc_s(z,$args)),_), true).
"""
    for name in (:syc_dt, :syc_mr)
        gd, ld = _syc_new()
        _syc_load(gd, ld, program)
        answers = Any[]
        try                                                 # a wrong lTop can end in an assertion of the engine
            for _ in 1:3
                qid, fid = _syc_open(gd, ld, name)
                push!(answers, LK.PL_next_solution(gd, ld, qid))
                _syc_close(ld, qid, fid)
            end
        catch e
            push!(answers, typeof(e))
        end
        @test (name, answers) == (name, Any[LK.PL_S_LAST, LK.PL_S_LAST, LK.PL_S_LAST])
    end
end

@testset "syc2: put_bound_var stores a bound variable where ARGP points and refuses an unbound one (pl-wam.c)" begin
    gd, ld = _syc_new()
    fr = LK.pushFrame!(ld, ld.lTop)
    base = ld.frames[fr].base
    ld.lTop = LK.argFrameP(base, 4)
    cell = LK.allocGlobalCells!(ld, 2)                      # an unbound cell and a target
    ld.gstack[cell] = LK.word(0)
    foo, other = LK._atom_word!(ld, _syca("syc_foo")), LK.consInt(77)
    vars = (foo, LK.makeRefG(cell), LK.word(0))             # bound, a reference to an unbound cell, unbound
    for (i, w) in enumerate(vars)
        ld.slots[LK.argFrameP(base, i - 1) + 1] = w
    end
    to = LK.argFrameP(base, 3)
    slot = LK.argp_t{_SYC}(LK.ARGP_SLOT, to, ld.placeholder)
    glob = LK.argp_t{_SYC}(LK.ARGP_GLOBAL, cell + 1, ld.placeholder)
    for (i, w) in enumerate(vars), argp in (slot, glob)
        ld.slots[to + 1] = ld.gstack[cell + 1] = other
        rc = LK.put_bound_var(ld, fr, Int(LK.VAROFFSET(i - 1)), argp)
        got = argp === slot ? ld.slots[to + 1] : ld.gstack[cell + 1]
        rest = argp === slot ? ld.gstack[cell + 1] : ld.slots[to + 1]
        @test (i, rc) == (i, i != 3)
        @test (i, got) == (i, i == 3 ? other : w)           # unbound: nothing is written
        @test rest == other
        @test ld.slots[LK.argFrameP(base, i - 1) + 1] == w  # the variable is as it was: not globalised
    end
end

@testset "syc3: open_call_frame fills the slots common to all calls (pl-wam.c)" begin
    gd, ld = _syc_new()
    cl = _syc_assert(gd, ld, "syc_o(1)")
    def = _syc_proc(gd, :syc_o, 1).definition
    fr = LK.pushFrame!(ld, ld.lTop)
    f = ld.frames[fr]
    f.parent = 0
    f.predicate = nothing
    f.clause = LK.newClauseRef(cl, LK.word(0))
    f.fctx = UInt(24)
    pc = LK.Code{_SYC}(cl.codes, cl.literals, 2)
    @test LK.open_call_frame(f, 7, def, pc) === nothing
    @test f.parent == 7 && f.predicate === def
    @test f.programPointer.codes === cl.codes && f.programPointer.pc == 2
    @test f.clause === nothing && f.fctx == 0
    @test ld.environment_frame != fr                        # the caller makes it the current frame
end

# (A, op, B) and what swipl 10.1.20 -O prints for `X is A op B`: around the limits of a 64-bit integer, where the instructions leave their
# integer path, and around those of a tagged integer of 56 bits.
const _SYC_ARITH = (
    (9223372036854775807, "+", 1) => "9223372036854775808",
    (9223372036854775806, "+", 1) => "9223372036854775807",
    (typemin(Int64), "+", -1) => "-9223372036854775809",
    (-9223372036854775807, "+", -1) => "-9223372036854775808",
    (3037000500, "*", 3037000500) => "9223372037000250000",
    (3037000499, "*", 3037000499) => "9223372030926249001",
    (-4611686018427387904, "*", 2) => "-9223372036854775808",
    (-4611686018427387905, "*", 2) => "-9223372036854775810",
    (4611686018427387904, "*", 2) => "9223372036854775808",
    (36028797018963966, "+", 1) => "36028797018963967",
    (36028797018963967, "+", 1) => "36028797018963968",
    (-36028797018963967, "+", -1) => "-36028797018963968",
    (-36028797018963968, "+", -1) => "-36028797018963969"
)

@testset "syc4: A_ADD, A_MUL, A_VAR and A_FIRSTVAR_IS at the limits of their integer paths (pl-vmi.c)" begin
    gd, ld = _syc_new()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_OPTIMISE)           # arithmetic is compiled inline
    rows = join(
        (
            "syc_r$i :- syc_$(op == "+" ? "add" : "mul")($a, $b, R), R == $want." for
            (i, ((a, op, b), want)) in enumerate(_SYC_ARITH)
        ), "\n"
    )
    _syc_load(
        gd,
        ld,
        """
syc_add(A, B, R) :- X is A + B, R = X.
syc_mul(A, B, R) :- X is A * B, R = X.
$rows
"""
    )
    for name in (:syc_add, :syc_mul)
        codes =
            LK.lookupProcedure(_syca(name), 3, LK.MODULE_user(gd)).definition.impl_clauses.first_clause.clause.codes
        @test LK.A_FIRSTVAR_IS in codes
    end
    for (i, (row, _)) in enumerate(_SYC_ARITH)
        qid, fid = _syc_open(gd, ld, "syc_r$i")
        @test (row, LK.PL_next_solution(gd, ld, qid)) == (row, LK.PL_S_LAST)
        _syc_close(ld, qid, fid)
    end
    # the integer path itself: the two numbers are replaced by the result, no query needed
    argp = LK.argp_t{_SYC}(LK.ARGP_SLOT, 0, ld.placeholder)
    for (f, want) in ((LK._vmi_a_add!, 13), (LK._vmi_a_mul!, 42))
        top = ld.arith_top
        for v in (6, 7)
            n = LK._number_alloc!(ld)
            n.i = v
            n.type = LK.V_INTEGER
        end
        @test f(ld, 0, 0, argp, LK.code[], _SYC[], 0) == LK._TS_NEXT
        @test ld.arith_top == top + 1
        r = ld.arith_numbers[top + 1]
        @test r.type === LK.V_INTEGER && r.i == want
        LK._number_free!(ld, 1)
    end
end

@testset "syc5: discardForeignFrame leaves no context, so the frame is not discarded again (pl-wam.c)" begin
    gd, ld = _syc_new()
    proc = LK.isCurrentProcedure(sym_key(_syca("atom_concat")), 3, LK.MODULE_system(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 3)
    ld.slots[a + 3] = LK._atom_word!(ld, _syca("abc"))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_TRUE
    fr = ld.choices[ld.BFR].frame
    @test ld.frames[fr].fctx != 0
    LK.discardForeignFrame(ld, fr)
    @test ld.frames[fr].fctx == 0
    _syc_close(ld, qid, fid)
end

@testset "syc6: a clause counts the procedures and modules it calls, freeClause gives them back (pl-comp.c register_clause_symbols)" begin
    gd, ld = _syc_new()
    m = LK.lookupModule(gd, _syca("syc_m"))
    @atomic m.gc_flags |= LK.MG_TEMPORARY                   # references to a permanent module are not counted
    mrefs = Int(@atomic m.gc_references)
    cl = _syc_assert(
        gd, ld, "(syc_p(1) :- syc_q(2), syc_q(3), syc_m:syc_r, '@'(syc_s, syc_m), true)"
    )
    @test cl isa LK.Clause && LK.I_CALLM in cl.codes && LK.I_CALLATM in cl.codes
    q, s = _syc_proc(gd, :syc_q, 1), _syc_proc(gd, :syc_s, 0)
    r = get(m.procedures, (sym_key(_syca("syc_r")), 0), nothing)
    @test _syc_refs.((q, r, s)) == (2, 1, 1)                # the compiler's own references are gone
    @test Int(@atomic m.gc_references) - mrefs == 2         # I_CALLM's and the context of I_CALLATM, whose first operand is NULL
    @test _syc_refs(_syc_proc(gd, :syc_p, 1)) == 0          # assert_term's reference
    LK.freeClause!(gd, cl, ld)
    @test _syc_refs.((q, r, s)) == (0, 0, 0)
    @test Int(@atomic m.gc_references) == mrefs
end

@testset "syc7: a clause that does not compile leaves no reference (pl-comp.c release_compile_procs)" begin
    gd, ld = _syc_new(LK.GC_CODE_PROCEDURE)
    @test _syc_assert(gd, ld, "(syc_p(1) :- syc_q(2), syc_r, 1)") === nothing
    @test ld.exception_term != 0                            # type_error(callable, _)
    for (name, arity) in ((:syc_q, 1), (:syc_r, 0))
        p = _syc_proc(gd, name, arity)
        @test (name, _syc_refs(p)) == (name, 0)
        @test _syc_flag(p, LK.PROC_VOLATILE) && !_syc_flag(p, LK.PROC_PINNED)
        @test LK.isCurrentProcedureRef(
            ld, sym_key(_syca(name)), arity, LK.MODULE_user(gd)
        ) === nothing
        @test _syc_refs(p) == 0                             # a volatile procedure is given back at once
    end
    @test _syc_refs(_syc_proc(gd, :syc_p, 1)) == 0
end

@testset "syc8: a clause added to a procedure that is not pinned keeps its definition (pl-comp.c assert_proc)" begin
    for (level, counted) in ((LK.GC_CODE_PROCEDURE, true), (LK.GC_CODE_CLAUSE, false))
        gd, ld = _syc_new(level)
        cl = _syc_assert(gd, ld, "syc_d(1)")
        p = _syc_proc(gd, :syc_d, 1)
        def = p.definition
        @test _syc_flag(p, LK.PROC_PINNED) == !counted && !_syc_flag(p, LK.PROC_VOLATILE)
        @test _syc_refs(p) == 0
        @test ((cl.flags & LK.CL_DEF_REF) != 0) == counted
        @test def.clause_refs == 1 + counted
        LK.freeClause!(gd, cl, ld)
        @test def.clause_refs == 1
    end
end

@testset "syc9: the copy of a clause has references of its own, and none to its definition (pl-proc.c copy_predicate_clauses)" begin
    gd, ld = _syc_new(LK.GC_CODE_PROCEDURE)
    cl = _syc_assert(gd, ld, "(syc_c(1) :- syc_q(2), true)")
    q = _syc_proc(gd, :syc_q, 1)
    @test (cl.flags & LK.CL_DEF_REF) != 0 && _syc_refs(q) == 1
    t = _syc_read(ld, "v(syc_c/1, syc_e/1)")
    a = LK.PL_new_term_refs(ld, 2)
    for i in 1:2
        LK._PL_get_arg(ld, i, t, a + i - 1)
    end
    @test LK.pl_copy_predicate_clauses2_va(ld, a, 2, _SYC_CTX) == LK.FTRUE
    to = _syc_proc(gd, :syc_e, 1)
    cl2 = to.definition.impl_clauses.first_clause.clause
    @test cl2 !== cl && cl2.predicate === to.definition
    @test (cl2.flags & LK.CL_DEF_REF) == 0 && _syc_flag(to, LK.PROC_PINNED)
    @test _syc_refs(q) == 2
    LK.freeClause!(gd, cl2, ld)
    @test _syc_refs(q) == 1 && (cl.flags & LK.CL_DEF_REF) != 0
end

@testset "syc10: a clause of a file over a weak import belongs to the new, local definition (pl-comp.c assert_proc (*))" begin
    gd, ld = _syc_new()
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT)
    old = _syc_assert(gd, ld, "syc_m:syc_i(1)")
    def = old.predicate
    user = LK.MODULE_user(gd)
    @test LK.importDefinitionModule(gd, ld, user, def, Int(LK.PROC_WEAK))
    p = _syc_proc(gd, :syc_i, 1)
    @test p.definition === def
    loc = LK.sourceloc{_SYC}(_syca("syc_file"), 1)
    t = _syc_read(ld, "syc_i(2)")
    cl = LK.assert_term!(gd, ld, t, user.index, LK.CL_END, nothing, loc, 0, 0)
    @test cl isa LK.Clause
    @test _syc_proc(gd, :syc_i, 1) === p && p.definition !== def
    @test cl.predicate === p.definition && p.definition.module_ == user.index
    @test p.definition.impl_clauses.first_clause.clause === cl
    @test def.impl_clauses.number_of_clauses == 1           # the imported predicate has its clause only
    @test _syc_flag(p, LK.PROC_PINNED) && (cl.flags & LK.CL_DEF_REF) == 0
end

@testset "syc11: a sweep keeps the empty chunks with the most slots (pl-atom.c returnEmptyLocalChunks, countLocalSlots)" begin
    mask(n) = n == 64 ? typemax(UInt64) : (UInt64(1) << n) - UInt64(1)
    # (keep, the slots of the chunks that stay): the chunk in use has 8, so 52 more need the one of 64, 65 more that and one of 40
    for (keep, want) in (
        (0, [8]),
        (8, [8]),
        (60, [8, 64]),
        (72, [8, 64]),
        (73, [8, 40, 64]),
        (200, [8, 40, 40, 64])
    )
        _, ld = _syc_new()
        al = ld.atoms_local
        empty!(al.chunks)                                   # what the setup left
        empty!(ld.atoms.local_pool)
        for (slots, used) in ((40, 0), (64, 0), (0, 0), (40, 0), (8, 1))
            LK.getLocalChunk(ld.atoms, ld)
            c = LK.localChunk(ld.atoms, al.chunks[end])
            c.avail = mask(slots)
            c.used = UInt64(used)
        end
        chunks = copy(al.chunks)
        ls = LK.countLocalSlots(ld.atoms, ld)
        @test (ls.slots, ls.empty, ls.empty_slots) == (152, 4, 144)
        LK.returnEmptyLocalChunks(ld.atoms, keep, ld)
        @test (
            keep, sort([count_ones(LK.localChunk(ld.atoms, i).avail) for i in al.chunks])
        ) == (keep, want)
        gone = setdiff(chunks, al.chunks)
        @test all(i -> (@atomic LK.localChunk(ld.atoms, i).owner) === nothing, gone)
        @test sort(ld.atoms.local_pool) == sort(filter(!=(chunks[3]), gone))    # one without slots is not used again
        ls = LK.countLocalSlots(ld.atoms, ld)
        @test (ls.slots, ls.empty) == (sum(want), length(want) - 1)
    end
end
