# ORIGINAL: rows for the TABGAP1 piece of pl-tabling.c at 18168e62 (10.1.20 has the same text at these lines): the REAL-GAP functions
# `pair_map_init/free/find` (:9355-9380), `dep_free_queue` (:10282), `free_node_array` (:12372), `new_trie_array`/`free_trie_array`
# (:12073-12096), `table_needs_work` (:11974), `claim_answer_table` (:12009) and `cleanupTabling` (:12716).
#   * Oracle where swipl can answer: test_tabgap1_swipl.pl holds six program rows (the per-predicate IDG summary
#     `'$idg_predicate_edges'/3` = pair_map_init/get/find/free; `abolish_all_tables/0` = clear_variant_table + free_node_array;
#     a monotonic table abolished = free_mdep + dep_free_queue); the kernel's answers are compared with
#     test_tabgap1_swipl.out (the pin's swipl, 10.1.20, two identical runs; evidence/TABGAP1/probe_rows.out is the readable form) and,
#     when `swipl` is on PATH, with a live run.
#   * No oracle: the other rows are white-box. `new_trie_array`, `free_trie_array`, `table_needs_work`, `claim_answer_table` and
#     `cleanupTabling` are internal to the C file and `O_PLMT` code of shared tables (no swipl predicate calls them on its own); their
#     expected values are written by hand from the C text, each with the C line in a comment.
#   * UNVERIFIED (nothing was compiled or run when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE: the rows build terms through the term layer (`putSlotValue!`) and read them through the FLI
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tgs(x) = lk_sym(_TG, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::_TG, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        # the kernel's own float writer (write/1 and ~w: format_float(f, 3, 'e'), pl-write.c format_float) = the pin's
        # format("f~w"): Julia's string(::Float64) prints 1.7976931348623157e308 where swipl prints ...e+308 (HARNESS-DIFFERS)
        v isa AbstractFloat && return "f" * LK.format_float(Float64(v), 3, 'e')
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end


const _TG_PL = joinpath(@__DIR__, "test_tabgap1_swipl.pl")
const _TG_OUT = joinpath(@__DIR__, "test_tabgap1_swipl.out")

# the rows' names, in the order of the program
_tg_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_TG_PL, String))])

# the solutions of the row `name`/1, as `enc` lines (a Julia exception, a refusal included, is not caught here)
function _tg_row(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_tgs(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return String["$name undefined"]
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TG, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        n = 0
        while (n += 1) <= 100
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        enc(mk_expr(_TG, _TG[_tgs(name), lk_answers(ld, (a:a)...)...]))
                    catch e
                        "export-error " * first(sprint(showerror, e), 80)
                    end
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return String["$name" * join(" " .* sols)]
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_TG)]
    for name in names
        append!(out, _tg_row(gd, ld, name))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const DRIVER = raw"""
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
    catch(findnsols(100, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end



@testset "tg01: the tabling program rows agree with swipl (pair_map_init/find/get/free, clear_variant_table + free_node_array, free_mdep + dep_free_queue)" begin
    names = _tg_names()
    expected = String.(readlines(_TG_OUT))
    # not a vacuous agreement: a line per row, each with evidence in it (an empty summary, a node with an invalid count, the edges)
    @test names == ["t$i" for i in 0:5]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    @test expected[2] == "t0 c[116,48]/1(c[45]/2(nil,nil))"       # t0: the summary of an empty IDG is []-[]
    @test all(l -> occursin(_codes("node"), l), expected[3:6])    # t1..t4: node(PI, Count, Invalid) lines
    @test occursin(_codes("edge"), expected[3])                   # t1: the edge d -> p
    @test occursin(
        "c[110,111,100,101]/3(c[58]/2(a[117,115,101,114],c[47]/2(a[100],i1)),i1,i1)",
        expected[5]
    )   # t3: d/1 has Invalid = 1

    kl = kernel_lines(_TG_PL, names)
    @test length(kl) == length(expected)
    for i in eachindex(expected)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "TABGAP1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = swipl_lines(_TG_PL, names)
        @test sw == expected                                       # the .out is swipl's, still
    end
end

"A database with the rows' program loaded: `(gd, ld, definition of d/1, p/1, q/1)`."
function _tg_db()
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    st, _ = LK.load_file!(gd, ld, _TG_PL)
    @assert st === :ok
    def(n) = begin
        proc = LK.isCurrentProcedure(sym_key(_tgs(n)), 1, LK.MODULE_user(gd))
        @assert proc !== nothing
        proc.definition
    end
    return gd, ld, def("d"), def("p"), def("q")
end

@testset "tg02: pair_map_init makes an empty map, pair_map_find answers the entry index or 0, pair_map_free empties the map (pl-tabling.c:9355-9380)" begin
    gd, ld, dd, dp, dq = _tg_db()
    @test dd !== dp && dp !== dq

    m = LK.pair_map_init(_TG)
    @test m isa LK.pair_map{_TG}
    @test isempty(m.a) && isempty(m.b) && isempty(m.count) && isempty(m.invalid) &&
        isempty(m.index)
    # two maps are two maps: a row in one is not in the other
    m2 = LK.pair_map_init(_TG)
    @test m2 !== m && m2.a !== m.a && m2.index !== m.index

    # nothing in it: the pair is not found, for a definition on the right and for none (upstream: the empty slot)
    @test LK.pair_map_find(m, dd, dp) == 0
    @test LK.pair_map_find(m, dd, nothing) == 0
    # pair_map_get adds the entries in the order the pairs are first met and pair_map_find answers the same index afterwards
    e1 = LK.pair_map_get(m, dd, dp)
    e2 = LK.pair_map_get(m, dd, dq)
    e3 = LK.pair_map_get(m, dd, nothing)
    @test (e1, e2, e3) == (1, 2, 3)
    @test LK.pair_map_find(m, dd, dp) == e1
    @test LK.pair_map_find(m, dd, dq) == e2
    @test LK.pair_map_find(m, dd, nothing) == e3
    # the pair is ordered: (dp, dd) is a pair of its own, and (dp, nothing) differs from (dd, nothing)
    @test LK.pair_map_find(m, dp, dd) == 0
    @test LK.pair_map_find(m, dp, nothing) == 0
    @test LK.pair_map_find(m, dq, dq) == 0
    # a second get of a known pair adds nothing and answers the same index; find adds nothing
    @test LK.pair_map_get(m, dd, dp) == e1
    @test length(m.a) == 3 && length(m.index) == 3
    @test m.a == [dd, dd, dd] && m.b[1] === dp && m.b[2] === dq && m.b[3] === nothing
    @test m.count == [0, 0, 0] && m.invalid == [0, 0, 0]
    @test isempty(m2.a)                                         # the other map is untouched

    # pair_map_free: every container empty, nothing found, the same map usable again
    @test LK.pair_map_free(m) === nothing
    @test isempty(m.a) && isempty(m.b) && isempty(m.count) && isempty(m.invalid) &&
        isempty(m.index)
    @test LK.pair_map_find(m, dd, dp) == 0
    @test LK.pair_map_get(m, dp, dd) == 1                       # a fresh first entry
    @test LK.pair_map_free(m) === nothing && isempty(m.a)
    @test LK.pair_map_free(m) === nothing                       # freeing an empty map is fine
end

@testset "tg03: dep_free_queue, free_node_array, free_trie_array empty their vector; new_node_array, new_trie_array are empty (pl-tabling.c:10282, 12372, 12073-12096)" begin
    ld = LK.PL_local_data{_TG}(LK.PL_global_data{_TG}())
    q = Int[7, 8, 9]
    @test LK.dep_free_queue(ld, q) === nothing
    @test isempty(q)
    @test LK.dep_free_queue(ld, q) === nothing && isempty(q)        # an empty queue is fine

    na = Int[3, 0, 5]
    @test LK.free_node_array(na) === nothing
    @test isempty(na)

    ta = Int[2, 0, 4]
    @test LK.free_trie_array(ta) === nothing
    @test isempty(ta)

    @test LK.new_node_array() == Int[] && LK.new_node_array() isa Vector{Int}
    @test LK.new_trie_array() == Int[] && LK.new_trie_array() isa Vector{Int}
    @test LK.new_trie_array() !== LK.new_trie_array()           # a new array each time
    @test LK.new_node_array() !== LK.new_node_array()
end

@testset "tg04: clear_variant_table empties the cached start-node array before dropping it (pl-tabling.c:12372 free_node_array in clear_variant_table)" begin
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    @test ld.tabling.variant_table == 0
    # no cache: nothing to free
    @test ld.tabling.start_nodes === nothing
    @test LK.clear_variant_table(ld) === nothing
    @test ld.tabling.start_nodes === nothing
    # a cache: the SAME vector is empty afterwards and the field is nothing
    sn = Int[1, 0, 2]
    ld.tabling.start_nodes = sn
    @test LK.clear_variant_table(ld) === nothing
    @test isempty(sn)
    @test ld.tabling.start_nodes === nothing
end

const _TGN = LK.idg_node{_TG}
const _TGM = LK.idg_mdep{_TG, _TGN}

@testset "tg05: free_mdep empties the queue through dep_free_queue and invalidates the dependency (pl-tabling.c:9975-9981)" begin
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    tr = LK.trie_create(_TG)
    tr.flags |= LK.TRIE_COMPLETE
    c = LK.idg_new(ld, tr)::_TGN
    tr.IDG = c
    q = Int[2, 3, 4]
    m = _TGM(LK.IDG_MDEP_MAGIC, false, UInt32(0), nothing, c, q, 0, nothing)
    @test m.magic == LK.IDG_MDEP_MAGIC && length(m.queue) == 3
    @test LK.free_mdep(ld, m) === nothing
    @test isempty(q) && m.queue === q                           # the queue is emptied, not replaced
    @test m.magic == LK.IDG_MDEP_DEAD                           # 11.0.4 marks it dead for a walk that may still hold it
    # a dependency with an empty queue is freed as well
    m2 = _TGM(LK.IDG_MDEP_MAGIC, false, UInt32(0), nothing, c, Int[], 0, nothing)
    @test LK.free_mdep(ld, m2) === nothing
    @test m2.magic == LK.IDG_MDEP_DEAD && isempty(m2.queue)
end

@testset "tg06: table_needs_work is true for an incomplete table, a complete one with falsecount > 0 or re-evaluating (pl-tabling.c:11974-11989)" begin
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    function mk(; complete::Bool, idg::Bool, falsecount::Int=0, reevaluating::Bool=false)
        tr = LK.trie_create(_TG)
        complete && (tr.flags |= LK.TRIE_COMPLETE)
        if idg
            n = LK.idg_new(ld, tr)::_TGN
            tr.IDG = n
            @atomic n.falsecount = falsecount
            n.reevaluating = reevaluating
        end
        return tr
    end
    # `if ( atrie->data.IDG ) { if ( falsecount > 0 || reevaluating ) return true } return false` inside `if complete`, else `return true`
    @test LK.table_needs_work(mk(complete=false, idg=false))                         # incomplete, no IDG: work
    @test LK.table_needs_work(mk(complete=false, idg=true))                          # incomplete, a clean node: still work
    @test LK.table_needs_work(mk(complete=false, idg=true, falsecount=2, reevaluating=true))
    @test !LK.table_needs_work(mk(complete=true, idg=false))                         # complete, no IDG: done
    @test !LK.table_needs_work(mk(complete=true, idg=true))                          # complete, a clean node: done
    @test LK.table_needs_work(mk(complete=true, idg=true, falsecount=1))             # invalid
    @test LK.table_needs_work(mk(complete=true, idg=true, falsecount=3))
    @test LK.table_needs_work(mk(complete=true, idg=true, reevaluating=true))        # fresh (re-evaluating)
    @test LK.table_needs_work(mk(complete=true, idg=true, falsecount=1, reevaluating=true))
    # the other flags do not matter: a complete table that is shared and clean needs none
    tr = mk(complete=true, idg=false)
    tr.flags |= LK.TRIE_ISSHARED
    @test !LK.table_needs_work(tr)
end

@testset "tg07: claim_answer_table: a private table is the caller's, a shared one is claimed when it needs work (pl-tabling.c:12009-12070)" begin
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    mytid = LK.PL_thread_self(ld)
    tr = LK.trie_create(_TG)
    flagsets = (
        0, Int(LK.AT_CREATE), Int(LK.AT_NOCLAIM), Int(LK.AT_CREATE) | Int(LK.AT_NOCLAIM)
    )
    # a private table, complete or not: the caller's own, no owner is noted
    for f in flagsets
        @test LK.claim_answer_table(ld, tr, f)
    end
    tr.flags |= LK.TRIE_COMPLETE
    for f in flagsets
        @test LK.claim_answer_table(ld, tr, f)
    end
    @test tr.tid == 0
    tr.flags &= ~LK.TRIE_COMPLETE

    # a shared, incomplete table: AT_NOCLAIM leaves it free, every other flag set makes this thread its owner
    tr.flags |= LK.TRIE_ISSHARED
    clref = Ref(LK.word(0))
    for f in flagsets
        tr.tid = 0
        @test LK.claim_answer_table(ld, tr, f, clref)
        @test tr.tid == ((f & Int(LK.AT_NOCLAIM)) != 0 ? 0 : mytid)
        @test clref[] == 0                                      # no clause reference of an incomplete table
    end
    # its own table again: nothing to do, no wait is counted
    tr.tid = mytid
    @test LK.claim_answer_table(ld, tr, 0, clref)
    @test (tr.tid, tr.stats_wait, clref[]) == (mytid, 0, LK.word(0))

    # complete and valid: not claimed, the clause reference is handed out; an empty table's is `fail` (pl-trie.c:5110)
    tr.tid = 0
    tr.flags |= LK.TRIE_COMPLETE
    @test LK.claim_answer_table(ld, tr, 0)
    @test (tr.tid, tr.clause) == (0, LK.word(0))                # no `clrefp`: nothing is compiled
    @test LK.claim_answer_table(ld, tr, 0, clref)
    @test tr.tid == 0
    @test clref[] == LK._atom_word!(ld, _tgs("fail")) && clref[] == tr.clause
    @test !islocked(gd.tabling_cvar.lock)                       # every path released the mutex
end

@testset "tg07b: claim_answer_table raises `deadlock` when the owner waits for a table of this thread (pl-tabling.c:12018-12030)" begin
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    mytid = LK.PL_thread_self(ld)
    a, b = LK.trie_create(_TG), LK.trie_create(_TG)
    a.flags |= LK.TRIE_ISSHARED
    b.flags |= LK.TRIE_ISSHARED
    a.tid = mytid                                               # this thread owns a, thread `mytid + 1` owns b and waits for a
    b.tid = mytid + 1
    LK.register_waiting(gd, mytid + 1, a)
    @test !LK.claim_answer_table(ld, b, 0)
    @test LK.PL_is_atom(ld, ld.exception_bin)
    @test b.tid == mytid + 1                                    # still the other thread's
    @test (b.stats_wait, b.stats_deadlock, a.stats_deadlock) == (0, 2, 1)   # as tw04 of test_tabwait1.jl counts
    @test LK.thread_waits_for_trie(gd, mytid) === nothing       # unregistered before the exception
    @test !islocked(gd.tabling_cvar.lock)
end

@testset "tg08: cleanupTabling returns nothing and leaves the thread's tabling data alone (pl-tabling.c:12716-12737)" begin
    gd, ld, dd, dp, dq = _tg_db()
    before = ld.tabling.variant_table
    @test LK.cleanupTabling(gd, ld) === nothing
    @test ld.tabling.variant_table == before
end
