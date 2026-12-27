# ORIGINAL: white-box rows for mutants of WAM1, WAM3, S13YLD and VMIPLAN1 (tools/mutants): no swipl-devel counterpart.
# test/core_lang/test_s13mut21.jl: no database is booted (`setupProlog`), and nothing goes on after a check that its fault fails: a foreign
# frame left current above a lowered `lTop` becomes its own parent when the next one opens, and every later walk over the frames is endless.
# Expected values: hand-written from the C at 18168e629eab with its line; no predicate shows these fields.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — white-box on the engine; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M21 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot, with a foreign frame open."
function _m21_engine()
    gd = LK.setupProlog(_M21)
    ld = LK.PL_local_data{_M21}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# pl-wam.c:1528-1538: `PushPtr(p); rc = ensureGlobalSpace(0, ALLOW_GC); PopPtr(p); if ( !rc ) return false; (tTop++)->address = p;`. Room is the
# modelled size of the global stack (pl-incl.h:2662-2668, `hasGlobalSpace_(n+BIND_GLOBAL_SPACE)`: gTop+n+7 <= gMax), not `stacks_limit`: with
# gMax AT gTop+7, 0 cells fit and 1 does not, and the limit of 0 refuses the growth a request for 1 would ask for.
@testset "grow_trail_ptr asks for no cell of the global stack (WAM1-trail-space-one)" begin
    _, ld = _m21_engine()
    q = LK.allocGlobalCells!(ld, 1)
    ld.gstack[q] = LK.word(0)
    n = length(ld.trail)
    limit, size = ld.stacks_limit, ld.global_size
    ld.stacks_limit = 0
    ld.global_size += ld.gTop + LK.BIND_GLOBAL_SPACE - LK._globalMax(ld)
    @test LK._hasGlobalSpace(ld, LK.BIND_GLOBAL_SPACE)
    @test !LK._hasGlobalSpace(ld, 1 + LK.BIND_GLOBAL_SPACE)
    done = LK.grow_trail_ptr(ld, q)
    ld.stacks_limit, ld.global_size = limit, size
    @test done
    @test length(ld.trail) == n + 1
    @test LK.PL_exception(ld, 0) == 0
end

# pl-wam.c:2809-2811: `lTop = e_top; while ( fli_context > (FliFrame)lTop ) fli_context = fli_context->parent;`
@testset "dbg_except_unwind_ltop leaves $n foreign frame(s) above lTop ($row)" for (
    n, row
) in (
    (1, "WAM3-dbg-no-fli-walk"), (2, "WAM3-dbg-one-frame-left")
)
    gd, ld = _m21_engine()
    outer = ld.fli_context
    proc = LK.lookupProcedure(lk_sym(_M21, Symbol("true")), 0, LK.MODULE_system(gd))
    LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, 0)
    top = ld.lTop
    ld.lTop += 3
    for _ in 1:n
        @test LK.PL_open_foreign_frame(ld) > top
    end
    @test ld.fli_context != outer
    LK.dbg_except_unwind_ltop(ld)
    @test ld.lTop == top
    @test ld.fli_context == outer
end

# pl-wam.c:3896-3904, the resume after I_YIELD: `fid = QF->foreign_frame; QF->foreign_frame = 0; PL_close_foreign_frame(fid);`. The frame of the
# answer that follows is then opened inside the caller's, as the first one's was; I_YIELD (pl-vmi.c:2410-2450) answers its second argument.
@testset "the resume after a yield closes the yield's foreign frame (S13YLD-3)" begin
    gd, ld = _m21_engine()
    outer = ld.fli_context
    name = lk_sym(_M21, :s13m21_yield)
    proc = LK.lookupProcedure(name, 2, LK.MODULE_user(gd))
    head = mk_expr(_M21, _M21[name, lk_var(_M21, UInt64(1)), lk_var(_M21, UInt64(2))])
    clause = LK.compileClause(
        gd, ld, head, lk_sym(_M21, Symbol("\$yield")), proc, LK.MODULE_user(gd)
    )
    @assert LK.assertProcedure!(gd, ld, proc, clause, LK.CL_END) !== nothing
    args = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, args, lk_sym(_M21, :a))
    LK.putSlotValue!(ld, args + 2, lk_gnd(_M21, 256), LK.PutVarMap())
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS | LK.PL_Q_ALLOW_YIELD
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, args)
    @test Int(LK.PL_next_solution(gd, ld, qid)) == 256
    @test sym_text(lk_answer(ld, LK.PL_yielded(ld, qid))) == "a"
    yielded = ld.fli_context
    @test yielded != outer && ld.fliframes[yielded].parent == outer
    @test Int(LK.PL_next_solution(gd, ld, qid)) in
        (Int(LK.PL_S_TRUE), Int(LK.PL_S_LAST))
    @test ld.fli_context != 0 &&
        (ld.fli_context == outer || ld.fliframes[ld.fli_context].parent == outer)
end

"The atom `name`."
_m21_atom(name) = lk_sym(_M21, Symbol(name))

"The compound `name(xs...)`."
_m21_f(name, xs...) = mk_expr(_M21, _M21[_m21_atom(name), xs...])

"Add the clause `head :- goals` to `module_`, compiled here: no file is loaded."
function _m21_clause!(gd, ld, head, module_, goals...)
    name = kind(head) === SYM ? head : child(head, 1)
    n = kind(head) === SYM ? 0 : nchildren(head) - 1
    body = foldr((a, b) -> _m21_f(",", a, b), goals)
    proc = LK.lookupProcedure(name, n, module_)
    clause = LK.compileClause(gd, ld, head, body, proc, module_)
    @assert LK.assertProcedure!(gd, ld, proc, clause, LK.CL_END) !== nothing
    return proc
end

# pl-vmi.c I_VAR: `if ( unlikely(!truePrologFlag(PLFLAG_VMI_BUILTIN)) ) VMH_GOTO(debug_pred1, FUNCTOR_var1, p);`. With the flag on, var/1 in a body
# is no call; with the flag off swipl 10.1.20 counts one inference more (test_vmiplan1_swipl.jl, inf_vb05). Without a boot: with the fault each
# var(X) of the boot calls var/1, and CI had no verdict.
@testset "var/1 in a body is no call while vmi_builtin is on (VMIPLAN1-m13)" begin
    gd, ld = _m21_engine()
    user = LK.MODULE_user(gd)
    x = lk_var(_M21, UInt64(1))
    nop = _m21_atom("true")
    v = _m21_clause!(gd, ld, _m21_f("s13m21_v", x), user, nop, _m21_f("var", x), nop)
    n = _m21_clause!(gd, ld, _m21_f("s13m21_n", x), user, nop, nop, nop)
    @test LK.truePrologFlag(ld, LK.PLFLAG_VMI_BUILTIN)
    count(proc) = begin
        before = ld.statistics.inferences
        t = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_NORMAL, proc, t)
        Int(ld.statistics.inferences - before)
    end
    @test count(v) == count(n)
end

"Run the goal `proc` of no arguments as `'\$profile'/4` does, the ports classic; the engine's call tree is left for the caller."
function _m21_profile(gd, ld, proc)
    ld.profile.ports_control = LK.PROFC_CLASSIC
    LK.resetProfiler(ld)
    ld.profile.active = LK.PROF_CPU
    LK.updateAlerted(ld)
    @test LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_NORMAL, proc, 0)
    ld.profile.active = LK.PROF_INACTIVE
    LK.updateAlerted(ld)
    return nothing
end

"The nodes under node `parent` (0: the roots) as `name => (calls, recur, exits, index)`."
function _m21_nodes(ld, parent::Int)
    p = parent == 0 ? ld.profile.roots : LK.prof_node_at(ld, parent).siblings
    out = Dict{String, NTuple{4, Int}}()
    while p != 0
        n = LK.prof_node_at(ld, p)
        out[sym_text(n.handle.name)] = (n.calls, n.recur, n.exits, p)
        p = n.next
    end
    return out
end

"The node at the end of the path `names` from the roots."
_m21_node(ld, names...)::Int =
    foldl((p, name) -> _m21_nodes(ld, p)[name][4], names; init=0)

# Three profiler sites. test_vmiplan1_swipl.jl's rows p_m7 and p_m8 run the first two, but see no difference: setup_call_cleanup/3 is
# noprofile, so its frame has the node of its caller, and with_output_to/2's own exit goes up the same chain.
# Expected for these two: swipl 10.1.20, '$profile'(G, cputime, classic, 1000.0) and '$prof_procedure_data'/8.

# pl-vmi.c:2252-2272 exit_watched. prolog_frame_attribute/3 sets FR_NOTIFY on the frame it reads (pl-trace.c:2509), so s13m21_w's exit is watched.
# swipl: the one caller of the goal after it is the clause, not s13m21_w.
@testset "a watched frame's exit goes back to its parent's node (VMIPLAN1-m44)" begin
    gd, ld = _m21_engine()
    user = LK.MODULE_user(gd)
    f = lk_var(_M21, UInt64(1))
    nop = _m21_atom("true")
    _m21_clause!(
        gd, ld, _m21_atom("s13m21_w"), user, _m21_f("prolog_current_frame", f),
        _m21_f("prolog_frame_attribute", f, _m21_atom("level"), lk_var(_M21, UInt64(2))),
        nop
    )
    _m21_clause!(gd, ld, _m21_atom("s13m21_o"), user, nop)
    run = _m21_clause!(
        gd, ld, _m21_atom("s13m21_run"), user, _m21_atom("s13m21_w"),
        _m21_atom("s13m21_o"), nop
    )
    _m21_profile(gd, ld, run)
    under = _m21_nodes(ld, _m21_node(ld, "\$c_call_prolog", "s13m21_run"))
    @test sort!(collect(keys(under))) == ["s13m21_o", "s13m21_w"]
    @test under["s13m21_w"][1:3] == (1, 0, 1)
end

# pl-vmi.c:2380-2389 I_EXITQUERY. format/2 with two ~@ runs two queries in one foreign call. swipl: format/2's callee '$c_call_prolog'/0 has 2
# calls and 2 exits; a query that leaves its own top frame's node current makes the second one a recursive call.
@testset "a query's exit goes back to the node that opened it (VMIPLAN1-m46)" begin
    gd, ld = _m21_engine()
    user = LK.MODULE_user(gd)
    nop = _m21_atom("true")
    for name in ("s13m21_n", "s13m21_o")
        _m21_clause!(gd, ld, _m21_atom(name), user, nop)
    end
    goals = _m21_f(
        "[|]", _m21_atom("s13m21_n"), _m21_f("[|]", _m21_atom("s13m21_o"), mk_nil(_M21))
    )
    run = _m21_clause!(
        gd, ld, _m21_atom("s13m21_run"), user, _m21_f("format", _m21_atom("~@~@"), goals),
        nop
    )
    _m21_profile(gd, ld, run)
    under = _m21_nodes(ld, _m21_node(ld, "\$c_call_prolog", "s13m21_run", "format"))
    @test collect(keys(under)) == ["\$c_call_prolog"]
    @test under["\$c_call_prolog"][1:3] == (2, 0, 2)
end

# pl-vmi.c:3335-3340 S_VIRGIN: `setFramePredicate(FR, DEF); setGenerationFrame(FR); if ( FR->prof_node ) profSetHandle(FR->prof_node, DEF);`. A plain
# import has no node here: depart_alerted leaves for S_VIRGIN before profCall (pl-vmi.c:1941-1946), and the call tree is the same without the
# line (measured). It is for a definition that was defined at the call port and is not any more, e.g. after a hook of the tracer there. So
# S_VIRGIN alone, on a frame that has its node.
@testset "the node of an import is the definition found (VMIPLAN1-m51)" begin
    gd, ld = _m21_engine()
    user = LK.MODULE_user(gd)
    nop = _m21_atom("true")
    name = _m21_atom("s13m21_imp")
    imp = _m21_clause!(gd, ld, name, LK.MODULE_system(gd), nop)
    run = _m21_clause!(gd, ld, _m21_atom("s13m21_run"), user, nop)
    own = LK.lookupProcedure(name, 0, user).definition
    @test own !== imp.definition && !LK._impl_any_defined(own)
    ld.profile.active = LK.PROF_CPU
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, run, 0)
    fr = ld.queries[LK.QueryFromQid(ld, qid)].frame
    ld.frames[fr].predicate = own
    node = LK.profCall(ld, own)
    ld.frames[fr].prof_node = node
    @test LK.prof_node_at(ld, node).handle === own
    argp = LK.argp_t{_M21}(
        LK.ARGP_SLOT, LK.argFrameP(ld.frames[fr].base, 0), ld.placeholder
    )
    LK._vmi_s_virgin!(gd, ld, qid, fr, argp, LK.code[], _M21[], 1, own)
    ld.profile.active = LK.PROF_INACTIVE
    @test ld.frames[fr].predicate === imp.definition
    @test LK.prof_node_at(ld, node).handle === imp.definition
end
