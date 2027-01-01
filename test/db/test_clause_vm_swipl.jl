# ORIGINAL: a differential of pl-comp.c's '$fetch_vm'/4, '$vmi_property'/2 and '$clause_term_position'/3 (the VM of a clause as Prolog terms, the
# properties of an instruction, the term position of a program counter) against swipl at the pin; the harness of test/db/test_break_pc_swipl.jl
# test/db/test_clause_vm_swipl.jl — through a PROGRAM: test_clause_vm_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel
# consults it and enumerates every solution of every tN/1, and its lines are compared with test_clause_vm_swipl.out — swipl's own (the
# pin's, 10.1.20), printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t8 are '$fetch_vm'/4's errors and bound arguments (a bad PC, the code length, an erased clause, a non-clause), t9-t17
# '$vmi_property'/2 (break and argv of seven instructions, an unknown instruction, an unknown property), t18-t31 the instructions of
# one clause each (a constant, if-then-else, calls, the head's string, big integer, compound, soft-cut, if-then, a qualified call, an
# optimised `is`, a small integer, a dynamic predicate's supervisor), t32-t44 '$clause_term_position'/3 on every boundary of eleven clauses
# and its errors, t45-t55 (S13DIVCOMP3) the operands that are no plain integer, atom or name: a compiled trie's words, the instructions only
# '$vm_assert'/3 writes, and the clauses, closures and C functions of the supervisors ('$xr_member'/2 reads the first two as well; the program
# answers every pointer as `ptr`: swipl's i_fcalldetva names the C function's library and offset, the kernel its dispatch table's index).
# t56-t63 are instructions with a word operand, b_throw, clauses whose code is one i_exit or ends in i_exitcatch / i_exitreset, and
# clause/3 on a compiled trie's clause, which fails. t64-t67 (S13DIVCOMP4) are clauses with an attributed variable, which is no void for
# the compilers of =, ==, var/1 and arithmetic, plain and under the optimise flag, and the errors of the arithmetic compiler. t68 is the positions of an erased clause, t69 clears the break-points while enumerating them.
# t70 (S13DIVCOMP5) is the code of eight conditions of compiled arithmetic, fast but for the one with an `is`, t71 their answers and errors.
# No row is made on a clause with setup_call_cleanup/3 (the position walk of the exit instructions; see the private
# register). UNTESTED when written: nothing compiled (PORT-I1c).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the rows ride the term layer through the program (atoms, integers, floats, strings, compounds): src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CVT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_cvs(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_cv_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _cv_enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _cv_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _cv_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _cv_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_cv_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _CV_PL = joinpath(@__DIR__, "test_clause_vm_swipl.pl")
const _CV_OUT = joinpath(@__DIR__, "test_clause_vm_swipl.out")

# the rows' names, in the order of the program
_cv_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_CV_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _cv_kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    gd.halt_exit = false    # a fault the kernel reports as a system error then raises inside the testset (the halt seam), it does not end the run
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _cv_enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_cvs(T, name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        refused = false
        while (n += 1) <= 100
            rc = try
                LK.PL_next_solution(gd, ld, qid)
            catch e
                e isa LK.NotPortedError || rethrow()
                refused = true
                break
            end
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        _cv_enc(mk_expr(T, T[_cvs(T, name), lk_answers(ld, (a:a)...)...]))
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
        if refused
            push!(out, "$name refused")    # the run's ld is thrown away: the query stays open
            return out
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const _CV_DRIVER = raw"""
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
function _cv_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _CV_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end


# ONE extractor for both sides: how many times a line holds a given text
_cv_count(lines, word) = sum(l -> length(findall(word, l)), lines; init=0)

# KNOWN DIFFERENCES (kernel representation, DIVERGES in src/pl-comp.jl unify_vmi and src/pl-vmi.jl § OPERANDS): swipl stores a string, a
# float and a big integer INLINE in the clause code (pl-vmi.c:556 H_FLOAT CODES_PER_DOUBLE, :603 H_MPZ and :615 H_STRING VM_DYNARGC: the
# indirect's header, data and trailer words), the kernel holds them in the clause's literal table behind ONE operand word, so every PC
# after such an instruction is smaller. The instructions and their order are the same; only the PC numbers differ. Rows: t23 (h_string
# "str": swipl's i_exitfact at PC 3, kernel 2), t24 (h_mpz 10^20: 5, kernel 2), t25 (h_string "x" takes 3 words in swipl and 2 in the
# kernel: swipl's h_float is at 7, h_pop at 9, h_atom(b) at 10, i_exitfact at 12; the kernel's at 6, 8, 9, 11). Each pair below is swipl's text (in the .out) and the kernel's.
_cv_pc(pc::Int, instr::String) = "c[45]/2(i$pc,a" * _cv_codes(instr) * ")"
const _CV_KERNEL_PCS = Dict(
    "t23" => [_cv_pc(3, "i_exitfact") => _cv_pc(2, "i_exitfact")],
    "t24" => [_cv_pc(5, "i_exitfact") => _cv_pc(2, "i_exitfact")],
    "t25" => [
        "c[45]/2(i7,c[104,95,102,108,111,97,116]/1(f1.5))" => "c[45]/2(i6,c[104,95,102,108,111,97,116]/1(f1.5))",
        _cv_pc(9, "h_pop") => _cv_pc(8, "h_pop"),
        "c[45]/2(i10,c[104,95,97,116,111,109]/1(a[98]))" => "c[45]/2(i9,c[104,95,97,116,111,109]/1(a[98]))",
        _cv_pc(12, "i_exitfact") => _cv_pc(11, "i_exitfact")
    ]
)
"The line the KERNEL answers for the .out line `l` (swipl's): the same, but for the PCs of the rows in `_CV_KERNEL_PCS`."
# AN ADOPTED FIX (SYNC: 11.1.3 8a75842ec, src/pl-comp.jl `$clause_term_position`): the return address of a last call that reuses the frame
# (I_LCALL, I_TCALL) is the goal itself; before it the .out's swipl maps it to the goal's first argument (a 1 more). swipl 11.1.3 answers
# the shorter position. (pc, the number of 2s before that 1):
_cv_pos(pc::Int, twos::Int, one::Bool) =
    "c[45]/2(i$pc," * "c[91,124,93]/2(i2,"^twos * (one ? "c[91,124,93]/2(i1,nil)" : "nil") *
    ")"^(twos + 1)
const _CV_ADOPTED = Dict(
    "t35" => [_cv_pos(8, 2, true) => _cv_pos(8, 2, false)],
    "t44" => [_cv_pos(17, 4, true) => _cv_pos(17, 4, false)],
    "t68" => [_cv_pos(8, 2, true) => _cv_pos(8, 2, false)]
)

function _cv_kernel_expected(l::String)::String
    row = String(first(split(l, ' ')))
    pairs = vcat(
        get(_CV_KERNEL_PCS, row, Pair{String, String}[]),
        get(_CV_ADOPTED, row, Pair{String, String}[])
    )
    isempty(pairs) && return l
    for (swipl_text, kernel_text) in pairs
        occursin(swipl_text, l) ||
            error("_CV_KERNEL_PCS: $row has no `$swipl_text` in the .out")
        l = replace(l, swipl_text => kernel_text; count=1)
    end
    return l
end

@testset "CLAUSEVM: '\$fetch_vm'/4, '\$vmi_property'/2, '\$clause_term_position'/3 == swipl's answers (the .out), through a program" begin
    names = _cv_names()
    expected = String.(readlines(_CV_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test names == ["t$i" for i in 0:71]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(
        i -> startswith(expected[i + 1], names[i] * " ") || expected[i + 1] == names[i],
        eachindex(names)
    )
    body = expected[2:end]
    # `c[45]/2` is `PC-Instruction` and `Boundary-Position`; the error kinds, once or twice each; the instructions the rows list
    @test _cv_count(body, "c[45]/2") >= 100
    @test _cv_count(body, _cv_codes("instantiation_error")) == 12 &&
        _cv_count(body, _cv_codes("type_error")) == 9
    @test _cv_count(body, _cv_codes("domain_error")) == 13 &&
        _cv_count(body, _cv_codes("existence_error")) == 1
    @test _cv_count(body, _cv_codes("i_call")) == 11 &&
        _cv_count(body, _cv_codes("i_depart")) == 4         # t20, t22, t64, t65
    @test _cv_count(body, _cv_codes("i_exitfact")) >= 5 &&
        _cv_count(body, _cv_codes("h_mpz")) == 1
    @test _cv_count(body, _cv_codes("h_float")) == 1 &&
        _cv_count(body, _cv_codes("h_string")) == 2
    @test _cv_count(body, "a" * _cv_codes("failed")) >= 10
    @test _cv_count(body, _cv_codes("t_smallint")) == 2 &&
        _cv_count(body, _cv_codes("t_functor")) == 3
    @test _cv_count(body, _cv_codes("clause")) == 5 &&
        _cv_count(body, _cv_codes("closure")) == 2
    @test _cv_count(body, _cv_codes("c_fastcond")) == 8 &&
        _cv_count(body, _cv_codes("a_enter")) >= 13

    kl = _cv_kernel_lines(_CVT, _CV_PL, names)
    @test length(kl) == length(expected)
    for w in ("c[45]/2", _cv_codes("instantiation_error"), _cv_codes("type_error"),
        _cv_codes("domain_error"),
        _cv_codes("existence_error"), _cv_codes("i_call"), _cv_codes("h_mpz"),
        "a" * _cv_codes("failed"))
        @test _cv_count(kl[2:min(end, length(expected))], w) == _cv_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, _cv_kernel_expected(expected[i]))
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "CLAUSEVM DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test _cv_swipl_lines(_CV_PL, names) == expected    # the .out is swipl's, still
    end
end
