# ORIGINAL: SURGE-S22's gate — the O_DEBUG prints of pl-tabling.c (src/pl-tabling.jl: `print_worklist`, `print_dl_dependency`,
# `print_delay`, `print_answer`, `print_answer_table`) and `put_delay_info`, their one callee; upstream has no such test.
# test/core_lang/test_surge_s22_class_a_swipl.jl
#
# EXPECTED VALUES. All hand-written, because no Prolog goal reaches these functions: upstream compiles them only with O_DEBUG and calls them
# from `DEBUG(MSG_TABLING_*, ...)`, and the swipl of the pin (a release build) has no such print to ask. Each expected text follows
# pl-tabling.c at the pin (`print_dl_dependency`, `print_delay`, `print_answer`, `print_answer_table`, `print_worklist`: the format
# strings and the order of the writes; the comment of each row names the function). The kernel collects ONE message per print on the
# local data's `messages` (severity `:error`), so a row reads the last message. The variant of a table is written as the variant
# table holds it; a row that must not depend on whether the module qualifier is kept (`user:s22_p(1)` or `s22_p(1)`) matches the tail.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — as the other tabling test files: the tables ride the term layer through the FLI (unify, get)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S22 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_s22s(x) = lk_sym(_S22, Symbol(x))

const _S22_PROGRAM = raw"""
s22_p(1).
s22_p(2).
:- '$set_predicate_attribute'(s22_p(_), tabled, true).
"""

"A kernel with `s22_p/1` tabled: `(gd, ld)`."
function _s22_load()
    f = joinpath(mktempdir(), "surge_s22.pl")
    write(f, _S22_PROGRAM)
    gd = LK.PL_global_data{_S22}()
    ld = LK.PL_local_data{_S22}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    return gd, ld
end

"The definition of `s22_p/1`."
function _s22_def(gd)
    proc = LK.isCurrentProcedure(sym_key(_s22s("s22_p")), 1, LK.MODULE_user(gd))
    @assert proc !== nothing
    return proc.definition
end

"""
The two tables `s22_p(1)` (ground) and `s22_p(_)`, made white-box with `get_answer_table` and `AT_CREATE`, both complete: the answer
tries, in that order (as test_tabling_variant_swipl.jl does).
"""
function _s22_tables!(gd, ld)
    def = _s22_def(gd)
    tries = []
    for ground in (true, false)
        fid = LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_refs(ld, 2)
        arg = ground ? lk_gnd(_S22, 1) : mk_var(_S22, LK.fresh_var_keys!(1))
        v = mk_expr(
            _S22, _S22[_s22s(":"), _s22s("user"), mk_expr(_S22, _S22[_s22s("s22_p"), arg])]
        )
        LK.putSlotValue!(ld, t + 1, v, LK.PutVarMap())
        atrie = LK.get_answer_table(ld, def, t, t + 1, Int(LK.AT_CREATE))
        @assert atrie !== nothing
        atrie.flags |= LK.TRIE_COMPLETE
        push!(tries, atrie)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return tries
end

"The answer `ret(7)` (or the atom `ret`) inserted white-box into the answer trie `atrie`: its node id."
function _s22_add_answer!(ld, atrie, with_arg::Bool)
    fid = LK.PL_open_foreign_frame(ld)
    k = LK.PL_new_term_ref(ld)
    v = with_arg ? mk_expr(_S22, _S22[_s22s("ret"), lk_gnd(_S22, 7)]) : _s22s("ret")
    LK.putSlotValue!(ld, k + 1, v, LK.PutVarMap())       # the slot of term reference k (slot i holds reference i - 1)
    rc, nid = LK.trie_lookup_abstract(ld, atrie, 0, -(k + 1), true, nothing, nothing)
    @assert rc == 1
    LK.PL_close_foreign_frame(ld, fid)
    return nid
end

"Call `f` while the engine's record has the thread number `tid`."
function _s22_as_thread(f, ld, tid::Int)
    info = ld.thread_info
    was = info.pl_tid
    info.pl_tid = tid
    try
        f()
    finally
        info.pl_tid = was
    end
    return nothing
end

"The severity and the text of the last message the local data collected."
function _s22_last(ld)
    m = ld.messages[end]
    return m[1], sym_text(m[2])
end

@testset "print_answer_table (pl-tabling.c: `<msg>: <trie>(%p) for <variant>`, newline)" begin
    gd, ld = _s22_load()
    atries = _s22_tables!(gd, ld)
    a = atries[1]                                        # s22_p(1): private, no variable
    n0 = length(ld.messages)
    LK.print_answer_table(ld, a, "Deleting")
    @test length(ld.messages) == n0 + 1                  # ONE message per print
    sev, txt = _s22_last(ld)
    @test sev === :error
    @test startswith(txt, "Deleting: <trie>($(a.serial)) for ")
    @test occursin(r"s22_p\(1\)\n$", txt)
    @test !startswith(txt, "Thread [")                   # TRIE_ISSHARED is not set: no thread prefix

    # msg == NULL: the variant alone
    LK.print_answer_table(ld, a, nothing)
    sev, txt = _s22_last(ld)
    @test !occursin("<trie>", txt)
    @test occursin(r"^(user:)?s22_p\(1\)\n$", txt)

    # the second table's variant has a variable: written as a variable name
    LK.print_answer_table(ld, atries[2], "x")
    _, txt = _s22_last(ld)
    @test startswith(txt, "x: <trie>($(atries[2].serial)) for ")
    @test occursin(r"s22_p\(_\w*\)\n$", txt)
    @test atries[1].serial != atries[2].serial

    # TRIE_ISSHARED: `Thread [%d]: ` with the engine's own number (PL_thread_self()). A trie with no variant node writes a variable
    s = LK.trie_create(_S22)
    s.flags |= LK.TRIE_ISSHARED
    n = LK.trie_serial!(gd, s)
    _s22_as_thread(ld, 5) do
        LK.print_answer_table(ld, s, "Deleting")
    end
    _, txt = _s22_last(ld)
    @test occursin(Regex("^Thread \\[5\\]: Deleting: <trie>\\($n\\) for _\\w*\\n\$"), txt)
end

@testset "print_answer (pl-tabling.c: `[Thread 1] <msg>: variant V, answer: A`, `(NULL)` without a value, `(IF C)` if conditional)" begin
    gd, ld = _s22_load()
    atries = _s22_tables!(gd, ld)
    a = atries[2]
    nid = _s22_add_answer!(ld, a, true)
    @test a.nodes[nid].value == 0                        # a node with no value yet: upstream's `!answer->value`

    LK.print_answer(ld, "Adding", a, nid)
    sev, txt = _s22_last(ld)
    @test sev === :error
    @test startswith(txt, "[Thread 1] Adding: variant ")
    @test occursin(r"variant (user:)?s22_p\(_\w*\), answer: ret\(7\) \(NULL\)\n$", txt)
    @test !occursin("(IF", txt)                          # unconditional: no condition

    # a conditional answer (here `undefined`, DL_UNDEFINED_INFO): ` (IF <condition>)`
    LK.set_node_delayinfo(gd, a, nid, LK.DL_UNDEFINED_INFO)
    @test LK.answer_is_conditional(gd, a, nid)
    LK.print_answer(ld, "Cond", a, nid)
    _, txt = _s22_last(ld)
    @test occursin(r", answer: ret\(7\) \(NULL\) \(IF undefined\)\n$", txt)

    # an answer of the ground table: the atom `ret`
    g = atries[1]
    gn = _s22_add_answer!(ld, g, false)
    LK.print_answer(ld, "G", g, gn)
    _, txt = _s22_last(ld)
    @test occursin(
        r"^\[Thread 1\] G: variant (user:)?s22_p\(1\), answer: ret \(NULL\)\n$", txt
    )

    # an engine that is not thread 1 (PL_thread_self())
    _s22_as_thread(ld, 5) do
        LK.print_answer(ld, "G", g, gn)
    end
    _, txt = _s22_last(ld)
    @test startswith(txt, "[Thread 5] G: variant ")
end

@testset "put_delay_info (pl-tabling.c: the condition of an answer in a term reference)" begin
    gd, ld = _s22_load()
    atries = _s22_tables!(gd, ld)
    a = atries[2]
    nid = _s22_add_answer!(ld, a, true)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.put_delay_info(ld, t, a, nid)               # unconditional: `true`
    @test sym_text(LK.PL_get_atom(ld, t)) == "true"
    LK.set_node_delayinfo(gd, a, nid, LK.DL_UNDEFINED_INFO)
    @test LK.put_delay_info(ld, t, a, nid)               # the previous value is overwritten (PL_put_variable first)
    @test sym_text(LK.PL_get_atom(ld, t)) == "undefined"
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "print_delay (pl-tabling.c: `<msg>: <variant>, answer: <A>` or `<msg>: ~<variant>` without an answer)" begin
    gd, ld = _s22_load()
    atries = _s22_tables!(gd, ld)
    a = atries[2]
    nid = _s22_add_answer!(ld, a, true)
    vtrie = LK.variant_table(ld, false)

    LK.print_delay(ld, "Making", vtrie, a.variant, a, nid)
    sev, txt = _s22_last(ld)
    @test sev === :error
    @test occursin(r"^Making: (user:)?s22_p\(_\w*\), answer: ret\(7\)\n$", txt)

    # answer == NULL: `~` before the variant, no answer part
    LK.print_delay(ld, "Gone", vtrie, a.variant, nothing, 0)
    _, txt = _s22_last(ld)
    @test occursin(r"^Gone: ~(user:)?s22_p\(_\w*\)\n$", txt)
end

@testset "print_dl_dependency (pl-tabling.c: `Delay list dep from %p (V1) -> %p (V2)`)" begin
    gd, ld = _s22_load()
    atries = _s22_tables!(gd, ld)
    from, to = atries[1], atries[2]
    LK.print_dl_dependency(ld, from, to)
    sev, txt = _s22_last(ld)
    @test sev === :error
    @test startswith(txt, "Delay list dep from $(from.serial) (")
    @test occursin(") -> $(to.serial) (", txt)
    @test occursin(r"s22_p\(1\)\) -> \d+ \((user:)?s22_p\(_\w*\)\)\n$", txt)
end

@testset "print_worklist (pl-tabling.c: `ACP(n)` with `[RIAC]`, `SCP(n)`, each followed by a space, newline)" begin
    gd, ld = _s22_load()
    atries = _s22_tables!(gd, ld)
    a = atries[1]
    a.worklist = nothing
    wl = LK.new_worklist(ld, a)

    # no cluster: the prefix and the newline
    LK.print_worklist(ld, "Empty: ", wl)
    _, txt = _s22_last(ld)
    @test txt == "Empty: \n"

    acp1 = LK._new_cluster(ld, wl, LK.CLUSTER_ANSWERS)
    append!(acp1.answers, [1, 2])
    scp = LK._new_cluster(ld, wl, LK.CLUSTER_SUSPENSIONS)
    acp2 = LK._new_cluster(ld, wl, LK.CLUSTER_ANSWERS)
    push!(acp2.answers, 3)
    LK.wkl_append_right(wl, acp1)
    LK.wkl_append_right(wl, scp)
    LK.wkl_append_right(wl, acp2)
    @test LK.acp_size(acp1) == 2 && LK.scp_size(scp) == 0 && LK.acp_size(acp2) == 1

    LK.print_worklist(ld, "Swapped: ", wl)               # no RIAC set yet
    _, txt = _s22_last(ld)
    @test txt == "Swapped: ACP(2) SCP(0) ACP(1) \n"

    wl.riac = acp1
    LK.print_worklist(ld, "Added answer: ", wl)
    _, txt = _s22_last(ld)
    @test txt == "Added answer: ACP(2)[RIAC] SCP(0) ACP(1) \n"
end
