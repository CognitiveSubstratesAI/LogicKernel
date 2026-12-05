# ORIGINAL: LogicKernel's own mutation tooling; no swipl-devel counterpart.
# tools/mutants/checks/thash1_cyclic_check.jl: the mechanical check behind THASH1-M110 (audit D-1249 (3)c): the hash of a set of
# CYCLIC shapes, written to .warm/thash1_cyclic_<label>.tsv. It is run by tools/mutants/checks/thash1_m110.sh (warm.sh file,
# reference type) once on the unmutated src, once with the mutant applied, and the two files are compared: a shape whose hash
# differs makes the mutant a REAL survivor. The label comes from .warm/thash1_cyclic_label (the driver writes it). The shapes
# run each in a fresh database, as the cyclic rows of test/core_lang/test_term_hash_pred_swipl.jl do; the observables per shape
# are term_hash/2, term_hash/4 (depth -1 and 3) and variant_hash/2, variant_sha1/2.
# TERM TYPES PER CHUNK: REFERENCE; the check reads the kernel's answers through the FLI only
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "..", "..", "test", "term_under_test.jl"))
const _CT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_cts(x) = lk_sym(_CT, Symbol(x))

_ct_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the answer line writes it: `V<i>` by first occurrence, atoms by their codes, numbers by value."
function _ct_enc(t::_CT, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _ct_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _ct_codes(String(v))
        v isa Integer && return "i$v"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _ct_codes(sym_text(h))) *
           "/$(nchildren(t) - 1)(" *
           join([_ct_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _CT_PROGRAM = raw"""
thx_h(T, R) :- term_hash(T, H), ( var(H) -> R = unbound ; R = H ).
thx_h4(T, D, G, R) :- term_hash(T, D, G, H), ( var(H) -> R = unbound ; R = H ).
"""

# the shapes: the five of A-NEXT 20:40Z item 3, a two-node mutual cycle, a cycle through an attributed variable, and eight more
const _CT_SHAPES = [
    ("s01_f_X", "X = f(X)"),
    ("s02_list_a_X", "X = [a|X]"),
    ("s03_f_X_X", "X = f(X,X)"),
    ("s04_f_Y_Y_Y_is_g_X", "X = f(Y,Y), Y = g(X)"),
    ("s05_f_Y_Y_is_g_X", "X = f(Y), Y = g(X)"),
    ("s06_mutual_2node", "X = f(Y,a), Y = g(X,b)"),
    ("s07_attvar_in_cycle", "put_attr(Z, m, 1), X = f(X,Z)"),
    ("s08_attvar_mutual", "put_attr(Z, m, 1), X = f(Y,a), Y = g(X,Z)"),
    ("s09_shared_ground_sub", "X = f(Z,Z,X), Z = g(a)"),
    ("s10_root_off_cycle", "Y = h(X), X = f(X,a)"),
    ("s11_list_mixed", "X = [1,\"s\",2.5|X]"),
    ("s12_root_revisited_twice", "X = f(X,a,X)"),
    ("s13_mutual_shared", "X = f(Y,Y,X), Y = g(X,a)"),
    ("s14_three_node", "X = f(Y), Y = g(Z), Z = h(X)"),
    ("s15_shared_finished", "X = f(X,Y), Y = g(a)")
]
const _CT_OBS = [
    ("term_hash2", "thx_h(X, R)"),
    ("term_hash4_dm1", "thx_h4(X, -1, 1000000, R)"),
    ("term_hash4_d3", "thx_h4(X, 3, 1000000, R)"),
    ("variant_hash", "variant_hash(X, R)"),
    ("variant_sha1", "variant_sha1(X, R)")
]

"The answer lines of one shape's observables, in ONE fresh database (the ball of an error is reduced to its type: the culprit may be cyclic)."
function _ct_answers(prefix::String)::Vector{String}
    f = joinpath(mktempdir(), "cyc.pl")
    write(
        f,
        _CT_PROGRAM * join(
            [
            "t_c$i(R) :- catch(($prefix, $obs), error(SsuE, _), (SsuE = type_error(T, _) -> R = raised(T) ; functor(SsuE, N, _), R = raised(N))).\n"
            for (i, (_, obs)) in enumerate(_CT_OBS)
        ]
        )
    )
    gd = LK.PL_global_data{_CT}()
    ld = LK.PL_local_data{_CT}(gd)
    st, ball = LK.load_file!(gd, ld, f)
    st === :ok || return fill("load " * _ct_enc(ball::_CT), length(_CT_OBS))
    return [_ct_one(gd, ld, "t_c$i") for i in eachindex(_CT_OBS)]
end

function _ct_one(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_cts(name)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_CT, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    ans = try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            _ct_enc(mk_expr(_CT, _CT[_cts(name), lk_answers(ld, (a:a)...)...]))
        elseif rc == LK.PL_S_EXCEPTION
            "exception"
        else
            "failed"
        end
    catch e
        if e isa LK.NotPortedError
            "notported"
        else
            "julia " * sprint(showerror, e)[1:min(end, 80)]
        end
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ans
end

const _CT_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
const _CT_LABEL = strip(read(joinpath(_CT_ROOT, ".warm", "thash1_cyclic_label"), String))
const _CT_SRC = read(joinpath(_CT_ROOT, "src", "pl-termhash.jl"), String)
const _CT_OUT = joinpath(_CT_ROOT, ".warm", "thash1_cyclic_$(_CT_LABEL).tsv")

@testset "THASH1 cyclic shapes: hash written for $(_CT_LABEL)" begin
    @test !isempty(_CT_LABEL)
    rows = String[
        "# label=$(_CT_LABEL) root_recorded=$(occursin("seen = Dict{Int, Int}(q0 => 1)", _CT_SRC)) src_bytes=$(sizeof(_CT_SRC))"
    ]
    for (sid, prefix) in _CT_SHAPES
        for ((oid, _), ans) in zip(_CT_OBS, _ct_answers(prefix))
            push!(rows, "$sid\t$oid\t$ans")
        end
    end
    write(_CT_OUT, join(rows, "\n") * "\n")
    @test length(rows) == 1 + length(_CT_SHAPES) * length(_CT_OBS)
    # the unmutated hashes must be numbers for the term_hash/2 column of every ground shape: a column of errors proves nothing
    @test count(
        r -> startswith(r, "s0") && occursin("\tterm_hash2\tc[116,95,99,49]/1(i", r), rows
    ) >= 5
end
