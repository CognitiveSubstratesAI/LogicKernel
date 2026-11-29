# ORIGINAL: a differential of Y1's system predicates (pl-sys.c, pl-prims.c statistics/2, pl-files.c delete_file/1) against swipl at the pin
# test/core_lang/test_sys_swipl.jl — getenv/2, setenv/2, unsetenv/1, get_time/1, sleep/1, statistics/2 and delete_file/1,
# through a PROGRAM (the pattern of test/core_lang/test_between_swipl.jl): test_sys_swipl.pl holds the rows, each a predicate
# `tN(R)`; the kernel consults the program and enumerates every solution of every tN/1, and its lines are compared with
# test_sys_swipl.out — swipl 10.1.20's own (the first 90 rows read the same in 10.1.19), printed by the driver below
# (`ok`, then one line per row: its name and every solution).
# TAG1: row t85 is swipl 11.1.0's (pin af9e2e7e): representation_error(nul_terminated_string([97,0,98])),
# context(system:delete_file/1, _); was (10.1.20) domain_error(file_name, [97,0,98]), the context's message
# 'file name contains a 0-code'. When `swipl` is on PATH the .out is checked against a live run as well, so it cannot go stale.
# The lines of t45 and t111-t115 are swipl 11.1.0's (af9e2e7e) too, printed by the same driver (the .pl says what
# 10.1.20 answered).
# Rows t93 and t95 report the CHANGE of the two erased-clause keys between settled readings; their lines read the same on
# the 11.1.0 oracle (those two rows and t90-t92, t94, printed by the driver below with the .pl's own rows). The settled
# VALUE itself differs: the testset "KNOWN DIFFERENCE ERASE-REL1" below.
# The values the machine decides — the time, the CPU, the stacks, the environment — are compared by TYPE or by an
# order in the rows themselves; the error rows are swipl's formal term AND context, the message of `errno` included.
# The program works in a fresh directory that holds the files delete_file/1 removes (lk_y1_victim, lk_y1_emptydir) and
# one it cannot (lk_y1_nonempty_dir); after the kernel's run the test checks what is left on the disk.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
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
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _SYS_PL = joinpath(@__DIR__, "test_sys_swipl.pl")
const _SYS_OUT = joinpath(@__DIR__, "test_sys_swipl.out")

# the rows' names, in the order of the program
_sys_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_SYS_PL, String))])

# the files the delete_file/1 rows work on, in the current directory
function _sys_prepare()
    write("lk_y1_victim", "")
    mkdir("lk_y1_emptydir")
    mkdir("lk_y1_nonempty_dir")
    write(joinpath("lk_y1_nonempty_dir", "inner"), "")
    return nothing
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function kernel_lines(
    path::String, names::Vector{String}; after::Function=(gd, name) -> nothing
)::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_TL)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 100
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        enc(mk_expr(_TL, _TL[_tls(name), lk_answers(ld, (a:a)...)...]))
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
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        after(gd, name)
        push!(out, "$name" * join(" " .* sols))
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
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# run `f` in a fresh directory with the files the rows work on; the directory is removed afterwards
function _in_prepared_dir(f::Function)
    return mktempdir() do d
        cd(d) do
            _sys_prepare()
            f(d)
        end
    end
end

@testset "Y1: the system predicates == swipl's answers (the .out), through a program" begin
    names = _sys_names()
    expected = String.(readlines(_SYS_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) >= 90
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    @test count(l -> occursin(_codes("existence_error"), l), expected) >= 6   # delete_file's, and one of them a context
    @test count(l -> occursin(_codes("No such file or directory"), l), expected) >= 6
    @test any(l -> occursin(_codes("Invalid argument"), l), expected)         # setenv/2, unsetenv/1 (errno)
    @test any(l -> occursin(_codes("statistics_key"), l), expected)
    @test any(l -> occursin(_codes("permission_error"), l), expected)         # a directory that is not empty
    @test any(l -> occursin(_codes("max_path_length"), l), expected)          # a name of 5000 characters

    kl = _in_prepared_dir() do d
        lines = kernel_lines(_SYS_PL, names)
        # the file system after the run: the victim and the empty directory are gone, the other directory stays
        @test !ispath("lk_y1_victim") && !ispath("lk_y1_emptydir")
        @test isdir("lk_y1_nonempty_dir") && isfile(joinpath("lk_y1_nonempty_dir", "inner"))
        lines
    end
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end
    for k in ("lk_y1_a",)                                          # (the rows' own variable)
        delete!(ENV, k)
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "SYSTEM-PREDICATE DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = _in_prepared_dir(d -> swipl_lines(_SYS_PL, names))
        for (s, e) in zip(sw, expected)              # name every differing row: a long vector is cut in the log
            s == e || println(stderr, "  swipl live ", s, "\n  the .out   ", e)
        end
        @test sw == expected                                       # the .out is swipl's, still
    end
end

# PIN1 step C (D-0447 item 4, condition a): `statistics(erased_clauses, _)` and `(erased_clause_space, _)` are SUMS over
# `gd.procedures_dirty`, so they are the database's erased clauses only if every erase path registers its definition. The
# invariant, read after each row of a program that erases by every path the kernel has (retract/1, erase/1, abolish/1,
# retractall/1; clause GC) and leaves what it erased erased: a definition with erased clauses is in the table AND carries
# P_DIRTYREG, a definition in the table carries P_DIRTYREG, and the number the statistic reads is the number of erased
# clauses the definitions hold. A re-consult erases by `removeClausesPredicate!` through `unloadFile`/`endReconsult`, which
# are LB6b's (`startConsult` refuses it, see src/pl-srcfile.jl): the row for it comes with that step.
const _ERASE_PL = """
:- dynamic wf/1, wg/1, wh/1.
w0(ok).
w1(ok) :- assertz(wf(1)), assertz(wf(2)), retract(wf(1)).
w2(ok) :- assertz(wf(5), Ref), erase(Ref).
w3(ok) :- assertz(wg(1)), assertz(wg(2)), abolish(wg/1).
w4(ok) :- retractall(wf(_)).
w5(ok) :- assertz(wh(1)), garbage_collect_clauses, assertz(wh(2)), garbage_collect_clauses.
"""

function _dirty_registration(gd)
    seen = Base.IdSet{Any}()
    erased = 0
    unregistered = 0
    stale = 0
    for m in gd.modules, (_, proc) in m.procedures
        def = proc.definition
        def in seen && continue
        push!(seen, def)
        (def.flags & LK.P_FOREIGN) != 0 && continue
        n = Int(def.impl_clauses.erased_clauses)
        erased += n
        reg = (def.flags & LK.P_DIRTYREG) != 0
        n > 0 && !(reg && haskey(gd.procedures_dirty, def)) && (unregistered += 1)
        !reg && haskey(gd.procedures_dirty, def) && (stale += 1)
    end
    return (erased=erased, unregistered=unregistered, stale=stale,
        statistic=LK._statistics_erased(gd)[1], dirty=length(gd.procedures_dirty))
end

@testset "PIN1: every erase path registers its definition (the sum behind erased_clauses)" begin
    f = tempname() * ".pl"
    write(f, _ERASE_PL)
    seen = Dict{String, Any}()
    lines = kernel_lines(
        f,
        ["w0", "w1", "w2", "w3", "w4", "w5"];
        after=(gd, name) -> (seen[name] = _dirty_registration(gd))
    )
    rm(f)
    @test lines[1] == "ok"
    @test all(l -> occursin(_codes("ok"), l), lines[2:end])        # every row answered `ok`
    for name in ("w0", "w1", "w2", "w3", "w4")                     # an erasure is registered, and counted (w0: the boot's own)
        r = seen[name]
        @test r.unregistered == 0 && r.stale == 0
        @test r.erased > 0                                         # not vacuous: the row left something erased
        @test r.statistic == r.erased
    end
    # each row adds to what the rows before left erased (nothing runs clause GC between them): retract/1 one clause, erase/1
    # one, abolish/1 its two, retractall/1 the one left
    @test [seen[n].erased - seen["w0"].erased for n in ("w1", "w2", "w3", "w4")] ==
        [1, 2, 4, 5]
    r = seen["w5"]                                                 # clause GC: nothing erased, nothing registered
    @test r.erased == 0 && r.statistic == 0 && r.unregistered == 0 && r.stale == 0 &&
        r.dirty == 0
end

# KNOWN DIFFERENCE ERASE-REL1 (owner item ERASE-REL1: the port of upstream's release accounting, pl-proc.c
# release_clause). What the two erased-clause keys read from a settled state: the kernel `0-0`; swipl 11.1.0 (af9e2e7e),
# asked this same program, answers `k0(counted-(5-1288))`. Upstream raises GD->clauses.erased and erased_size when a clause
# is retracted (pl-proc.c:2735-2736) and lowers them only in release_clause, when its last reference goes
# (pl-proc.c:2108-2113); the kernel sums the clauses its definitions still list (`_statistics_erased`, src/pl-prims.jl).
# A runtime re-wrap adds to upstream's number: wrap_predicate/4 on a wrapper that exists retracts the old closure clause and
# lingers the old reference to it (pl-wrap.c:378-379); on the oracle each such re-wrap raised the settled count by one
# (5-1288, then 6-1440, then 7-1600), and a first wrap changed nothing. Which references make up the five counted before
# any row: not established. No row here re-wraps, so the kernel's own answer to a re-wrap is not pinned.
const _ERASED_SETTLED_PL = """
:- dynamic ef/1, eh/1.
est(E, S) :- statistics(erased_clauses, E), statistics(erased_clause_space, S).
settle :- assertz(eh(1)), garbage_collect_clauses, assertz(eh(2)), garbage_collect_clauses.
k0(R) :- assertz(ef(1)), assertz(ef(2)), retractall(ef(_)), est(E1, _), ( E1 >= 2 -> U = counted ; U = no(E1) ), settle, est(E, S), R = U-(E-S).
"""

@testset "KNOWN DIFFERENCE ERASE-REL1: the settled erased-clause count and size (swipl: 5-1288)" begin
    f = tempname() * ".pl"
    write(f, _ERASED_SETTLED_PL)
    lines = kernel_lines(f, ["k0"])
    rm(f)
    # `counted`: the two retracted clauses were in the count before the settle, so the zeros after it are not vacuous
    # swipl 11.1.0: k0(counted-(5-1288))
    @test lines == [
        "ok",
        "k0 c" * _codes("k0") * "/1(c" * _codes("-") * "/2(a" * _codes("counted") * ",c" *
        _codes("-") * "/2(i0,i0)))"
    ]
end

# WHITE BOX (hand-written from pl-fli.c nul_terminated_text, af9e2e7e): swipl cannot be asked about it from Prolog — every
# caller of the kernel passes CVT_EXCEPTION and none holds a wide text; the errors the predicates raise are rows t111-t115.
@testset "nul_terminated_text: a text with a 0-code, per encoding and per CVT_EXCEPTION (pl-fli.c)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    wide(cs) = LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, UInt32.(cs))), length(cs), LK.ENC_WCHAR, true
    )
    latin1(cs) = LK.PL_chars_t(UInt8.(cs), length(cs), LK.ENC_ISO_LATIN_1, true)
    # (a wide text without a 0-code has 0 BYTES: it is read by its 4-byte units)
    for (txt, free) in (
            (latin1([97, 98]), true), (latin1([97, 0, 98]), false),
            (latin1([97, 98, 0]), false), (wide([97, 0x100]), true),
            (wide([97, 0, 98]), false), (wide([97, 98, 0]), false)
        ),
        flags in (UInt32(0), UInt32(LK.CVT_EXCEPTION))

        fid = LK.PL_open_foreign_frame(ld)
        culprit = LK.PL_new_term_ref(ld)
        @test LK.nul_terminated_text(ld, culprit, txt, flags) == free
        ex = LK.PL_exception(ld, 0)
        raised = !free && (flags & LK.CVT_EXCEPTION) != 0
        @test (ex != 0) == raised
        if raised && ex != 0
            ball = enc(lk_answers(ld, ex)[1])
            @test occursin(_codes("representation_error"), ball)
            @test occursin(_codes("nul_terminated_string"), ball)
        end
        LK.PL_clear_exception(ld)
        LK.PL_discard_foreign_frame(ld, fid)
    end
end
