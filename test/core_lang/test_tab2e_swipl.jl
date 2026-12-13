# ORIGINAL: rows for the TAB2E piece of pl-tabling.c at 18168e62 (10.1.20 has the same text at these lines): the last pure-logic functions
# of the file that carried no `# PORT:` marker: `TNOT`/`UNTNOT` (:3588-3596), `collect_orphan_dynamic_table` (:4584-4594), `unify_arg_term`
# (:5445-5453), `idg_flag_name` (:9003-9024, O_DEBUG), `pair_hash` (:9347-9353) and `tbl_is_predicate_attribute` (:11494-11508).
#   * Oracle: none. Every function is internal to the C file: swipl 10.1.20 has no predicate that returns the record tag, the flag names,
#     the pair hash or the attribute test on its own. The expected values are written by hand from the C text, each with its
#     arithmetic in a comment; the `pair_hash` words were computed with Python integers masked to 64 bits (the C text is `uint64_t`
#     arithmetic), not with Julia, so the rows do not test Julia against itself.
#   * `unify_arg_term` and `collect_orphan_dynamic_table` are WIRED (`unify_dependency` and `sweep_orphan_dynamic_tables` call them), the
#     other four have no caller (see the DIVERGES of each). The wired two are also covered by their callers' own files
#     (test_tabling_worklist_swipl.jl, test_tabling_abolish_swipl.jl), which tools/mutants/TAB2E.py lists as targets.
#   * UNVERIFIED (nothing was compiled or run when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE: the rows build terms through the term layer (`putSlotValue!`) and read them through the FLI
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TE = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tes(x) = lk_sym(_TE, Symbol(x))

@testset "te01: TNOT sets bit 0 of a record word when asked, UNTNOT clears it (pl-tabling.c:3588-3596)" begin
    # TNOT(r, is_tnot) = r | is_tnot
    @test LK.TNOT(UInt(0x1000), true) == UInt(0x1001)
    @test LK.TNOT(UInt(0x1000), false) == UInt(0x1000)
    @test LK.TNOT(UInt(0x1001), true) == UInt(0x1001)               # already set: no carry into bit 1
    @test LK.TNOT(UInt(0x1001), false) == UInt(0x1001)              # `false` never clears
    @test LK.TNOT(UInt(0), true) == UInt(1)
    # UNTNOT(r) = r & ~1
    @test LK.UNTNOT(UInt(0x1001)) == UInt(0x1000)
    @test LK.UNTNOT(UInt(0x1000)) == UInt(0x1000)
    @test LK.UNTNOT(UInt(1)) == UInt(0)
    @test LK.UNTNOT(typemax(UInt)) == typemax(UInt) - UInt(1)       # only bit 0 goes
    @test LK.UNTNOT(UInt(0x1003)) == UInt(0x1002)                   # bit 1 stays
    # the pair round-trips an even (aligned) record word, and IS_TNOT's bit is the bit TNOT sets
    for r in (UInt(0x10), UInt(0xdeadbee0), UInt(0x7ffffffffffffff0))
        for b in (false, true)
            @test LK.UNTNOT(LK.TNOT(r, b)) == r
            @test (LK.TNOT(r, b) & UInt(1) != 0) == b
        end
    end
end

@testset "te02: idg_flag_name joins the names of the idg_changed flag bits with | (pl-tabling.c:9003-9024)" begin
    N, M, F = LK.IDG_CHANGED_NODE, LK.IDG_CHANGED_MONO, LK.IDG_PROPAGATE_FORCE
    @test (N, M, F) == (1, 2, 4)                                    # IDG_CHANGED_NODE 0x1, IDG_CHANGED_MONO 0x2, IDG_PROPAGATE_FORCE 0x4
    @test LK.idg_flag_name(0) == ""
    @test LK.idg_flag_name(N) == "NODE"
    @test LK.idg_flag_name(M) == "MONO"
    @test LK.idg_flag_name(F) == "FORCE"
    @test LK.idg_flag_name(N | M) == "NODE|MONO"
    @test LK.idg_flag_name(N | F) == "NODE|FORCE"
    @test LK.idg_flag_name(M | F) == "MONO|FORCE"
    @test LK.idg_flag_name(N | M | F) == "NODE|MONO|FORCE"
    # the order is fixed (NODE, MONO, FORCE), whatever the order the bits were set in; other bits name nothing
    @test LK.idg_flag_name(F | N) == "NODE|FORCE"
    @test LK.idg_flag_name(8) == ""
    @test LK.idg_flag_name(8 | M) == "MONO"
    @test LK.idg_flag_name(0x70 | N | F) == "NODE|FORCE"
end

@testset "te03: pair_hash is the 64-bit multiply-xor-shift of pl-tabling.c:9347-9353" begin
    # h = a*0x9e3779b97f4a7c15; h ^= b*0xc2b2ae3d27d4eb4f; result h ^ (h>>29), all modulo 2^64.
    # The words below were computed with Python integers masked to 64 bits (see the file head).
    @test LK.pair_hash(UInt(0), UInt(0)) == UInt(0x0000000000000000)
    @test LK.pair_hash(UInt(1), UInt(0)) == UInt(0x9e3779bd8ef1b1de)
    @test LK.pair_hash(UInt(0), UInt(1)) == UInt(0xc2b2ae3b32419aa6)
    @test LK.pair_hash(UInt(1), UInt(1)) == UInt(0x5c85d786bcb02b78)
    @test LK.pair_hash(UInt(2), UInt(3)) == UInt(0x7476f9c62a5df7eb)
    @test LK.pair_hash(UInt(3), UInt(2)) == UInt(0x5fc33154cc6f2810)      # the pair is ordered
    @test LK.pair_hash(typemax(UInt), UInt(1)) == UInt(0xa37a287ebcb02b79)  # the products wrap
    @test LK.pair_hash(UInt(0x123456789abcdef0), UInt(0xfedcba9876543210)) ==
        UInt(0xa9dd53a953003620)
    # 2^63 times an odd constant is 2^63 on either side: the two words collide (as in C)
    @test LK.pair_hash(UInt(1) << 63, UInt(0)) == UInt(0x8000000400000000)
    @test LK.pair_hash(UInt(0), UInt(1) << 63) == UInt(0x8000000400000000)
end

@testset "te04: tbl_is_predicate_attribute is true for the eleven tabling attributes only (pl-tabling.c:11494-11508)" begin
    # the `||` chain of the C function: abstract, subgoal_abstract, answer_abstract, max_answers, monotonic, incremental, tshared,
    # opaque, lazy, tabled, tabled_variant
    names = [
        "abstract", "subgoal_abstract", "answer_abstract", "max_answers", "monotonic",
        "incremental", "tshared", "opaque", "lazy", "tabled", "tabled_variant"
    ]
    @test length(names) == 11 && allunique(names)
    for n in names
        @test LK._tbl_is_predicate_attribute(_TE, sym_key(_tes(n)))
    end
    # the neighbours that are NOT in the chain: other predicate attributes, near spellings, the empty atom
    for n in (
        "shared", "dynamic", "number_of_clauses", "tabled_variants", "table", "answer",
        "subgoal",
        "Abstract", "monotone", "incrementals", "thread_local", "volatile", ""
    )
        @test !LK._tbl_is_predicate_attribute(_TE, sym_key(_tes(n)))
    end
end

# the dependency term of a worklist suspension has five arguments; `dep(1, f(2), g(h(3)), X, 5)`
const _TE_DEP = ["1", "f(2)", "g(h(3))", "_", "5"]

"A term reference holding `dep(1, f(2), g(h(3)), X, 5)`."
function _te_dep(ld)
    t = LK.PL_new_term_refs(ld, 1)
    x = mk_var(_TE, LK.fresh_var_keys!(1))
    cmp(name, args...) = mk_expr(_TE, _TE[_tes(name), args...])
    dep = cmp(
        "dep", lk_gnd(_TE, 1), cmp("f", lk_gnd(_TE, 2)), cmp("g", cmp("h", lk_gnd(_TE, 3))),
        x, lk_gnd(_TE, 5)
    )
    LK.putSlotValue!(ld, t + 1, dep, LK.PutVarMap())
    return t
end

"The term `t` as text: variables `_`, integers, `name(arg,..)` otherwise."
function _te_text(ld, t::LK.term_t)::String
    LK.PL_is_variable(ld, t) && return "_"
    n = LK.PL_get_integer(ld, t)
    n === nothing || return string(n)
    na = LK.PL_get_name_arity(ld, t)
    na === nothing && return "?"
    name = String(lk_name(na[1]))
    na[2] == 0 && return name
    parts = String[]
    for i in 1:na[2]
        a = LK.PL_new_term_refs(ld, 1)
        @assert LK._PL_get_arg(ld, i, t, a)
        push!(parts, _te_text(ld, a))
    end
    return name * "(" * join(parts, ",") * ")"
end

@testset "te05: unify_arg_term binds a fresh variable to argument i of the dependency (pl-tabling.c:5445-5453)" begin
    gd = LK.PL_global_data{_TE}()
    ld = LK.PL_local_data{_TE}(gd)
    t = _te_dep(ld)
    @test _te_text(ld, t) == "dep(" * join(_TE_DEP, ",") * ")"
    tmp = LK.PL_new_term_ref(ld)

    # every argument, each into its own fresh variable
    for i in 1:5
        a = LK.PL_new_term_ref(ld)
        @test LK.unify_arg_term(ld, a, t, i, tmp)
        @test _te_text(ld, a) == _TE_DEP[i]
    end

    # the link is the term's own argument, not a copy: binding the output binds the variable inside `dep`
    a4 = LK.PL_new_term_ref(ld)
    @test LK.unify_arg_term(ld, a4, t, 4, tmp)
    @test LK.PL_is_variable(ld, a4)
    @test LK.PL_unify_integer(ld, a4, 7)
    @test _te_text(ld, t) == "dep(1,f(2),g(h(3)),7,5)"

    # a term that is no compound: false, the output stays unbound (an argument number past the arity is not
    # tested: `_PL_get_arg` does not check it, as upstream's, whose caller tests `isTerm` and the arity itself)
    a6 = LK.PL_new_term_ref(ld)
    n = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, n + 1, lk_gnd(_TE, 3), LK.PutVarMap())
    @test !LK.unify_arg_term(ld, a6, n, 1, tmp)
    @test LK.PL_is_variable(ld, a6)
end

@testset "te05b: unify_dependency fails on a dependency that is no compound and binds none of A0..A0+4 (pl-tabling.c:5482-5540)" begin
    gd = LK.PL_global_data{_TE}()
    ld = LK.PL_local_data{_TE}(gd)
    wl = LK.tbl_worklist{_TE}()
    a0 = LK.PL_new_term_refs(ld, 5)
    n = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, n + 1, lk_gnd(_TE, 3), LK.PutVarMap())
    for (answer, unified) in ((0, false), (0, true), (5, false), (5, true))
        @test !LK.unify_dependency(ld, a0, n, wl, answer, unified)
        for i in 0:4
            @test LK.PL_is_variable(ld, a0 + i)
        end
    end
end

# ---- collect_orphan_dynamic_table (pl-tabling.c:4584-4594) ----
# the program of test_tab2c_swipl.jl: private incremental tables `ti_p/1` over `ti_r/1`
const _TE_PROGRAM = raw"""
:- table ti_p/1 as incremental.
:- table ti_r/1 as incremental.
:- dynamic([ti_d/1], [incremental(true)]).
ti_d(1).
ti_r(X) :- ti_d(X).
ti_p(X) :- ti_r(X).
"""

"A database with `_TE_PROGRAM` loaded: `(gd, ld, definition of ti_p/1, definition of ti_r/1)`."
function _te_db()
    f = joinpath(mktempdir(), "tab2e.pl")
    write(f, _TE_PROGRAM)
    gd = LK.PL_global_data{_TE}()
    ld = LK.PL_local_data{_TE}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    def(n) = begin
        proc = LK.isCurrentProcedure(sym_key(_tes(n)), 1, LK.MODULE_user(gd))
        @assert proc !== nothing
        proc.definition
    end
    return gd, ld, def("ti_p"), def("ti_r")
end

"The complete private answer table of `user:Name(_)` of the definition `def`, with its IDG node (as test_tab2c_swipl.jl makes it)."
function _te_table!(ld, def, name::String)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    a = mk_var(_TE, LK.fresh_var_keys!(1))
    variant = mk_expr(_TE, _TE[_tes(":"), _tes("user"), mk_expr(_TE, _TE[_tes(name), a])])
    LK.putSlotValue!(ld, t + 1, variant, LK.PutVarMap())
    atrie = LK.get_answer_table(ld, def, t, t + 1, Int(LK.AT_CREATE))
    @assert atrie !== nothing
    atrie.flags |= LK.TRIE_COMPLETE
    LK.PL_close_foreign_frame(ld, fid)
    atrie.IDG = LK.idg_new(ld, atrie)
    return atrie
end

@testset "te06: collect_orphan_dynamic_table adds the table of a variant-table node to the buffer only when it is an orphan dynamic table (pl-tabling.c:4584-4594)" begin
    gd, ld, dp, dr = _te_db()
    ap = _te_table!(ld, dp, "ti_p")
    ar = _te_table!(ld, dr, "ti_r")
    vtrie = gd.tries[ld.tabling.variant_table]
    @test vtrie.value_count == 2
    @test ap.variant != 0 && ar.variant != 0 && ap.variant != ar.variant

    # complete tables are no orphan dynamic tables: nothing is collected, either node
    b = typeof(ap)[]
    @test LK.collect_orphan_dynamic_table(gd, vtrie, ap.variant, b) === nothing
    @test LK.collect_orphan_dynamic_table(gd, vtrie, ar.variant, b) === nothing
    @test isempty(b)

    # a dynamic pseudo table with no dependent is: only the node of THAT table adds it
    ar.worklist = LK.WL_DYNAMIC
    @test LK.orphan_dynamic_table(ar) && !LK.orphan_dynamic_table(ap)
    @test LK.collect_orphan_dynamic_table(gd, vtrie, ap.variant, b) === nothing
    @test isempty(b)
    @test LK.collect_orphan_dynamic_table(gd, vtrie, ar.variant, b) === nothing
    @test length(b) == 1 && b[1] === ar

    # both orphans: the buffer keeps the order of the calls
    ap.worklist = LK.WL_DYNAMIC
    b2 = typeof(ap)[]
    LK.collect_orphan_dynamic_table(gd, vtrie, ar.variant, b2)
    LK.collect_orphan_dynamic_table(gd, vtrie, ap.variant, b2)
    @test length(b2) == 2 && b2[1] === ar && b2[2] === ap

    # a node without a value (the root of the variant table) adds nothing
    b3 = typeof(ap)[]
    @test vtrie.nodes[1].value == 0
    LK.collect_orphan_dynamic_table(gd, vtrie, 1, b3)
    @test isempty(b3)

    # a dynamic table with a dependent (an affected edge) is no orphan: not collected
    ap.worklist = LK.WL_DYNAMIC
    ar.worklist = LK.WL_DYNAMIC
    @test LK.idg_add_child(ld, ap.IDG, ar.IDG, 0, 0)            # ar affects ap: ar has a dependent
    @test !LK.orphan_dynamic_table(ar) && LK.orphan_dynamic_table(ap)
    b4 = typeof(ap)[]
    LK.collect_orphan_dynamic_table(gd, vtrie, ar.variant, b4)
    LK.collect_orphan_dynamic_table(gd, vtrie, ap.variant, b4)
    @test length(b4) == 1 && b4[1] === ap
end

@testset "te07: sweep_orphan_dynamic_tables deletes the collected orphans through the callback (pl-tabling.c:4596-4630)" begin
    gd, ld, dp, dr = _te_db()
    ap = _te_table!(ld, dp, "ti_p")
    ar = _te_table!(ld, dr, "ti_r")
    vtrie = gd.tries[ld.tabling.variant_table]
    @test vtrie.value_count == 2

    # below the threshold nothing runs; at it, with no orphan, nothing is deleted and the count resets
    ld.tabling.dyn_orphan_events = LK.DYN_ORPHAN_SWEEP_MIN - 1
    @test LK.sweep_orphan_dynamic_tables(ld) === nothing
    @test ld.tabling.dyn_orphan_events == LK.DYN_ORPHAN_SWEEP_MIN - 1
    ld.tabling.dyn_orphan_events = LK.DYN_ORPHAN_SWEEP_MIN
    @test LK.sweep_orphan_dynamic_tables(ld) === nothing
    @test ld.tabling.dyn_orphan_events == 0
    @test vtrie.value_count == 2

    # one orphan dynamic table: the sweep deletes that one and keeps the other
    ar.worklist = LK.WL_DYNAMIC
    ld.tabling.dyn_orphan_events = LK.DYN_ORPHAN_SWEEP_MIN
    @test LK.sweep_orphan_dynamic_tables(ld) === nothing
    @test ld.tabling.dyn_orphan_events == 0
    @test vtrie.value_count == 1
    @test ar.IDG === nothing                                    # delete_dynamic_table cleared the node first
    @test ap.IDG !== nothing                                    # the complete table is untouched
end
