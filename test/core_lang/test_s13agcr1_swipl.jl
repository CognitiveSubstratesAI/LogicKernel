# ORIGINAL: the atom references of the clause compiler, functor, module, wrapper, record list and clause reference holders,
# through a PROGRAM (test_s13agcr1_swipl.pl); no swipl-devel test file asks them one by one.
# test/core_lang/test_s13agcr1_swipl.jl — S13AGT2. Each row `aaNN(R)` reads an atom's count with '$atom_references'/2 before a
# holder is made, while it is held and after it is released, and answers the two differences from the first count.
# `_S13AG1_ROWS` is swipl 10.1.20's answer to each row (measured with `s13_rounds(3000)`, so that its clause garbage collection
# ran). The counts that stay above 0 after the release are swipl's own: a module, a wrapper name and a record list key keep theirs.
# SYNC: 10.1.21: aa06-aa09 are read from the text of 10.1.21's pl-comp.c: for_atoms_in_codes names every CA1_DATA operand, so also the atom of `\==`
# and the L_ATOM copy of a last call, which 10.1.20 left registered (its answers: 1-1, 1-1, 2-1, 2-1).
# UNVERIFIED on the kernel: gate decides (nothing was compiled when these rows were written): every kernel answer.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AG1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _AG1_PL = joinpath(@__DIR__, "test_s13agcr1_swipl.pl")

const _S13AG1_ROWS = [
    "aa01" => "1-0",            # a clause head argument
    "aa02" => "1-0",            # Y = atom in a body
    "aa03" => "1-0",            # atom = Y
    "aa04" => "1-0",            # Y == atom
    "aa05" => "1-0",            # atom == Y
    "aa06" => "1-0",            # Y \== atom
    "aa07" => "1-0",            # atom \== Y
    "aa08" => "2-0",            # b :- foo(atom)
    "aa09" => "2-0",            # b :- foo(1), bar(atom)
    "aa10" => "2-0",            # h(f(atom, atom))
    "aa11" => "1-1",            # atom:bar(_) in a body
    "aa12" => "0",              # call((true, atom(X)))
    "aa13" => "1-1",            # functor/3 once, then twice
    "aa14" => "1-1",            # a module
    "aa15" => "1-1",            # a wrapper's name, then unwrap_predicate/2
    "aa16" => "1-1",            # a record list's key, then erase/1
    "aa17" => "0",              # a clause reference unified twice more
    "aa18" => "1-0"             # an atom operand of '$vm_assert'/3, then the clause retracted
]

_ag1_text(t::T) where {T} =
    if kind(t) === GND
        string(lk_value(t))
    elseif kind(t) === EXPR && nchildren(t) == 3
        _ag1_text(child(t, 2)) * sym_text(child(t, 1)) * _ag1_text(child(t, 3))
    elseif kind(t) === SYM
        sym_text(t)
    else
        "?" * string(kind(t))
    end

# the first solution of `name(R)`, as text
function _ag1_row(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::String
)::String where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, Symbol(name))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    answer = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        _ag1_text(lk_answers(ld, (a:a)...)[1]::T)
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "fail"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return answer
end

@testset "S13AGCR1: a holder takes its atom references and gives back what swipl gives back" begin
    gd = LK.PL_global_data{_AG1T}()
    ld = LK.PL_local_data{_AG1T}(gd)
    st, _ = LK.load_file!(gd, ld, _AG1_PL)
    @test st === :ok
    @testset "$name" for (name, expected) in _S13AG1_ROWS
        @test _ag1_row(gd, ld, name) == expected
    end
end
