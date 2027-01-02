# ORIGINAL: LB3's gate (lk-channel evidence/r2/design/loader_boot.md LD2, LD3, section 6) — pl-qlf.c's boot compilation, `compileFile`,
# `directiveClause`, `update_conditional_compilation`, `compileFileList`, the boot entry and the write-side predicates, written from the C
# (swipl-devel cbf4e189), UNRUN: no Julia was run when this file was written. Rows marked `# UNVERIFIED on the kernel: gate decides` are
# the C code's behaviour, not yet seen on the kernel.
# test/files/test_qlf_swipl.jl — prefix `_QL` / `_ql_`:
#   * A PROGRAM of facts, rules and directives with `:- if/else/endif` nests (two levels deep, the bound), compiled by `compileFile` into a
#     fresh database; the cases `t_q<id>(L)` are read back and encoded by ONE extractor (`_ql_enc`) and compared with swipl's answers for the
#     same file consulted (the loadable behaviours: swipl runs the same conditional compilation). The pins are swipl 10.1.19-1-gcbf4e189's,
#     two runs byte-identical (2026-10-31); with `swipl` on PATH the live answers are compared with the pins too.
#   * White-box rows from the C code (kernel only: swipl's consult differs there): `'$:-'`, the nesting bound, an unmatched `:- endif`,
#     `elif` (not a conditional), a missing file, a syntax error, a failing directive collected, `compileFileList` up to `-c`, the boot
#     entry's state, the 22-entry registration table (eight shells, four NULL-state, five real, three of QLFB9, two that open a state: `$qlf_open/1`, `$open_wic/2`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the boot compilation (src/pl-qlf.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
const _QL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_qls(x) = lk_sym(_QL, Symbol(x))

_ql_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes (the ONE extractor of both sides)."
function _ql_enc(t::_QL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _ql_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _ql_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _ql_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_ql_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: the same driver as test/core_lang/test_at_body_swipl.jl's (consult, then every answer of each t_<id>/1, `enc`oded)
const _QL_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function _ql_swipl_lines(
    path::String, names::Vector{String}; pre::String=""
)::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _QL_DRIVER * ":- initialization(($pre" * "fz_run('$path', [" *
            join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the program both sides load: conditional compilation two levels deep (the bound), an `if` goal with a side effect, a directive qualified
# with `user`, a failing directive
const _QL_PROGRAM = raw"""
:- assertz(d(start)).
r(top).
:- if(true).
r(if_true).
:- if(fail).
r(hidden_in_false_if).
:- else.
r(inner_else).
:- endif.
:- else.
r(hidden_else).
:- endif.
:- if(fail).
r(f_if).
:- assertz(d(hidden_directive)).
:- if(assertz(d(hidden_if_goal))).
r(skipped_nested).
:- else.
r(skipped_nested_else).
:- endif.
:- else.
r(f_else).
:- endif.
:- if(assertz(d(if_goal))).
r(goal_if).
:- endif.
:- user:assertz(d(qualified)).
:- fail.
:- assertz(d(after_fail)).
p(X) :- r(X), X \== top.
r(end).
t_q01(L) :- findall(X, r(X), L).
t_q02(L) :- findall(X, d(X), L).
t_q03(L) :- findall(X, p(X), L).
"""
const _QL_NAMES = ["t_q01", "t_q02", "t_q03"]

# swipl 10.1.19-1-gcbf4e189, this program and driver, 2026-10-31, two runs byte-identical (evidence/LB3/ql/run.sh: prog.pl + drv.pl -> pins.out)
const _QL_PINNED = [
    "ok",
    "t_q01 c[116,95,113,48,49]/1(c[91,124,93]/2(a[116,111,112],c[91,124,93]/2(a[105,102,95,116,114,117,101],c[91,124,93]/2(a[105,110,110,101,114,95,101,108,115,101],c[91,124,93]/2(a[102,95,101,108,115,101],c[91,124,93]/2(a[103,111,97,108,95,105,102],c[91,124,93]/2(a[101,110,100],nil)))))))",
    "t_q02 c[116,95,113,48,50]/1(c[91,124,93]/2(a[115,116,97,114,116],c[91,124,93]/2(a[105,102,95,103,111,97,108],c[91,124,93]/2(a[113,117,97,108,105,102,105,101,100],c[91,124,93]/2(a[97,102,116,101,114,95,102,97,105,108],nil)))))",
    "t_q03 c[116,95,113,48,51]/1(c[91,124,93]/2(a[105,102,95,116,114,117,101],c[91,124,93]/2(a[105,110,110,101,114,95,101,108,115,101],c[91,124,93]/2(a[102,95,101,108,115,101],c[91,124,93]/2(a[103,111,97,108,95,105,102],c[91,124,93]/2(a[101,110,100],nil))))))"
]

# LB3-L3 (D-0299): the boot compile runs with `autoload` OFF. The program is read with the flag false (swipl: the flag set before consult;
# library(lists) loaded first because the driver's member/2 would need the autoloader); `if` carries ONE goal (the boot testset's
# conjunction directive needs ','/2, which boot/init.pl defines (since LB4 b2 loaded at the boot; the D stack's stand-in before)). swipl 10.1.19-1-gcbf4e189, 2026-11-01, two runs byte-identical.
const _QL_AUTOLOAD_PROGRAM = raw"""
:- if(current_prolog_flag(autoload, false)).
r(autoload_off).
:- endif.
:- if(current_prolog_flag(autoload, true)).
r(autoload_on).
:- endif.
'$load_additional_boot_files'.
t_q01(L) :- findall(X, r(X), L).
"""
const _QL_AUTOLOAD_PRE = "use_module(library(lists)), set_prolog_flag(autoload,false), "
const _QL_AUTOLOAD_PINNED = [
    "ok",
    "t_q01 c[116,95,113,48,49]/1(c[91,124,93]/2(a[97,117,116,111,108,111,97,100,95,111,102,102],nil))"
]

"A fresh database and the file `text` written to a temporary directory."
function _ql_db(text::String; name::String="prog.pl")
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    f = joinpath(mktempdir(), name)
    write(f, text)
    return gd, ld, f
end

"The kernel's lines for `names` in the database, as the driver writes swipl's (the same encoder)."
function _ql_query_lines(gd, ld, names::Vector{String})::Vector{String}
    out = String[]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_qls(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_QL, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    _ql_enc(mk_expr(_QL, _QL[_qls(name), lk_answers(ld, (a:a)...)...]))
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

"The atoms of a list answer of `t_<id>/1`, in order, by the same extractor: the text after `a[...]` codes, decoded."
function _ql_list_atoms(line::String)::Vector{String}
    return [
        String(Char.(parse.(Int, split(m.captures[1], ',')))) for
        m in eachmatch(r"c\[91,124,93\]/2\(a\[([0-9,]+)\]", line)
    ]
end

"The messages the boot loop collected, as text (its Sdprintf branches, `_qlf_Sdprintf!`: still on `ld.messages`)."
_ql_messages(ld) =
    String[String(sym_text(m)) for (k, m) in ld.messages if k === :error && kind(m) === SYM]

"Compile `text` into a fresh database: the result of `compileFile`, the database, the local data, the file's path."
function _ql_compile(text::String; name::String="prog.pl")
    gd, ld, f = _ql_db(text; name)
    rc = LK.compileFile(gd, ld, nothing, f)
    return rc, gd, ld, f
end

@testset "compileFile as swipl's consult for the loadable program (q01-q03)" begin
    gd, ld, f = _ql_db(_QL_PROGRAM)
    ld.read_source.file = _qls("outer")                  # the source location pl_see saves and pl_seen restores
    ld.read_source.position.lineno = 7
    at = LK.boot_stacks(ld)
    rc = LK.compileFile(gd, ld, nothing, f)
    @test rc
    # H11 (loader_boot.md): the leftover of upstream's compileFile (pl-qlf.c:4726-4741), one file
    @test LK.boot_stacks(ld) != at
    @test LK.boot_stacks(ld) == LK.compileFile_leaves(at, 1)
    @test sym_key(ld.read_source.file) == sym_key(_qls("outer")) &&
        ld.read_source.position.lineno == 7
    kernel = vcat(["ok"], _ql_query_lines(gd, ld, _QL_NAMES))
    @test length(kernel) == length(_QL_PINNED)
    for (k, p) in zip(kernel, _QL_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # not vacuous: both sides hold non-empty lists through the one extractor; the lists hold the clauses of the true parts and not the
    # hidden ones, so the comparison can pass and can fail
    r = _ql_list_atoms(_QL_PINNED[2])
    @test r == ["top", "if_true", "inner_else", "f_else", "goal_if", "end"]
    d = _ql_list_atoms(_QL_PINNED[3])
    @test d == ["start", "if_goal", "qualified", "after_fail"]
    @test !any(
        in(r),
        [
            "hidden_in_false_if",
            "hidden_else",
            "f_if",
            "skipped_nested",
            "skipped_nested_else"
        ]
    )
    @test !any(in(d), ["hidden_directive", "hidden_if_goal"])
    @test _ql_list_atoms(_QL_PINNED[4]) == r[2:end]
    @test !isempty(kernel[2]) && !isempty(_QL_PINNED[2])
    # a failing directive is collected as `File:Line: directive failed` and the loop goes on (the d row holds `after_fail`)
    # UNVERIFIED on the kernel: gate decides
    @test count(m -> occursin(r":[0-9]+: directive failed\n$", m), _ql_messages(ld)) == 1
    # the file's source record (lookupSourceFile, startConsult, LastModifiedFile) and the input restored by pl_seen
    sf = LK.lookupSourceFile_unlocked(gd, mk_sym(_QL, Symbol(abspath(f))), false)
    @test sf !== nothing && sf.count == 1 && sf.mtime == mtime(f) && !sf.system
    @test isempty(ld.input_context_stack) && LK.Scurin(ld) === LK.Suser_input(ld)
    @test LK.Scurin(ld) !== nothing          # not vacuous: `nothing === nothing` were the IO not initialised
end

@testset "the input stream before a file is the one restored after it (LB3-S4; swipl pin: restored)" begin
    # the stream current before the load is NOT user_input: closing the file's stream resets a current input that still is the file's to
    # user_input, so only a current input restored by pop_input_context stays what it was. Kernel side of the live row below.
    gd, ld, f = _ql_db("r(a).\n")
    @test LK.Suser_input(ld) !== nothing && LK.Suser_error(ld) !== nothing
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = LK.Suser_error(ld)
    @test LK.Scurin(ld) !== LK.Suser_input(ld)
    @test LK.compileFile(gd, ld, nothing, f)
    @test LK.Scurin(ld) === LK.Suser_error(ld)
    @test isempty(ld.input_context_stack)
end

@testset "the boot ld's standard streams leave the template; another open stream still refuses the copy (pl-file.c initIO)" begin
    # upstream's state file carries no stream table (initIO registers each process's own, cbf4e189 os/pl-file.c:547-549);
    # the kernel's template is a booted database, so `drop_boot_std_streams!` clears the dropped boot ld's three entries
    tm = LK.gd_template(_QL)
    @test !isempty(tm.stream_table) && all(isnothing, tm.stream_table)    # the boot wrote (initIO ran), nothing is live
    gd = LK.PL_global_data{_QL}()
    n0 = length(gd.stream_table)
    ld = LK.PL_local_data{_QL}(gd)                                         # the three user streams, registered by initIO
    std = [LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld)]
    @test length(gd.stream_table) == n0 + 3 &&
        all(s -> gd.stream_table[s.context] === s, std)
    @test_throws ErrorException LK.copy_global_data(gd)                    # not vacuous: live standard streams refuse it
    s = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    @test s !== nothing && LK.getStreamContext(gd, s) == n0 + 4
    LK.drop_boot_std_streams!(gd, ld)
    @test all(i -> gd.stream_table[i] === nothing, (n0 + 1):(n0 + 3))      # the standard slots, cleared
    @test gd.stream_table[n0 + 4] === s                                    # a stream the boot left open stays
    e = try
        LK.copy_global_data(gd)
        nothing
    catch err
        err
    end
    @test e isa ErrorException && occursin("the template holds an open stream", e.msg)
    gd.stream_table[n0 + 4] = nothing                                      # closed: the copy goes through
    c = LK.copy_global_data(gd)
    @test length(c.stream_table) == n0 + 4 && all(isnothing, c.stream_table)
end

@testset "a fresh engine's first stream access finds user_error (pl-file.c get_stream_handle after initIO)" begin
    # upstream's standard streams are open from the boot on (setupProlog calls initIO, cbf4e189 src/pl-setup.c:173); the
    # kernel's engine opens them when it is made (`initIO` in `PL_local_data{T}(gd)`, D-0431 item 5), also on a database
    # copied from the template, which holds none. swipl 10.1.19, live 2026-11-03: `'$stream_property'(user_error, alias(A))`
    # has the one answer A = user_error (re-run below when swipl is on PATH).
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    @test ld.IO_initialised &&
        length(gd.stream_table) == length(LK.gd_template(_QL).stream_table) + 3   # not vacuous: the engine's own three
    goal = mk_expr(
        _QL,
        _QL[
            _qls("\$stream_property"), _qls("user_error"),
            mk_expr(_QL, _QL[_qls("alias"), mk_var(_QL, LK.fresh_var_keys!(1))])
        ]
    )
    ans = LK.query_answers(ld, goal)
    @test length(ans) == 1 &&
        _ql_enc(child(child(ans[1], 3), 2)) == _ql_enc(_qls("user_error"))
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "the user_error alias row: swipl's answer not re-checked — `swipl` is not on PATH here."
        @test true
    else
        g = "forall('\$stream_property'(user_error, alias(A)), (writeq(A), nl)), halt"
        @test readchomp(`$swipl -q -g $g -t 'halt(1)'`) == "user_error"
    end
end

@testset "the imports of the boot files are in system, not in user (pl-qlf.c:1771 loadImport)" begin
    # swipl 10.1.20: `'$c_current_predicate'(_, M:H)` is false for `user` and true for `system` for each of the five exports of
    # boot/topvars.pl, `system:H` is imported_from(toplevel_variables), and `'$toplevel':H` is defined
    tm = LK.gd_template(_QL)
    user, system = tm.modules_user, LK.MODULE_system(tm)
    toplevel = LK.isCurrentModule(tm.modules, _qls("\$toplevel"))
    from = LK.isCurrentModule(tm.modules, _qls("toplevel_variables"))
    for (name, arity) in (
        ("\$replace_toplevel_vars", 4), ("\$save_toplevel_vars", 1),
        ("\$switch_toplevel_mode", 1), ("print_toplevel_variables", 0),
        ("verbose_expansion", 1)
    )
        key = LK.sym_key(_qls(name))
        @test LK.isCurrentProcedure(key, arity, user) === nothing
        p = LK.isCurrentProcedure(key, arity, system)
        @test p !== nothing && p.definition.module_ == from.index
        @test ((@atomic p.flags) & LK.PROC_WEAK) != 0
        @test p.definition.shared == 2                                      # its own module's procedure and system's
        v = LK.visibleProcedure(tm, p.definition.name, arity, toplevel)
        @test v !== nothing && v.definition === p.definition
    end
    copy = LK.copy_global_data(tm)
    @test LK.replay_boot_imports!(copy, LK.PL_local_data{_QL}(copy)) == 0    # none left
end

@testset "the template keeps no message queue of the boot's loads (boot/init.pl '\$mt_start_load')" begin
    # swipl 10.1.20, a session that loaded no file: `message_queue_property(Q, P)` has no answer and `statistics(agc, N)` gives 0
    tm = LK.gd_template(_QL)
    @test length(tm.thread.queue_refs) == 0 && tm.thread.queue_table === nothing
    @test LK._blob_registration(tm.atoms, LK.message_queue_blob).live == 0  # no atom that would free a later queue of its number
    @test (tm.atoms.gc, tm.atoms.collected, tm.atoms.gc_time) == (0, 0, 0.0)
    key = LK.sym_key(_qls("\$loading_file"))
    loading = LK.isCurrentProcedure(key, 3, LK.MODULE_system(tm))
    @test loading !== nothing && loading.definition.impl_clauses.erased_clauses == 0
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    q = LK.unlocked_message_queue_create(ld, LK.PL_new_term_ref(ld), 0)
    @test gd.thread.queue_refs[1] === q                                     # the first queue is number 1
    @test_throws ErrorException LK.drop_boot_queues!(gd, ld)                # a queue that lives is not dropped
    @test length(gd.thread.queue_refs) == 1 && gd.thread.queue_table !== nothing
    LK.PL_close_foreign_frame(ld, fid)
end

# boot_global_data: what still names a destroyed queue must not keep it (kernel only: a saved state holds no engine)
@testset "drop_boot_queues! releases a destroyed queue the last unregistered atom or an erased clause names" begin
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    # the engine's last unregistered atom is the queue's
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    q = LK.unlocked_message_queue_create(ld, t, 0)
    w = LK._atom_word!(ld, q.id::_QL)
    ctx = LK.control_t{_QL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_message_queue_destroy1_va(ld, t, 1, ctx) == LK.FTRUE
    LK.PL_close_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = w
    @test LK.drop_boot_queues!(gd, ld) == 1 && isempty(gd.thread.queue_refs)
    # an erased clause holds the queue's atom
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    g = LK.PL_new_term_ref(ld)
    text = "message_queue_create(Q), assertz(qlf_q(Q)), retract(qlf_q(_)), message_queue_destroy(Q)"
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), g)
    @test LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_NORMAL)
    LK.PL_discard_foreign_frame(ld, fid)
    @test LK.drop_boot_queues!(gd, ld) == 1 && isempty(gd.thread.queue_refs)
end

@testset "the template keeps no autoImport link of the boot session (R-A; pl-qlf.c saveXRProc, XR_PRED)" begin
    # a started swipl loads the saved state, and autoImport links made while compiling the boot files are run-time
    # resolution, not saved state (cbf4e189 src/pl-qlf.c:2646-2648 writes a reference by its definition's module,
    # :771-777 resolves it afresh). swipl 10.1.19, live 2026-11-03: `'$c_current_predicate'(_, user:'$load_additional_boot_files')`
    # is false (user has no definition of it) and `user:'$load_additional_boot_files'` is true (system's, by autoImport).
    tm = LK.gd_template(_QL)
    u = LK.isCurrentProcedure(
        LK.sym_key(_qls("\$load_additional_boot_files")), 0, tm.modules_user
    )
    @test u !== nothing && u.definition.module_ == tm.modules_user.index    # its own definition, not system's
    @test !LK.isDefinedProcedure(tm, u)
    s = LK.isCurrentProcedure(
        LK.sym_key(_qls("\$load_additional_boot_files")), 0, LK.MODULE_system(tm)
    )
    @test s !== nothing && LK.isDefinedProcedure(tm, s) && s.definition.shared == 1   # unshared by the reset
    @test LK.drop_boot_autoimports!(LK.copy_global_data(tm)) == 0           # none left
    linked = 0
    for m in tm.modules
        m === nothing && continue
        for (_, p) in m.procedures
            linked +=
                p.definition.module_ != m.index &&
                (@atomic p.flags) & ~LK.PROC_PINNED == 0
        end
    end
    @test linked == 0                                                        # every remaining link is an import
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    @test LK.compileFileList(gd, ld, nothing, String[])                     # the call links it again (autoImport)
    u = LK.isCurrentProcedure(
        LK.sym_key(_qls("\$load_additional_boot_files")), 0, gd.modules_user
    )
    @test u !== nothing && u.definition.module_ != gd.modules_user.index
end

@testset "the boot compile runs with autoload off (LB3-L3; swipl pin: autoload set false before consult)" begin
    dir = mktempdir()
    g = joinpath(dir, "autoload.pl")
    write(g, _QL_AUTOLOAD_PROGRAM)
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    # AUTOLOAD1 A4: compileFileList sets `autoload` through PL_set_prolog_flag, whose propagateAutoload calls `\$autoload:set_autoload/1`
    # outside a boot session (pl-prologflag.c:987-1000); upstream runs compileFileList in the boot session only, so the row does too
    gd.bootsession = true
    @test LK.compileFileList(gd, ld, nothing, [g])
    gd.bootsession = false
    kl = _ql_query_lines(gd, ld, ["t_q01"])
    @test _ql_list_atoms(kl[1]) == _ql_list_atoms(_QL_AUTOLOAD_PINNED[2]) ==
        ["autoload_off"]
    @test kl[1] == _QL_AUTOLOAD_PINNED[2]
    @test String(sym_text(LK.PL_current_prolog_flag(gd, mk_sym(_QL, :autoload), :atom))) ==
        "true"                                            # restored after the list
    @test isempty(_ql_messages(ld))
end

@testset "R-B: closing a query after an exception on the unbooted database (owner ENG2, audit D-0377 item 3)" begin
    # findall/3 is undefined on setupProlog's database (boot/bags.pl not loaded): the query raises, and PL_close_query
    # then raised `_release_frozen!: slot 27 references global position 31 above the reset target 19`
    # (src/pl-inline.jl). Traced and fixed by ENG2 (audit D-0435 option (a)): slot 27 was the first HEADER word of the
    # query's own foreign frame (base 26), an old word, not a term reference; the release now reads each open frame's
    # references only (pl-gc.c mark_term_refs). The row flipped from @test_broken (refusal-flip rule, D-0375/D-0376).
    g = joinpath(mktempdir(), "autoload.pl")
    write(g, _QL_AUTOLOAD_PROGRAM)
    gd = LK.setupProlog(_QL)
    ld = LK.PL_local_data{_QL}(gd)
    # compileFileList runs in the boot session (upstream runs it nowhere else; see the AUTOLOAD1 A4 note above). Outside it the
    # `autoload` flag's propagateAutoload calls the not yet loaded `$autoload:set_autoload/1`, the compile leaves
    # `exception_term` = 6 and `frozen_bar` = 133, and PL_close_query then finds nothing above its target: the bug is MASKED
    # (gate 7 probe, ENG2: with the boot session the database is clean before the query -- gvar_grefs 0, frozen_bar 0, exception
    # 0 -- and the close raises "slot 27 references global position 33 above the reset target 23"; a booted copy has findall/3
    # and the query answers, no exception).
    gd.bootsession = true
    @test LK.compileFileList(gd, ld, nothing, [g])
    gd.bootsession = false
    @test (
        try
            _ql_query_lines(gd, ld, ["t_q01"]) == ["t_q01 exception"]
        catch
            false
        end
    )
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test length(_QL_PINNED) == length(_QL_NAMES) + 1
    if swipl === nothing
        @info "LB3 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        mktempdir() do dir
            f = joinpath(dir, "prog.pl")
            write(f, _QL_PROGRAM)
            @test _ql_swipl_lines(f, _QL_NAMES) == _QL_PINNED
            g = joinpath(dir, "autoload.pl")
            write(g, _QL_AUTOLOAD_PROGRAM)
            @test _ql_swipl_lines(g, ["t_q01"]; pre=_QL_AUTOLOAD_PRE) == _QL_AUTOLOAD_PINNED
            # the input stream a consult restores (S4): swipl's current_input is the stream it was before the load
            h = joinpath(dir, "in.pl")
            write(h, "r(a).\n")
            src = "open('$h', read, S), set_input(S), consult('$h'), current_input(S2), (S2 == S -> writeln(restored) ; writeln(other)), halt"
            @test split(
                read(
                    pipeline(`swipl -q -g $src`; stdin=devnull, stderr=devnull), String
                ),
                '\n'; keepempty=false
            ) == ["restored"]
        end
    end
end

@testset "'\$:-' runs a directive without a clause; a false part runs nothing (C: directiveClause with \"\$:-\")" begin
    # UNVERIFIED on the kernel: gate decides
    text = """
    '\$:-'(assertz(d(dollar))).
    :- assertz(d(colon)).
    '\$:-'(user:assertz(d(dollar_user))).
    :- if(fail).
    '\$:-'(assertz(d(hidden_dollar))).
    :- endif.
    r(x).
    t_q01(L) :- findall(X, r(X), L).
    t_q02(L) :- findall(X, d(X), L).
    """
    rc, gd, ld, f = _ql_compile(text)
    @test rc
    kl = _ql_query_lines(gd, ld, ["t_q01", "t_q02"])
    @test _ql_list_atoms(kl[1]) == ["x"]
    @test _ql_list_atoms(kl[2]) == ["dollar", "colon", "dollar_user"]
    @test isempty(_ql_messages(ld))
end

@testset "the nesting bound and the unmatched endif (MAX_IFDEF_NEST = 3; fatalError)" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.MAX_IFDEF_NEST == 3
    two = ":- if(true).\n:- if(true).\nr(two).\n:- endif.\n:- endif.\nt_q01(L) :- findall(X, r(X), L).\n"
    rc, gd, ld, f = _ql_compile(two)
    @test rc && _ql_list_atoms(_ql_query_lines(gd, ld, ["t_q01"])[1]) == ["two"]
    three = ":- if(true).\n:- if(true).\n:- if(true).\nr(three).\n:- endif.\n:- endif.\n:- endif.\n"
    gd, ld, f = _ql_db(three)
    @test fatal_text(() -> LK.compileFile(gd, ld, nothing, f), ld) ==
        "To deeply nested :- if"
    # the bound is checked in a part not compiled too (upstream tests the depth before `ctrue`)
    gd, ld, f = _ql_db(
        ":- if(fail).\n:- if(true).\n:- if(true).\n:- endif.\n:- endif.\n:- endif.\n"
    )
    @test fatal_text(() -> LK.compileFile(gd, ld, nothing, f), ld) ==
        "To deeply nested :- if"
    gd, ld, f = _ql_db("r(a).\n:- endif.\n")
    @test fatal_text(() -> LK.compileFile(gd, ld, nothing, f), ld) == "Too many :- endif\n"
    # the state: depth 0, the file's own level compiled
    c = LK.condc()
    @test c.depth == 0 && LK.cond_true(c) && LK.IF_TRUE in c.ctrue &&
        length(c.ctrue) == LK.MAX_IFDEF_NEST
end

@testset "elif is no conditional; a failing directive is collected; a syntax error is skipped; a missing file" begin
    # UNVERIFIED on the kernel: gate decides (each row is the C loop's behaviour)
    rc, gd, ld, f = _ql_compile(
        ":- elif(true).\nr(after_elif).\n:- fail.\nr(after_fail).\nt_q01(L) :- findall(X, r(X), L).\n"
    )
    @test rc
    @test _ql_list_atoms(_ql_query_lines(gd, ld, ["t_q01"])[1]) ==
        ["after_elif", "after_fail"]
    msgs = _ql_messages(ld)
    @test count(m -> occursin(r":[0-9]+: directive failed\n$", m), msgs) == 2   # elif/1 is called in user (unknown procedure), then fail/0
    @test all(m -> occursin(f, m), filter(m -> occursin("directive failed", m), msgs))

    gd, ld, f = _ql_db("r(a).\nfoo(.\nr(b).\nt_q01(L) :- findall(X, r(X), L).\n")
    lk_install_message_collector!(gd, ld)       # the report is print_message/2's since LB4 b2
    lk_take_messages!(ld)
    at = LK.boot_stacks(ld)
    rc = LK.compileFile(gd, ld, nothing, f)
    left = LK.boot_stacks(ld)
    @test rc
    # H11 (loader_boot.md): compileFile leaves what upstream's leaves (pl-qlf.c:4726-4741, the end_of_file `break`);
    # the syntax error is read past, so no `continue` frame is added: one frame, as for a file without one
    @test left != at
    @test left == LK.compileFile_leaves(at, 1)
    @test left[4] == at[4] + 1
    @test _ql_list_atoms(_ql_query_lines(gd, ld, ["t_q01"])[1]) == ["a", "b"]
    # read_clause/3 reports the error itself (syntax_errors dec10, src/pl-read.jl:4099, reportReadError) and reads on, so
    # the loop's own "Syntax error" branch is not reached; the report is a message TERM, not text
    # (printMessage -> print_message/2, read through the collector), UNVERIFIED on the kernel: gate decides
    @test any(((k, m),) -> k === :error && kind(m) !== SYM, lk_take_messages!(ld))
    @test !any(m -> occursin("Syntax error", m), _ql_messages(ld))

    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    nofile = joinpath(mktempdir(), "no_such.pl")
    @test !LK.compileFile(gd, ld, nothing, nofile)
    @test any(m -> startswith(m, "Failed to open $nofile"), _ql_messages(ld))
end

@testset "a term that cannot be asserted is reported as Failed to compile and the loop goes on" begin
    # UNVERIFIED on the kernel: gate decides (addClauseWic's failure; the clause head is a system predicate)
    rc, gd, ld, f = _ql_compile(
        "atom_length(a, b).\nr(after).\nt_q01(L) :- findall(X, r(X), L).\n"
    )
    @test rc
    @test any(m -> startswith(m, "Failed to compile: "), _ql_messages(ld))
    # the term after the text is the clause itself (`_qlf_pl_write!`: pl_write(term), pl-qlf.c:3220-3238; LB4 b2)
    i = findfirst(
        ((k, m),) ->
            k === :error && kind(m) === SYM &&
            startswith(String(sym_text(m)), "Failed to compile: "),
        ld.messages
    )
    @test i !== nothing && i < length(ld.messages)
    if i !== nothing && i < length(ld.messages)
        k2, m2 = ld.messages[i + 1]
        @test k2 === :error && kind(m2) !== SYM && sym_text(child(m2, 1)) == "atom_length"
    end
    # the exception of the clause is pending still, as in C (`addClauseWic` leaves it); with it a call of an undefined procedure is
    # not looked up (SYNC: 11.1.3 72d3b05e8, `trapUndefined`), and the query below needs findall/3
    @test ld.exception_term != 0
    LK.PL_clear_exception(ld)
    @test _ql_list_atoms(_ql_query_lines(gd, ld, ["t_q01"])[1]) == ["after"]
end

@testset "compileFileList and the boot entry (up to -c; the state after)" begin
    # UNVERIFIED on the kernel: gate decides
    dir = mktempdir()
    f1 = joinpath(dir, "b1.pl")
    f2 = joinpath(dir, "b2.pl")
    f3 = joinpath(dir, "b3.pl")
    write(
        f1,
        "r(one).\n'\$load_additional_boot_files' :- assertz(d(additional)).\nt_q01(L) :- findall(X, (r(X) ; r2(X)), L).\nt_q02(L) :- findall(X, d(X), L).\n"
    )
    write(
        f2, "r2(two).\n:- current_prolog_flag(autoload, false), assertz(d(autoload_off)).\n"
    )
    write(f3, "r(three).\n")
    f4 = joinpath(dir, "b4.pl")
    write(f4, "'\$load_additional_boot_files'.\n")
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    @test !gd.bootsession && ld.prolog_flag_access_level == LK.ACCESS_LEVEL_USER
    ld.debugstatus_styleCheck = 0                                # the boot entry sets the style checks
    @test LK.boot_from_source!(gd, ld, [f1, f2, "-c", f3])
    kl = _ql_query_lines(gd, ld, ["t_q01", "t_q02"])
    @test _ql_list_atoms(kl[1]) == ["one", "two"]                # f3 follows -c: not compiled
    # swipl answers ["autoload_off", "additional"]: compileFileList sets `autoload` false before compiling the files (pl-qlf.c:4798, swipl-devel
    # cbf4e189, PL_set_prolog_flag("autoload", PL_BOOL, false)) and true again after them (:4808), then runs
    # '$load_additional_boot_files'/0 once. The kernel's port does the same (src/pl-qlf.jl compileFileList). The conjunction directive of
    # b2.pl (`current_prolog_flag(autoload, false), assertz(d(autoload_off))`) needs ','/2 as a procedure (pl-pro.c:476-540 resolves
    # the directive's functor and calls it): boot/init.pl defines it (the D stack's stand-in until LB4 b2). Before it the directive failed ("directive failed"),
    # d(autoload_off) was never asserted, and this row pinned ["additional"] (a KNOWN DIFFERENCE until LB4): no regression, a closed difference.
    @test _ql_list_atoms(kl[2]) == ["autoload_off", "additional"]
    @test String(sym_text(LK.PL_current_prolog_flag(gd, mk_sym(_QL, :autoload), :atom))) ==
        "true"
    sf = LK.lookupSourceFile_unlocked(gd, mk_sym(_QL, Symbol(abspath(f1))), false)
    @test sf !== nothing && sf.system                            # created while GD->bootsession was on
    @test LK.lookupSourceFile_unlocked(gd, mk_sym(_QL, Symbol(abspath(f3))), false) ===
        nothing
    @test !gd.bootsession
    @test ld.prolog_flag_access_level == LK.ACCESS_LEVEL_USER
    @test ld.debugstatus_styleCheck ==
        (
        LK.SINGLETON_CHECK | LK.SEMSINGLETON_CHECK | LK.DISCONTIGUOUS_STYLE |
        LK.NOEFFECT_CHECK
    )
    @test ld.qlf_write_state === nothing

    # a file that does not compile ends the list: false, the boot entry returns false, the flag is off again
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    @test !LK.boot_from_source!(gd, ld, [joinpath(dir, "no_such.pl"), f4])    # f4 would make the last step succeed
    @test !gd.bootsession
    # user:'$load_additional_boot_files'/0 is called with no user clause for it: it resolves to system's, init.pl:4782
    # (cbf4e189), which succeeds, as a started swipl 10.1.19 answers `user:'$load_additional_boot_files'` true (live,
    # 2026-11-03). The database is a copy of the booted template, whose user procedure has its own definition (R-A).
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    @test LK.boot_from_source!(gd, ld, [f2])
    @test !gd.bootsession

    # compileFileList alone restores the access level and `autoload`, and leaves the boot flag as it was
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    gd.bootsession = true                                        # AUTOLOAD1 A4: as above, the boot session only
    @test LK.compileFileList(gd, ld, nothing, [f4])
    @test gd.bootsession                                         # left as it was
    gd.bootsession = false
    @test ld.prolog_flag_access_level == LK.ACCESS_LEVEL_USER && !gd.bootsession
    @test String(sym_text(LK.PL_current_prolog_flag(gd, mk_sym(_QL, :autoload), :atom))) ==
        "true"
    sf = LK.lookupSourceFile_unlocked(gd, mk_sym(_QL, Symbol(abspath(f4))), false)
    @test sf !== nothing && sf.system                            # created while GD->bootsession was on (AUTOLOAD1 A4: the row runs in the boot session)
end

# one goal on the `system` predicate `name/length(args)`: :ok, :fail, :exception, or :notported (the QLF predicates refused by name)
function _ql_call(gd, ld, name::String, args::Vector)::Symbol
    proc = LK.isCurrentProcedure(sym_key(_qls(name)), length(args), LK.MODULE_system(gd))
    proc === nothing && return :undefined
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, max(length(args), 1))
    for (i, v) in enumerate(args)
        LK.putSlotValue!(ld, a + i, v, LK.PutVarMap())
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    r = try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            :ok
        elseif rc == LK.PL_S_EXCEPTION
            :exception
        else
            :fail
        end
    catch ex
        ex isa LK.NotPortedError ? :notported : rethrow()
    end
    r === :notported || LK.PL_close_query(ld, qid)
    r === :notported || LK.PL_close_foreign_frame(ld, fid)
    return r
end

# one goal on the `system` predicate `name/length(args)`: its status (:true, :false, :exception, :notported) and, for :true, the argument
# terms as answered, for :exception the ball (the extractor is `lk_answers`, as test_open_close_swipl.jl's `_oc_call`)
function _ql_goal(gd, ld, name::String, args::Vector)
    proc = LK.isCurrentProcedure(sym_key(_qls(name)), length(args), LK.MODULE_system(gd))
    proc === nothing && return (:undefined, _QL[])
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, max(length(args), 1))
    for (i, v) in enumerate(args)
        LK.putSlotValue!(ld, a + i, v, LK.PutVarMap())      # the slot of reference a + i - 1
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    status = :false
    ans = _QL[]
    rc = LK.PL_next_solution(gd, ld, qid)
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        status = :true
        ans = [lk_answer(ld, a + i - 1) for i in 1:length(args)]
        pushfirst!(ans, _qls("goal"))                       # so `ans[k + 1]` is argument k
    elseif rc == LK.PL_S_EXCEPTION
        status = :exception
        ans = _QL[lk_answer(ld, LK.PL_exception(ld, qid))]
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return (status, ans)
end

# '$file_hash'(+File, -Hash) with Hash unbound: its value (a BigInt), or the Symbol of the failure
function _ql_hash(gd, ld, path::String)
    proc = LK.isCurrentProcedure(sym_key(_qls("\$file_hash")), 2, LK.MODULE_system(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, a + 1, _qls(path), LK.PutVarMap())   # the slot of reference a
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    r = :fail
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        n = LK.number()
        LK.PL_get_number(ld, a + 1, n) || (r = :notnumber)
        r === :fail && (r = n.type === LK.V_INTEGER ? BigInt(n.i) : n.mpz)
    elseif rc == LK.PL_S_EXCEPTION
        r = :exception
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return r
end

@testset "the eight shells and four NULL-state predicates take the no-state branch, `\$file_hash`, `\$qlf_versions`, `\$qlf_is_compatible`, `\$qlf_sources` and `\$qlf_module` run; the two others are refused by name" begin
    # UNVERIFIED on the kernel: gate decides
    tbl = LK.PL_predicates_from_wic
    @test length(tbl) == 22
    names = [(e.predicate_name, e.arity) for e in tbl]
    @test length(unique(names)) == 22
    shells = [
        ("\$qlf_start_module", 1), ("\$qlf_start_sub_module", 1), ("\$qlf_start_file", 1),
        ("\$qlf_end_part", 0), ("\$add_directive_wic", 1), ("\$qlf_assert_clause", 2),
        ("\$import_wic", 3), ("\$qlf_include", 5)
    ]
    # QLF1B: real predicates (the content hash and the header need no state)
    real = [
        ("\$file_hash", 2), ("\$qlf_versions", 6), ("\$qlf_is_compatible", 1),
        ("\$qlf_sources", 2), ("\$qlf_module", 2)
    ]
    # QLFB9: `$qlf_load` loads (test_qlfb9_load.jl); `$qlf_current_source` and `$qlf_dependency` take their NULL-state branch (they fail)
    qlfb9 = [("\$qlf_load", 2), ("\$qlf_current_source", 1), ("\$qlf_dependency", 1)]
    # QLFB11: `$qlf_open/1` and `$open_wic/2` open a state (test_qlfb9_load.jl); an unbound file name is an exception (no longer refused by name)
    refused = [("\$qlf_open", 1), ("\$open_wic", 2)]
    # QLFB: the four predicates whose NULL-state branch is all that is reachable (`LD->qlf.write_state` is NULL: LD2)
    nullstate = [("\$qlf_close", 0), ("\$close_wic", 0), ("\$map_id", 2), ("\$unmap_id", 1)]
    @test Set(names) == Set(vcat(shells, nullstate, real, qlfb9, refused))
    # registered after read_clause/3's table and the thread table, before the file table's, in both dispatch tables
    # (pl-ext.c initBuildIns: read, thread, profile, wic, file; the kernel registers its profile table later)
    i = findfirst(==(LK.PL_predicates_from_wic), LK._PRED_TABLES)
    @test i !== nothing && LK._PRED_TABLES[i - 2] === LK.PL_predicates_from_read &&
        LK._PRED_TABLES[i - 1] === LK.PL_predicates_from_thread &&
        LK._PRED_TABLES[i + 1] === LK.PL_predicates_from_file
    flags = Dict(e.predicate_name => e.flags for e in tbl)
    @test (flags["\$add_directive_wic"] & LK.PL_FA_TRANSPARENT) != 0 &&
        (flags["\$qlf_load"] & LK.PL_FA_TRANSPARENT) != 0
    @test all(e -> (e.flags & LK.PL_FA_VARARGS) != 0, tbl)
    gd = LK.PL_global_data{_QL}()
    ld = LK.PL_local_data{_QL}(gd)
    for (n, ar) in shells
        n == "\$qlf_include" && continue
        args = _QL[mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:ar]
        @test _ql_call(gd, ld, n, args) === :ok          # no argument is checked
    end
    foo, one = _qls("foo"), lk_gnd(_QL, 1)
    # '$qlf_include'/5 checks A1..A5 in order, then fails for want of a state
    @test _ql_call(gd, ld, "\$qlf_include", _QL[foo, foo, one, foo, lk_gnd(_QL, 1.0)]) ===
        :fail
    @test _ql_call(gd, ld, "\$qlf_include", _QL[one, foo, one, foo, lk_gnd(_QL, 1.0)]) ===
        :exception
    @test _ql_call(gd, ld, "\$qlf_include", _QL[foo, foo, foo, foo, lk_gnd(_QL, 1.0)]) ===
        :exception
    @test _ql_call(gd, ld, "\$qlf_include", _QL[foo, foo, one, foo, foo]) === :fail     # PL_get_float is not the _ex form
    # QLFB9: pl-qlf.c:4152-4163 and 4202-4218 with `write_state == NULL`: `$qlf_current_source` fails, `$qlf_dependency` fails after its
    # atom check (a variable is an instantiation_error)
    let gd4 = LK.PL_global_data{_QL}(), ld4 = LK.PL_local_data{_QL}(gd4)
        @test _ql_call(
            gd4, ld4, "\$qlf_current_source", _QL[mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :fail
        @test _ql_call(gd4, ld4, "\$qlf_dependency", _QL[_qls("foo")]) === :fail
        @test _ql_call(
            gd4, ld4, "\$qlf_dependency", _QL[mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :exception
    end
    # pl-qlf.c:4250-4258, 4360-4374, 4422-4477 with `write_state == NULL`: close succeeds, close_wic fails, map_id raises
    # permission_error(map, identifier, A1), unmap_id succeeds (swipl with no state open answers the same: the NULL branches of the C)
    for (n, ar, want) in (
        ("\$qlf_close", 0, :ok), ("\$close_wic", 0, :fail), ("\$map_id", 2, :exception),
        ("\$unmap_id", 1, :ok)
    )
        gd3 = LK.PL_global_data{_QL}()
        ld3 = LK.PL_local_data{_QL}(gd3)
        args = _QL[mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:ar]
        @test _ql_call(gd3, ld3, n, args) === want
    end
    # QLF1B: '$file_hash'(+File, -Hash), FNV-1a 64 of the bytes (pl-qlf.c:1872-1904, 3708-3716); the values are swipl 10.1.20
    # 18168e62's own on the same bytes (probed 2026-11-13); an unreadable file (missing, a directory) is 0, a variable File is an
    # instantiation_error, the hash is above Int64 half the time (the empty file's is the offset basis 0xcbf29ce484222325)
    mktempdir() do d
        fix = joinpath(d, "qfm.pl")
        write(fix, ":- module(qlf_fix_m,[foo/1]).\nfoo(1).\nfoo(2).\n")
        emp = joinpath(d, "empty.pl")
        write(emp, "")
        aa = joinpath(d, "a.txt")
        write(aa, "a")
        bin = joinpath(d, "bin.dat")
        write(bin, UInt8[0xff, 0x00, 0x80])
        for (f, h) in (
            (fix, "366204078513464565"), (emp, "14695981039346656037"),
            (aa, "12638187200555641996"), (bin, "17951498867582526750"),
            (joinpath(d, "missing.pl"), "0"), (d, "0")
        )
            @test _ql_hash(gd, ld, f) == parse(BigInt, h)
            @test _ql_call(
                gd, ld, "\$file_hash", _QL[_qls(f), lk_gnd(_QL, parse(BigInt, h))]
            ) === :ok
            @test _ql_call(gd, ld, "\$file_hash", _QL[_qls(f), lk_gnd(_QL, 1)]) === :fail
            # an atom against the hash: PL_unify_uint64 is unify_int64_ex(.., true) below 2^63, so a type_error(integer, foo) (swipl 10.1.20:
            # `'$file_hash'(File, foo)` raises it for a missing file and a directory, hash 0); a hash above 2^63 is compared as a big
            # integer with the atom, a plain failure. Probed on swipl: a missing file, a directory (both 0) raise it.
            @test _ql_call(gd, ld, "\$file_hash", _QL[_qls(f), foo]) ===
                (parse(BigInt, h) <= typemax(Int64) ? :exception : :fail)
        end
        @test _ql_call(
            gd,
            ld,
            "\$file_hash",
            _QL[mk_var(_QL, LK.fresh_var_keys!(1)), mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :exception   # File unbound: instantiation_error
    end
    # QLF1B: '$qlf_versions'/6 and '$qlf_is_compatible'/1 on header bytes (pl-qlf.c:3498-3680, 3802-3932). `real.qlf` is the first 29
    # bytes of a file 10.1.21's qcompile/1 writes (magic, NUL, version 72, signature 0x8f19cc89: a header is all the
    # predicates read); the others are hand-made variants. Expected values are swipl 10.1.20's own on the
    # same bytes with its signature 0xe5ee110c in the place of 10.1.21's (2026-11-13); the current version is 11.1.0's 73, a file of 72 still loads.
    mktempdir() do d
        magic = "SWI-Prolog .qlf file\n\0"
        sig = UInt8[0x12, 0x32, 0x4e, 0x71, 0x91]
        mk(name, bytes) = (f=joinpath(d, name); write(f, bytes); f)
        realq = mk("real.qlf", vcat(codeunits(magic), UInt8[0x10, 0x81], sig))
        old = mk("old.qlf", vcat(codeunits(magic), UInt8[0x08, 0x81], sig))      # file version 68: the oldest loaded
        tooold = mk("tooold.qlf", vcat(codeunits(magic), UInt8[0x06, 0x81], sig))  # 67
        badsig = mk(
            "badsig.qlf",
            vcat(codeunits(magic), UInt8[0x10, 0x81, 0x02, 0x00, 0x00, 0x00, 0x80])
        )
        badmagic = mk(
            "badmagic.qlf", vcat(codeunits("not a qlf file at all\n\0"), UInt8[0x10, 0x81])
        )
        trunc = mk("trunc.qlf", vcat(codeunits(magic), UInt8[0x10]))         # EOF reads as byte 0xff...: -1 & 0x7f
        empty = mk("empty.qlf", UInt8[])
        nonul = mk("nonul.qlf", codeunits("SWI-Prolog .qlf file\n"))
        missing = joinpath(d, "missing.qlf")
        csig = "2400832649"
        qfe(f, m) = _ql_enc(mk_expr(_QL, _QL[_qls("qlf_format_error"), _qls(f), _qls(m)]))
        function versions(f)
            st, ans = _ql_goal(
                gd,
                ld,
                "\$qlf_versions",
                _QL[_qls(f), (mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:5)...]
            )
            return st, [_ql_enc(a) for a in ans]
        end
        i(x) = _ql_enc(lk_gnd(_QL, x))
        v1() = _QL[mk_var(_QL, LK.fresh_var_keys!(1))]
        # (file, '$qlf_versions' answers or nothing, '$qlf_is_compatible' formal message or nothing = true)
        for (f, vs, cm) in (
            (realq, (73, 68, 72, 2400832649, 2400832649), nothing),
            (old, (73, 68, 68, 2400832649, 2400832649), nothing),
            (
                tooold,
                (73, 68, 67, 2400832649, 2400832649),
                "incompatible version (file: 67, Prolog: 73)"
            ),
            (
                badsig,
                (73, 68, 72, 2400832649, 1),
                "incompatible VM-signature (file: 0x1; Prolog: 0x8f19cc89)"
            )
        )
            st, ans = versions(f)
            @test st === :true
            @test ans[3:7] == [i(x) for x in vs]
            if cm === nothing
                @test _ql_call(gd, ld, "\$qlf_is_compatible", _QL[_qls(f)]) === :ok
            else
                cst, cans = _ql_goal(gd, ld, "\$qlf_is_compatible", _QL[_qls(f)])
                @test cst === :exception
                @test _ql_enc(child(cans[1], 2)) == qfe(f, cm)
            end
        end
        for f in (badmagic, empty, nonul)                    # `Not a SWI-Prolog .qlf file\n`, from both predicates
            for (n, args) in (
                ("\$qlf_is_compatible", _QL[_qls(f)]),
                (
                    "\$qlf_versions",
                    _QL[_qls(f), (mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:5)...]
                )
            )
                st, ans = _ql_goal(gd, ld, n, args)
                @test st === :exception
                @test _ql_enc(child(ans[1], 2)) == qfe(f, "Not a SWI-Prolog .qlf file\n")
            end
        end
        # the file ends inside the version number: qlfVersion's `Sferror` (pl-qlf.c, abf0a5006), from both predicates
        for (n, args) in (
            ("\$qlf_is_compatible", _QL[_qls(trunc)]),
            (
                "\$qlf_versions",
                _QL[_qls(trunc), (mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:5)...]
            )
        )
            st, ans = _ql_goal(gd, ld, n, args)
            @test st === :exception
            @test _ql_enc(child(ans[1], 2)) == qfe(trunc, "Invalid QLF version")
        end
        # a missing file: existence_error(source_sink, File) from open_qlf_file; an unbound or a non-text File from PL_get_file_name
        @test _ql_call(gd, ld, "\$qlf_is_compatible", _QL[_qls(missing)]) === :exception
        @test _ql_goal(
            gd,
            ld,
            "\$qlf_versions",
            _QL[_qls(missing), (mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:5)...]
        )[1] === :exception
        @test _ql_call(gd, ld, "\$qlf_is_compatible", v1()) === :exception
        @test _ql_call(
            gd, ld, "\$qlf_versions", _QL[mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:6]
        ) === :exception
        # a bound answer position is unified, not overwritten: the right values succeed, a wrong one fails
        right = _QL[
            _qls(realq),
            lk_gnd(_QL, 73),
            lk_gnd(_QL, 68),
            lk_gnd(_QL, 72),
            lk_gnd(_QL, 2400832649),
            lk_gnd(_QL, 2400832649)
        ]
        @test _ql_call(gd, ld, "\$qlf_versions", right) === :ok
        for k in 2:6
            wrong = copy(right)
            wrong[k] = lk_gnd(_QL, 1)
            @test _ql_call(gd, ld, "\$qlf_versions", wrong) === :fail
        end
    end
    # QLFB: '$qlf_sources'/2 (pl-qlf.c:3686-3695, 3360-3395, 3587-3623) on a hand-made state file: the header, the saved path, three source
    # entries (F, L, D: source/2, include/2, dependency/2), their 4-byte offsets and the count last. The expected names and kinds are the
    # C text's; the live swipl answer on the same bytes is owed (a probe by the dispatcher: this edit step could not run swipl).
    mktempdir() do d0
        d = realpath(d0)
        file = joinpath(d, "src.qlf")
        header = vcat(
            codeunits("SWI-Prolog .qlf file\n\0"),
            UInt8[0x10, 0x81, 0x12, 0x32, 0x4e, 0x71, 0x91]
        )
        ents = [
            ('F', "/s/a.pl", Int64(0x1234)),
            ('L', "/s/b.pl", Int64(0)),
            ('D', "/s/c.pl", Int64(-1))
        ]
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        w = LK.Sopenmem(bufp, sizep, "w")
        for b in header
            LK.Sputc(Int(b), w)
        end
        LK.qlfPutString(file, LK.STR_NOLEN, w)
        offs = UInt32[]
        for (c, n, h) in ents
            push!(offs, UInt32(LK.Stell(w)))
            LK.Sputc(Int(c), w)
            LK.qlfPutString(n, LK.STR_NOLEN, w)
            LK.qlfPutInt64(h, w)
        end
        foreach(o -> LK.qlfPut4BytesInt(o, w), offs)
        LK.qlfPut4BytesInt(UInt32(length(offs)), w)
        LK.Sclose(w)
        write(file, bufp[][1:sizep[]])
        st, ans = _ql_goal(
            gd, ld, "\$qlf_sources", _QL[_qls(file), mk_var(_QL, LK.fresh_var_keys!(1))]
        )
        @test st === :true
        enc = _ql_enc(ans[3])
        pos = [findfirst(_ql_codes(n), enc) for (_, n, _) in ents]
        @test all(!isnothing, pos) && issorted(first.(pos))      # the three names, in the order of the index
        for (k, f) in enumerate(("source", "include", "dependency"))
            @test occursin(_ql_codes(f), enc)
        end
        # a file that is no QLF file raises qlf_format_error; a missing file raises a file error; an unbound File is an instantiation error
        bad = joinpath(d, "bad.qlf")
        write(bad, codeunits("not a qlf file\n"))
        @test _ql_goal(
            gd, ld, "\$qlf_sources", _QL[_qls(bad), mk_var(_QL, LK.fresh_var_keys!(1))]
        )[1] === :exception
        @test _ql_goal(
            gd,
            ld,
            "\$qlf_sources",
            _QL[_qls(joinpath(d, "none.qlf")), mk_var(_QL, LK.fresh_var_keys!(1))]
        )[1] === :exception
        @test _ql_call(
            gd,
            ld,
            "\$qlf_sources",
            _QL[mk_var(_QL, LK.fresh_var_keys!(1)), mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :exception
    end
    # QLFB: '$qlf_module'/2 (pl-qlf.c:3725-3733, 3410-3497) on a hand-made module file: the header, the saved path, then the body
    # 'Q' (no includes), 'M', the module name as an XR atom, '-' (no source), 'X' (no properties). The statuses are the C text's: a module
    # file answers true, a file whose first entry is a source ('F') defines no module and fails, a file that is no QLF file and a missing
    # file raise. The live swipl answer on the same bytes is owed (a probe by the dispatcher: this edit step could not run swipl).
    mktempdir() do d0
        d = realpath(d0)
        header = vcat(
            codeunits("SWI-Prolog .qlf file\n\0"),
            UInt8[0x10, 0x81, 0x12, 0x32, 0x4e, 0x71, 0x91]
        )
        function qm_file(name::String, body::Function)
            f = joinpath(d, name)
            bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
            sizep = Ref(0)
            w = LK.Sopenmem(bufp, sizep, "w")
            for b in header
                LK.Sputc(Int(b), w)
            end
            LK.qlfPutString(f, LK.STR_NOLEN, w)
            body(w)
            LK.Sclose(w)
            write(f, bufp[][1:sizep[]])
            return f
        end
        good = qm_file("mod.qlf", w -> begin
            LK.Sputc(Int('Q'), w)
            LK.Sputc(Int('M'), w)
            LK.Sputc(LK.XR_ATOM, w)
            LK.qlfPutString("mm", LK.STR_NOLEN, w)
            LK.Sputc(Int('-'), w)
            LK.Sputc(Int('X'), w)
        end)
        @test _ql_call(
            gd, ld, "\$qlf_module", _QL[_qls(good), mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :ok
        srcfile = qm_file("src2.qlf", w -> (LK.Sputc(Int('Q'), w); LK.Sputc(Int('F'), w)))
        @test _ql_call(
            gd, ld, "\$qlf_module", _QL[_qls(srcfile), mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :fail
        bad = joinpath(d, "bad2.qlf")
        write(bad, codeunits("not a qlf file\n"))
        @test _ql_call(
            gd, ld, "\$qlf_module", _QL[_qls(bad), mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :exception
        @test _ql_call(
            gd,
            ld,
            "\$qlf_module",
            _QL[_qls(joinpath(d, "none2.qlf")), mk_var(_QL, LK.fresh_var_keys!(1))]
        ) === :exception
    end
    for (n, ar) in refused
        gd2 = LK.PL_global_data{_QL}()
        ld2 = LK.PL_local_data{_QL}(gd2)
        args = _QL[mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:ar]
        @test _ql_call(gd2, ld2, n, args) === :exception
    end
end

"The formal term of the error/2 term `ex` references, written as `writeq/1` does."
function _ql_formal(ld, ex)::String
    formal = LK.PL_new_term_ref(ld)
    LK.PL_get_arg(ld, 1, ex, formal) || return "no error term"
    return String(copy(LK.PL_get_chars(ld, formal, LK.CVT_WRITEQ)))
end

"The formal term of the error a goal on the `system` predicate `name/length(args)` raises, or its status."
function _ql_raised(gd, ld, name::String, args::Vector)::String
    proc = LK.isCurrentProcedure(sym_key(_qls(name)), length(args), LK.MODULE_system(gd))
    proc === nothing && return "no predicate"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, max(length(args), 1))
    for (i, v) in enumerate(args)
        LK.putSlotValue!(ld, a + i, v, LK.PutVarMap())
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out =
        if rc == LK.PL_S_EXCEPTION
            _ql_formal(ld, LK.PL_exception(ld, qid))
        else
            "status $(Int(rc))"
        end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

# QLFIRI1: pl-qlf.c open_qlf_file (3498-3530, 18168e62): a name `file_name_is_iri` accepts goes to `iri_hook(file, IRI_OPEN, ATOM_read, 0, &s)`
# instead of `Sopen_file`. The hook is '$iri':iri_hook/4 of boot/iri.pl; a scheme nobody has registered raises
# existence_error(iri_scheme, Scheme) (swipl 10.1.20 asked, the three rows). A one-letter scheme and a path with no `://` are no IRI.
@testset "an IRI name through '\$qlf_versions'/6, '\$qlf_is_compatible'/1 and open_qlf_file reaches iri_hook/4 (QLFIRI1)" begin
    @test LK.file_name_is_iri("http://example.org/a.qlf") == 4
    @test LK.file_name_is_iri("https://example.org/b.qlf") == 5
    @test LK.file_name_is_iri("h://example.org/c.qlf") == 0
    @test LK.file_name_is_iri("/tmp/http://x.qlf") == 0
    for (iri, scheme) in (
        ("http://example.org/a.qlf", "http"), ("https://example.org/dir/b.qlf", "https"),
        ("ftp://host/c.qlf", "ftp")
    )
        want = "existence_error(iri_scheme,$scheme)"
        gd = LK.PL_global_data{_QL}()
        ld = LK.PL_local_data{_QL}(gd)
        ld.GD = gd                                          # a query sets it; the last row calls the function itself
        @test _ql_raised(
            gd,
            ld,
            "\$qlf_versions",
            _QL[_qls(iri), (mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:5)...]
        ) == want
        @test _ql_raised(gd, ld, "\$qlf_is_compatible", _QL[_qls(iri)]) == want
        fid = LK.PL_open_foreign_frame(ld)
        @test LK.open_qlf_file(ld, iri) === nothing
        ex = LK.PL_exception(ld, 0)
        @test ex != 0 && _ql_formal(ld, ex) == want
        LK.PL_clear_exception(ld)
        LK.PL_close_foreign_frame(ld, fid)
    end
    # a one-letter scheme is no IRI: an ordinary missing file, an existence_error and no refusal
    gd3 = LK.PL_global_data{_QL}()
    ld3 = LK.PL_local_data{_QL}(gd3)
    one_letter = _QL[
        _qls("h://example.org/c.qlf"), (mk_var(_QL, LK.fresh_var_keys!(1)) for _ in 1:5)...
    ]
    @test _ql_call(gd3, ld3, "\$qlf_versions", one_letter) === :exception
end
