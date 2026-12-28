# ORIGINAL: LK-ONLY — a blob, a reserved symbol, a dict, a cyclic term, a large integer or a text with the character 0 where a C predicate
# takes an atom, a text or a number: the answer is swipl's, never a Julia exception (S13BLOBTXT; swipl-devel af9e2e7e, 11.1.0).
# test/core_lang/test_s13blobtxt_swipl.jl
# Each row is (the goal, which binds R; the value of R in swipl 11.1.0): `false` when the goal fails, `e(Formal)` for `error(Formal, _)`.
# The answers were taken from swipl 11.1.0 goal by goal; R2 asks them again when the `swipl` on PATH is 11.1.0 or later.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-read.jl, src/pl-write.jl, src/pl-arith.jl, src/os/pl-prologflag.jl, src/os/pl-file.jl,
# src/pl-modul.jl, src/pl-dwim.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_bts(x) = lk_sym(_BT, Symbol(x))

const _BT_ROWS = [
    # the class of a thread is any atom, compared by its handle (pl-thread.c set_thread_class, $debug_thread_class/4)
    (raw"trie_new(T), '$debug_thread_class'(T, 0, A, B), un([A,B], R)", "[var,var]"),
    (raw"trie_new(T), '$debug_thread_class'(T, true, A, B), R = A-B", "0-0"),
    (
        raw"trie_new(T), '$debug_thread_class'(T, true, _, _), '$debug_thread_class'(T, true, A, B), un([A,B], R)",
        "[var,var]"
    ),
    (
        "trie_new(T), set_thread(main, class(T)), thread_property(main, class(C)), same(C, T, R)",
        "same"
    ),
    (
        raw"trie_new(T), set_thread(main, class(T)), '$debug_thread_class'(T, true, A, B), '$debug_thread_class'(T, false, _, _), R = A-B",
        "1-1"
    ),
    (
        "set_thread(main, class([])), thread_property(main, class(C)), same(C, [], R)",
        "same"
    ),
    (
        raw"set_thread(main, class([])), '$debug_thread_class'('[]', true, A, B), R = A-B",
        "0-0"
    ),
    (
        raw"set_thread(main, class([])), '$debug_thread_class'([], true, A, B), '$debug_thread_class'([], false, _, _), set_thread(main, class(user)), R = A-B",
        "1-1"
    ),
    (
        "trie_new(T), thread_create(true, I, [class(T)]), thread_property(I, class(C)), thread_join(I, _), same(C, T, R)",
        "same"
    ),
    # a thread or a queue may have a blob as its alias; get_thread/3 takes the blob for a handle (pl-thread.c). The `[]` row also reads
    # the OS name of its thread, which an alias without a text leaves as it was (its thread keeps the alias: there is no second one)
    (
        "trie_new(T), catch(( thread_create(true, I, [alias(T)]), thread_join(I) ), error(type_error(thread, X), _), true), same(X, T, R)",
        "same"
    ),
    (
        "thread_self(Me), catch(( thread_create(nm(Me), I, [alias([])]), thread_join(I) ), error(type_error(thread, X), _), true), thread_get_message(Me, tname(C), [timeout(120)]), same(X, [], S), ( C == '[' -> R = renamed ; R = S )",
        "same"
    ),
    (
        "trie_new(T), message_queue_create(M, [alias(T)]), thread_send_message(M, a), thread_get_message(M, R)",
        "a"
    ),
    # a flag is named by any atom; a value that is a blob is no name of a setting (pl-prologflag.c, pl-arith.c)
    ("trie_new(T), current_prolog_flag(T, R)", "false"),
    ("trie_new(T), set_prolog_flag(T, 1), current_prolog_flag(T, R)", "1"),
    ("trie_new(T), create_prolog_flag(T, 1, []), current_prolog_flag(T, R)", "1"),
    ("create_prolog_flag([], 1, []), current_prolog_flag([], R)", "1"),
    (
        "trie_new(T), create_prolog_flag(s13x, T, []), current_prolog_flag(s13x, X), same(X, T, R)",
        "same"
    ),
    (
        "trie_new(T), err(set_prolog_flag(double_quotes, T), T, R)",
        "domain_error(double_quotes, blob)"
    ),
    (
        "trie_new(T), err(set_prolog_flag(occurs_check, T), T, R)",
        "domain_error(occurs_check, blob)"
    ),
    (
        "trie_new(T), err(set_prolog_flag(float_overflow, T), T, R)",
        "domain_error(flag_value, blob)"
    ),
    (
        "trie_new(T), err(set_prolog_flag(encoding, T), T, R)",
        "domain_error(encoding, blob)"
    ),
    (
        "trie_new(T), err(create_prolog_flag(s13y, 1, [type(T)]), T, R)",
        "domain_error(prolog_flag_type, blob)"
    ),
    (
        "trie_new(T), err(create_prolog_flag(s13y, 1, [access(T)]), T, R)",
        "domain_error(prolog_flag_access, blob)"
    ),
    # the options of read_term/3 and write_term/2 (pl-read.c, pl-write.c)
    (raw"""trie_new(T), open_string("a. ", I), read_term(I, R, [syntax_errors(T)])""", "a"),
    (
        raw"""trie_new(T), open_string("a b c. ", I), read_term(I, R, [syntax_errors(T)])""",
        "false"
    ),
    (
        raw"""trie_new(T), open_string("a b c. ", I), read_clause(I, R, [syntax_errors(T)])""",
        "false"
    ),
    (
        raw"""trie_new(T), open_string("a. ", I), err(read_term(I, _, [double_quotes(T)]), T, R)""",
        "domain_error(double_quotes, blob)"
    ),
    (
        raw"""trie_new(T), open_string("a. ", I), err(read_term(I, _, [back_quotes(T)]), T, R)""",
        "domain_error(back_quotes, blob)"
    ),
    (
        raw"""trie_new(T), open_string("a. ", I), set_stream(I, file_name(T)), stream_property(I, file_name(F)), same(F, T, R)""",
        "same"
    ),
    (
        raw"""open_string("a. ", I), set_stream(I, file_name([])), stream_property(I, file_name(F)), same(F, [], R)""",
        "same"
    ),
    (
        raw"""open_string("a. ", I), set_stream(I, file_name('')), ( stream_property(I, file_name(R)) -> true ; R = none )""",
        "none"
    ),
    (raw"trie_new(T), '$is_named_var'(T), R = 1", "1"),
    (raw"trie_new(T), err('$code_class'(0'a, T), T, R)", "domain_error(category, blob)"),
    (
        "trie_new(T), err(write_term(f(X), [variable_names([T=X])]), T, R)",
        "domain_error(variable_name, blob)"
    ),
    (
        "write_term(f(X), [variable_names([[]=X])]), R = 1",
        "e(domain_error(variable_name, []))"
    ),
    ("trie_new(T), err(write_term(a, [spacing(T)]), T, R)", "domain_error(spacing, blob)"),
    (
        "trie_new(T), with_output_to(string(S), write_term(a, [integer_format(T), float_format(T)])), atom_string(R, S)",
        "a"
    ),
    ("trie_new(T), err(write_term(a, [quoted(T)]), T, R)", "type_error(bool, blob)"),
    # a predicate, an operator, a key or a module named by a blob
    ("trie_new(T), functor(X, T, 2), functor(X, N, 2), same(N, T, R)", "same"),
    (
        "trie_new(T), compound_name_arguments(X, T, [1]), catch(assertz(X), error(type_error(callable, Y), _), true), same(X, Y, R)",
        "same"
    ),
    ("trie_new(T), dynamic(T/1), current_predicate(T/R)", "1"),
    (
        raw"trie_new(T), dynamic(T/1), functor(H, T, 1), '$get_predicate_attribute'(user:H, defined, R)",
        "1"
    ),
    (
        raw"trie_new(T), dynamic(T/1), functor(H, T, 1), ( '$dwim_predicate'(H, _) -> R = 1 ; R = 0 )",
        "0"
    ),
    ("trie_new(T), ( dwim_match(T, foo) ; dwim_match(foo, T) ), R = 1", "false"),
    ("trie_new(T), op(200, xfx, T), current_op(R, xfx, T)", "200"),
    ("trie_new(T), err(op(200, T, foo), T, R)", "domain_error(operator_specifier, blob)"),
    ("trie_new(T), flag(T, _, 1), flag(T, R, R)", "1"),
    ("trie_new(T), recordz(T, x), recorded(T, R)", "x"),
    ("trie_new(T), b_setval(T, x), b_getval(T, R)", "x"),
    ("trie_new(T), err(nb_getval(T, _), T, R)", "existence_error(variable, blob)"),
    ("trie_new(T), err(T:foo(1), T, R)", "type_error(module, blob)"),
    (
        "trie_new(T), err(set_module(user:class(T)), T, R)",
        "domain_error(module_class, blob)"
    ),
    # the queue of a thread has no name: alias(A) leaves A unbound, a bound argument fails (pl-thread.c message_queue_alias_property, PL_unify_atom(prop, 0))
    ("message_queue_property(1, alias(A)), un([A], R)", "[var]"),
    ("message_queue_property(1, alias(main)), R = yes", "false"),
    ("message_queue_property(1, alias([])), R = yes", "false"),
    (
        "findall(P, message_queue_property(1, P), [alias(A)|L]), un([A|L], R)",
        "[var,size(0)]"
    ),
    ("message_queue_create(Q), findall(P, message_queue_property(Q, P), R)", "[size(0)]"),
    # a text with the character 0 where a name is compared, and in a file name (memfile.c, pl-files.c)
    (
        "use_module(library(memfile)), new_memory_file(M), atom_codes(A, [0'w,0'r,0]), open_memory_file(M, A, R)",
        raw"e(domain_error(io_mode, 'wr\0\'))"
    ),
    (
        "use_module(library(memfile)), new_memory_file(M), trie_new(T), err(open_memory_file(M, T, _), T, R)",
        "domain_error(io_mode, blob)"
    ),
    ("atom_codes(A, [0'w,0'r,0]), prolog_to_os_filename(A, R)", raw"'wr\0\'"),
    ("atom_codes(A, [0'w,0'r,0]), prolog_to_os_filename(R, A)", raw"'wr\0\'"),
    # a retry interval that no count of milliseconds holds waits for the change (pl-thread.c cv_timedwait)
    (
        "X is inf, thread_create((sleep(0.2), assertz(zz1(1))), I, []), thread_wait(catch(zz1(_), _, fail), [retry_every(X), timeout(20), wait_preds([zz1/1])]), thread_join(I), R = ok",
        "ok"
    ),
    (
        "thread_self(M), thread_create((sleep(0.2), thread_send_message(M, a)), I, []), thread_get_message(M, a, [signals(1.0e300)]), thread_join(I), R = ok",
        "ok"
    ),
    # the OS name of a thread is made of an alias that is an atom with a text only (pl-thread.c set_os_thread_name): a blob and `[]`
    # leave the name the thread had
    (
        "trie_new(T), tname(T, C), ( C == '<' -> R = renamed ; R = kept )",
        "kept"
    ),
    # the line of a source location is an int, that of a clause an unsigned int (pl-comp.c assert_term, pl-proc.c)
    (
        raw"'$record_clause'(s13l1(1), aaa, aaa:(-1), C), clause_property(C, line_count(R))",
        "4294967295"
    ),
    (
        raw"'$record_clause'(s13l2(1), aaa, aaa:(-1), _), predicate_property(s13l2(_), line_count(R))",
        "-1"
    ),
    (
        raw"trie_new(T), '$record_clause'(s13l3(1), T, T:2, C), clause_property(C, file(F)), same(F, T, R)",
        "same"
    ),
    (
        raw"'$record_clause'(s13l4(1), aaa, []:2, C), clause_property(C, file(F)), same(F, [], R)",
        "same"
    ),
    # as many hints as there are, whatever the maximum is (pl-index.c $candidate_indexes/3)
    (
        raw"dynamic(s13i/2), forall(between(1, 100, X), assertz(s13i(X, X))), '$candidate_indexes'(s13i/2, L, 1000000), findall(A, (member(H, L), get_dict(arguments, H, A)), R)",
        "[[1],[2]]"
    ),
    (raw"'$candidate_indexes'(s13i/2, L, 1), length(L, R)", "1")
    # MORE ROWS
]

# upstream defines no answer for such an atom: ours is the one of the empty format (pl-write.c writeNumber)
const _BT_OWN = [
    (
        "trie_new(T), write_term(1, [integer_format(T)]), R = 1",
        "e(format('too many arguments'))"
    ),
    (
        "trie_new(T), write_term(1.5, [float_format(T)]), R = 1",
        "e(format('too many arguments'))"
    ),
    ("write_term(1.5, [float_format([])]), R = 1", "e(format('too many arguments'))"),
    # swipl allocates room for the maximum: this answer, or `resource_error(memory)` on a machine that refuses it. Ours allocates per hint.
    (
        raw"'$candidate_indexes'(s13i/2, L, 2147483647), findall(A, (member(H, L), get_dict(arguments, H, A)), R)",
        "[[1],[2]]"
    )
]
const _BT_ALL = [_BT_ROWS; _BT_OWN]

const _BT_PROGRAM = raw"""
un([], []).
un([H|T], [V|R]) :- ( var(H) -> V = var ; V = H ), un(T, R).
same(X, Y, R) :- ( X == Y -> R = same ; R = other ).
% nm(Q) sends Q the first character of the OS name of its thread; `none` where the system has no such file
comm(C) :-
    F = '/proc/thread-self/comm',
    (   exists_file(F) -> open(F, read, S), get_char(S, C), close(S) ; C = none ).
nm(Q) :- comm(C), thread_send_message(Q, tname(C)).
% the same for a thread made with the alias A
tname(A, C) :-
    thread_self(Me),
    thread_create(nm(Me), _, [alias(A), detached(true)]),
    thread_get_message(Me, tname(C), [timeout(120)]).
% the formal of the error of G, with `blob` in the place of T
err(G, T, R) :- catch(( G -> R = none ; R = failed ), error(E, _), ( E =.. [F, A, X], X == T, R =.. [F, A, blob] )).
chk(N, Out) :- catch(( c(N, R0) -> R = R0 ; R = false ), Ex, ( Ex = error(E, _) -> R = e(E) ; R = ball(Ex) )),
    want(N, W), ( R == W -> Out = ok ; Out = got(R) ).
"""

function _bt_file(extra::String)::String
    f = joinpath(mktempdir(), "s13blobtxt.pl")
    open(f, "w") do io
        write(io, _BT_PROGRAM)
        for (n, (goal, _)) in enumerate(_BT_ALL)
            println(io, "c($n, R) :- ", goal, ".")
        end
        for (n, (_, want)) in enumerate(_BT_ALL)
            println(io, "want($n, ", want, ").")
        end
        for n in eachindex(_BT_ALL)
            println(io, "t$n(R) :- chk($n, R).")
        end
        write(io, extra)
    end
    return f
end

function _bt_engine()
    gd = LK.PL_global_data{_BT}()
    ld = LK.PL_local_data{_BT}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    return gd, ld
end

# the first answer of `name/1`: the answer is the atom `ok`
function _bt_ok(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(_bts(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_BT, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ok = false
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        ans = lk_answers(ld, (a:a)...)[1]
        ok = kind(ans) === SYM && !is_blob(ans) && sym_text(ans) == "ok"
        ok || println(stderr, "  ", name, " answered ", ans)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ok
end

@testset "R1 what swipl 11.1.0 answers for an argument without a text" begin
    gd, ld = _bt_engine()
    st, _ = LK.load_file!(gd, ld, _bt_file(""))
    @test st === :ok
    for (n, (goal, _)) in enumerate(_BT_ALL)
        @testset "row $n: $goal" begin
            @test _bt_ok(gd, ld, "t$n")
        end
    end
end

@testset "R2 the rows are swipl's answers (live, when swipl 11.1.0 or later is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned rows are whole: no goal twice, each with an answer (the inert-testset guard: an assertion either way)
    @test allunique(first.(_BT_ALL))
    @test all(!isempty, last.(_BT_ALL))
    version = if swipl === nothing
        0
    else
        parse(
            Int,
            read(
                `$swipl -q -f none -F none -g "current_prolog_flag(version,V),write(V),halt"`,
                String
            )
        )
    end
    if version < 110100
        @info "S13BLOBTXT LIVE CHECK NOT RUN: no swipl 11.1.0 on PATH here."
    else
        n = length(_BT_ROWS)
        driver = ":- initialization((forall(between(1, $n, N), (chk(N, O), writeq(N-O), nl)), halt)).\n"
        out = read(
            pipeline(`$swipl -q -f none -F none $(_bt_file(driver))`; stderr=devnull),
            String
        )
        @test split(strip(out), '\n') == ["$i-ok" for i in 1:n]
    end
end
