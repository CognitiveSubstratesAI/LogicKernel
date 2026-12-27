# ORIGINAL: a differential of $complete_atom/3, blob_type_property/2, set_blob_type/2, blob_released/1 and current_atom/1 (pl-atom.c) against swipl at the pin; test/core_lang/test_dwim_swipl.jl's harness
# test/core_lang/test_atom_api_swipl.jl — ATOM-API, through a PROGRAM (the pattern of test/core_lang/test_dwim_swipl.jl):
# test_atom_api_swipl.pl holds the rows, each a predicate `aaNN(R)`; the kernel consults the program and enumerates every
# solution of every aaNN/1, and its lines are compared with test_atom_api_swipl.out — swipl 10.1.20's own, printed by the
# driver below (`ok`, then one line per row: its name and every solution; two runs of the driver were byte-identical). When
# `swipl` is on PATH the .out is checked against a live run as well, so it cannot go stale.
#   * aa01-aa21 `$complete_atom/3` (pl-atom.c extendAtom, global_atom, LINESIZ) over the atoms the program holds;
#   * aa22-aa50 blob_type_property/2 (the 11 properties of `text`, `ucs_text`, `reserved_symbol`, the errors, the statistics);
#   * aa51-aa64 set_blob_type/2; aa65-aa78 blob_released/1 and current_atom/1.
# An LK-ONLY testset reads the kernel's own functions (PL_find_blob_type, add_type_live, the type statistics, extendAtom,
# global_atom) and the register and unregister API functions (the atom reference counts and their debug forms).
# UNVERIFIED on the kernel: gate decides (nothing was compiled when these rows were written): every kernel answer.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AAT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_aas(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_aa_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _aa_enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _aa_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _aa_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _aa_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_aa_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _AA_PL = joinpath(@__DIR__, "test_atom_api_swipl.pl")
const _AA_OUT = joinpath(@__DIR__, "test_atom_api_swipl.out")

# the rows' names, in the order of the program
_aa_names() =
    unique([String(m[1]) for m in eachmatch(r"^(aa\d+)\(R\) :-"m, read(_AA_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _aa_kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _aa_enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_aas(T, name)), 1, LK.MODULE_user(gd))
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
        while (n += 1) <= 100
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        _aa_enc(mk_expr(T, T[_aas(T, name), lk_answers(ld, (a:a)...)...]))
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
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const _AA_DRIVER = raw"""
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
function _aa_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _AA_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the value of a row's line (`aaNN c[codes of aaNN]/1(<value>)`), or nothing for a row without an answer
function _aa_val(line::AbstractString, id::AbstractString)
    pre = id * " c" * _aa_codes(String(id)) * "/1("
    startswith(line, pre) || return nothing
    return line[(length(pre) + 1):(end - 1)]
end
_aa_atom(s::String) = "a" * _aa_codes(s)
_aa_pair(a::String, b::String) = "c[45]/2($a,$b)"
_aa_list(xs) = foldr((x, acc) -> "c[91,124,93]/2($x,$acc)", xs; init="nil")
_aa_c(f::String, args::String...) =
    "c" * _aa_codes(f) * "/$(length(args))(" * join(args, ",") * ")"
_aa_raised(x::String) = _aa_c("raised", x)
_aa_err1(f::String, a::String) = _aa_raised(_aa_c(f, _aa_atom(a)))

# the rows whose swipl answer is "no": the line is the row's name alone
const _AA_FAILING = [
    "aa04", "aa09", "aa10", "aa13", "aa18", "aa31", "aa32", "aa40", "aa44", "aa46", "aa47",
    "aa65", "aa66", "aa67", "aa68", "aa69", "aa71", "aa72", "aa73", "aa74"
]
# the rows whose answer is read off the .out as a value, and what swipl answers (pl-atom.c's documented behaviour)
const _AA_VALUES = Dict(
    "aa07" => _aa_pair("nil", _aa_atom("not_unique")),
    "aa19" => _aa_pair("i1023", _aa_atom("unique")),
    "aa21" => _aa_pair("nil", _aa_atom("not_unique")),
    "aa23" => "i1", "aa24" => "i1", "aa25" => "i0", "aa26" => "i0", "aa27" => "i0",
    "aa28" => _aa_atom("yes"), "aa29" => _aa_atom("yes"), "aa30" => _aa_atom("yes"),
    "aa35" => _aa_atom("yes"), "aa36" => "i2", "aa37" => "i4", "aa39" => _aa_atom("yes"),
    "aa45" => _aa_atom("yes"), "aa48" => _aa_atom("grew"), "aa49" => _aa_atom("grew"),
    "aa50" => _aa_atom("same"), "aa51" => "i7", "aa52" => _aa_atom("yes"),
    "aa70" => _aa_atom("yes"), "aa75" => _aa_atom("yes"), "aa77" => _aa_atom("yes"),
    "aa78" => _aa_atom("yes"),
    "aa22" => _aa_list(
        _aa_atom.(
            [
            "unique", "text", "rank", "padding", "gc_margin", "unregistered",
            "non_garbage", "live", "space"
        ]
        )
    ),
    "aa33" => _aa_list([_aa_atom("text")]), "aa34" => _aa_list([_aa_atom("text")]),
    "aa38" => _aa_list([_aa_atom("ucs_text")]), "aa76" => _aa_list([_aa_atom("x")]),
    "aa11" => _aa_raised(_aa_atom("instantiation_error")),
    "aa58" => _aa_raised(_aa_atom("instantiation_error")),
    "aa60" => _aa_raised(_aa_atom("instantiation_error")),
    "aa61" => _aa_raised(_aa_atom("instantiation_error")),
    "aa08" => _aa_err1("representation_error", "encoding"),
    "aa41" =>
        _aa_raised(_aa_c("existence_error", _aa_atom("blob_type"), _aa_atom("nosuch"))),
    "aa53" => _aa_raised(_aa_c("domain_error", _aa_atom("not_less_than_zero"), "i-1")),
    "aa56" =>
        _aa_raised(_aa_c("type_error", _aa_atom("blob_type_property"), _aa_atom("foo"))),
    "aa57" => _aa_raised(
        _aa_c("domain_error", _aa_atom("blob_type_property"), _aa_c("f", _aa_atom("x")))
    )
)

@testset "ATOM-API: \$complete_atom/3, blob_type_property/2, set_blob_type/2, blob_released/1, current_atom/1 == swipl's answers (the .out), through a program" begin
    names = _aa_names()
    expected = String.(readlines(_AA_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 78 && names == ["aa" * lpad(i, 2, '0') for i in 1:78]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i]), eachindex(names))
    byid = Dict(names[i] => expected[i + 1] for i in eachindex(names))
    for id in _AA_FAILING
        @test byid[id] == id                                              # swipl answers "no"
    end
    for (id, v) in _AA_VALUES
        @test _aa_val(byid[id], id) == v
    end
    # the answering '$complete_atom' rows answer a code list with the prefix, then unique or not_unique
    @test count(
        id -> _aa_val(byid[id], id) !== nothing, ["aa0$i" for i in (1, 2, 3, 5, 6, 7)]
    ) == 6
    @test occursin(_aa_atom("not_unique"), byid["aa01"]) &&
        occursin(_aa_atom("unique"), byid["aa02"])
    @test _aa_val(byid["aa14"], "aa14") == _aa_val(byid["aa01"], "aa01")      # the NUL cuts the prefix
    @test count(l -> occursin("[114,97,105,115,101,100]", l), expected) >= 16   # the error rows: `raised(...)`

    kl = _aa_kernel_lines(_AAT, _AA_PL, names)
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "ATOM-API DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test _aa_swipl_lines(_AA_PL, names) == expected                  # the .out is swipl's, still
    end
end

_aa_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))

@testset "ATOM-API LK-ONLY: the kernel's atom table functions (pl-atom.c PL_find_blob_type, add_type_live, extendAtom, global_atom)" begin
    atoms = LK.do_init_atoms!(LK.atoms_t())

    @testset "PL_find_blob_type (pl-atom.c:624)" begin
        r = LK.PL_find_blob_type(atoms, "text")
        @test r isa LK.blob_registration && r.type === LK.text_atom
        @test LK.PL_find_blob_type(atoms, "nosuch") === nothing
        @test LK.PL_find_blob_type(atoms, "") === nothing
        rs = LK.PL_find_blob_type(atoms, "reserved_symbol")
        @test rs isa LK.blob_registration && rs.type.name == "reserved_symbol"
        @test rs !== r
        # a database holds its own registrations
        other = LK.do_init_atoms!(LK.atoms_t())
        @test LK.PL_find_blob_type(other, "text") !== r
    end

    @testset "type statistics live and space (pl-atom.c:1038 add_type_live)" begin
        reg = LK.PL_find_blob_type(atoms, "text")
        l0, s0 = (@atomic reg.live), (@atomic reg.space)
        rs0 = LK.PL_find_blob_type(atoms, "reserved_symbol")
        rl, rsp = (@atomic rs0.live), (@atomic rs0.space)
        name = "aa_qzx_fifteen_"                                  # 15 bytes
        @test length(name) == 15
        w = LK.lookupAtom(atoms, _aa_bytes(name))
        @test (@atomic reg.live) == l0 + 1 && (@atomic reg.space) == s0 + 15
        @test LK.lookupAtom(atoms, _aa_bytes(name)) == w         # found again: nothing counted twice
        @test (@atomic reg.live) == l0 + 1 && (@atomic reg.space) == s0 + 15
        w2 = LK.lookupAtom(atoms, _aa_bytes("aa_qzx_other"))     # 12 bytes
        @test w2 != w && (@atomic reg.live) == l0 + 2 && (@atomic reg.space) == s0 + 27
        # another type's statistics do not move
        rs = LK.PL_find_blob_type(atoms, "reserved_symbol")
        @test ((@atomic rs.live), (@atomic rs.space)) == (rl, rsp)
        # add_type_live on a fresh registration
        fresh = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        @test (
            fresh.gc_margin, (@atomic fresh.unregistered), fresh.non_garbage,
            (@atomic fresh.live), (@atomic fresh.space)
        ) ==
            (0, 0, 0, 0, 0)
        @test (fresh.rank, fresh.padding, fresh.atom_name) == (1, 1, UInt64(0))
        a = LK.atomValue(atoms, w)
        LK.add_type_live(fresh, a)
        @test (@atomic fresh.live) == 1 && (@atomic fresh.space) == a.length == 15
        LK.add_type_live(fresh, LK.atomValue(atoms, w2))
        @test (@atomic fresh.live) == 2 && (@atomic fresh.space) == 27
    end

    @testset "per-type counters (pl-atom.c sub_size, del_type_units, PL_blob_gc_released, considerAGCType; CLBATOM)" begin
        # written from pl-atom.c:241-301 and :1495-1507 (swipl cannot be asked for a static C function)
        # sub_size: the difference, never below 0 (the counter must not wrap)
        for (cnt, units, want) in
            (
            (10, 3, 7),
            (3, 10, 0),
            (5, 5, 0),
            (0, 0, 0),
            (0, 4, 0),
            (16, 15, 1),
            (15, 16, 0)
        )
            counter = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
            @atomic counter.unregistered = cnt
            LK.sub_size(counter, Val(:unregistered), units)
            @test (@atomic counter.unregistered) == want
        end
        w = LK.lookupAtom(atoms, _aa_bytes("aa_qzx_fifteen_"))     # 15 bytes
        a = LK.atomValue(atoms, w)
        @test a.length == 15
        saved = @atomic a.references
        # del_type_units: only a type with a gc_margin counts; the count stops at 0
        plain = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        @atomic plain.unregistered = 20
        LK.del_type_units(plain, a)
        @test (@atomic plain.unregistered) == 20                              # gc_margin == 0: untouched
        margin = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        margin.gc_margin = 5
        @atomic margin.unregistered = 20
        LK.del_type_units(margin, a)
        @test (@atomic margin.unregistered) == 5
        LK.del_type_units(margin, a)
        @test (@atomic margin.unregistered) == 0                              # 5 - 15 does not wrap
        # PL_blob_gc_released: no reference left takes the units off; the length always leaves `space`
        r = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        r.gc_margin = 5
        @atomic r.unregistered = 20
        @atomic r.space = 40
        @atomic a.references = LK.ATOM_VALID_REFERENCE                      # reference count 0
        LK.PL_blob_gc_released(r, a)
        @test (@atomic r.unregistered) == 5 && (@atomic r.space) == 25
        @atomic a.references = LK.ATOM_VALID_REFERENCE | UInt32(2)          # still referenced: units stay
        LK.PL_blob_gc_released(r, a)
        @test (@atomic r.unregistered) == 5 && (@atomic r.space) == 10
        LK.PL_blob_gc_released(r, a)
        @test (@atomic r.unregistered) == 5 && (@atomic r.space) == 0                   # 10 - 15 does not wrap
        @atomic a.references = saved
        # considerAGCType: margin of the table not 0, type margin not 0, unregistered >= non_garbage + gc_margin
        t = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        t.non_garbage = 2
        @test atoms.margin == 0                                     # KNOWN DIFFERENCE: 10000 in swipl (step S13G1B)
        atoms.margin = 10000
        @atomic t.unregistered = 100
        @test !LK.considerAGCType(atoms, t)                         # the type has no gc_margin
        t.gc_margin = 5
        @atomic t.unregistered = 6
        @test !LK.considerAGCType(atoms, t)                         # 6 < 2 + 5
        @atomic t.unregistered = 7
        @test LK.considerAGCType(atoms, t)                          # 7 >= 2 + 5
        @atomic t.unregistered = 100
        @test LK.considerAGCType(atoms, t)
        margin0 = atoms.margin
        atoms.margin = 0                                            # agc_margin 0 disables all AGC
        @test !LK.considerAGCType(atoms, t)
        atoms.margin = margin0
        @test LK.considerAGCType(atoms, t)
    end

    @testset "del_type_live, add_type_units (pl-atom.c:264-278; written from the C, swipl cannot be asked for a static function)" begin
        w = LK.lookupAtom(atoms, _aa_bytes("aa_qzx_fifteen_"))     # 15 bytes
        a = LK.atomValue(atoms, w)
        @test a.length == 15
        # del_type_live: live down by one, the length off `space`, `space` never below 0
        r = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        @atomic r.live = 3
        @atomic r.space = 40
        LK.del_type_live(r, a)
        @test ((@atomic r.live), (@atomic r.space)) == (2, 25)
        LK.del_type_live(r, a)
        @test ((@atomic r.live), (@atomic r.space)) == (1, 10)
        LK.del_type_live(r, a)
        @test ((@atomic r.live), (@atomic r.space)) == (0, 0)                           # 10 - 15 does not wrap
        # the other statistics are not touched
        @test (r.gc_margin, (@atomic r.unregistered), r.non_garbage) == (0, 0, 0)
        # add_type_live then del_type_live is the identity on a fresh registration
        f = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        LK.add_type_live(f, a)
        @test ((@atomic f.live), (@atomic f.space)) == (1, 15)
        LK.del_type_live(f, a)
        @test ((@atomic f.live), (@atomic f.space)) == (0, 0)
        # add_type_units: only a type with a gc_margin counts the length in `unregistered`
        plain = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        LK.add_type_units(plain, a)
        @test (@atomic plain.unregistered) == 0
        @test ((@atomic plain.live), (@atomic plain.space)) == (0, 0)
        m = LK.blob_registration(LK.text_atom, 1, 1, UInt64(0))
        m.gc_margin = 5
        LK.add_type_units(m, a)
        @test (@atomic m.unregistered) == 15
        LK.add_type_units(m, a)
        @test (@atomic m.unregistered) == 30
        @test ((@atomic m.live), (@atomic m.space), m.non_garbage) == (0, 0, 0)
        LK.del_type_units(m, a)                                     # the inverse
        @test (@atomic m.unregistered) == 15
    end

    @testset "claimAtomSlot, bump_atom_references, register_atom (pl-atom.c:784, :306, :1570; written from the C, static functions)" begin
        at = LK.do_init_atoms!(LK.atoms_t())               # a table of its own: a claimed slot is never given back
        w = LK.lookupAtom(at, _aa_bytes("aa_qzx_bump"))      # 11 bytes, text atom
        a = LK.atomValue(at, w)
        @test a.length == 11 && a.type === LK.text_atom
        # claimAtomSlot: a free slot is reserved, a slot that holds an atom or is reserved is not touched
        used = (@atomic at.highest) - 1
        @test LK.fetchAtomArray(at, used) === a
        before = @atomic a.references
        @test !LK.claimAtomSlot(at, used)
        @test (@atomic a.references) == before
        idx = @atomic at.highest
        (@atomic at.array.blocks[LK.MSB(idx) + 1]) === nothing &&
            LK.allocateAtomBlock(at, LK.MSB(idx))
        @test (@atomic LK.fetchAtomArray(at, idx).references) == 0
        @test LK.claimAtomSlot(at, idx)
        @test (@atomic LK.fetchAtomArray(at, idx).references) == LK.ATOM_RESERVED_REFERENCE
        @test !LK.claimAtomSlot(at, idx)                    # reserved now
        @test (@atomic LK.fetchAtomArray(at, idx).references) == LK.ATOM_RESERVED_REFERENCE
        # bump_atom_references: one more reference; the first one of an unreferenced atom takes it off the unregistered counts
        reg = LK._blob_registration(at, LK.text_atom)
        @test reg !== nothing
        reg.gc_margin = 5
        @atomic reg.unregistered = 40
        @atomic at.unregistered = 3
        V = LK.ATOM_VALID_REFERENCE
        @atomic a.references = V | UInt32(2)
        @test LK.bump_atom_references(at, a, (@atomic a.references))
        @test (@atomic a.references) == V | UInt32(3)
        @test (@atomic at.unregistered) == 3 && (@atomic reg.unregistered) == 40       # it had references: counts untouched
        @atomic a.references = V                                            # reference count 0
        @test LK.bump_atom_references(at, a, (@atomic a.references))
        @test (@atomic a.references) == V | UInt32(1)
        @test (@atomic at.unregistered) == 2
        @test (@atomic reg.unregistered) == 40 - 11                           # del_type_units: the atom's length
        @atomic a.references = V | LK.ATOM_REF_COUNT_MASK                   # the count is at its maximum: stays, answers true
        @test LK.bump_atom_references(at, a, (@atomic a.references))
        @test (@atomic a.references) == V | LK.ATOM_REF_COUNT_MASK
        @test (@atomic at.unregistered) == 2 && (@atomic reg.unregistered) == 29
        @atomic a.references = V | UInt32(5)                                # `ref` stale: the current word is read and used
        @test LK.bump_atom_references(at, a, V | UInt32(3))
        @test (@atomic a.references) == V | UInt32(6)
        @atomic a.references = LK.ATOM_RESERVED_REFERENCE                   # stale and no longer valid: false, no store
        @test !LK.bump_atom_references(at, a, V | UInt32(3))
        @test (@atomic a.references) == LK.ATOM_RESERVED_REFERENCE
        @test (@atomic at.unregistered) == 2
        # register_atom: the new reference word; the same bookkeeping for the first reference
        @atomic reg.unregistered = 40
        @atomic at.unregistered = 3
        @atomic a.references = V | UInt32(2)
        @test LK.register_atom(at, a) == V | UInt32(3)
        @test (@atomic a.references) == V | UInt32(3)
        @test (@atomic at.unregistered) == 3 && (@atomic reg.unregistered) == 40
        @atomic a.references = V
        @test LK.register_atom(at, a) == V | UInt32(1)
        @test (@atomic a.references) == V | UInt32(1)
        @test (@atomic at.unregistered) == 2 && (@atomic reg.unregistered) == 29
        @atomic a.references = V
        @atomic reg.unregistered = 4
        @test LK.register_atom(at, a) == V | UInt32(1)
        @test (@atomic reg.unregistered) == 0                                 # 4 - 11 does not wrap
        @atomic a.references = V
        reg.gc_margin = 0                                           # a type without a gc_margin keeps no units
        @atomic reg.unregistered = 40
        @test LK.register_atom(at, a) == V | UInt32(1)
        @test (@atomic reg.unregistered) == 40 && (@atomic at.unregistered) == 0
        @atomic a.references = V | LK.ATOM_REF_COUNT_MASK                   # at its maximum: returned unchanged, no store
        @test LK.register_atom(at, a) == V | LK.ATOM_REF_COUNT_MASK
        @test (@atomic a.references) == V | LK.ATOM_REF_COUNT_MASK
        @test (@atomic at.unregistered) == 0
    end

    @testset "global_atom (pl-atom.c) and extendAtom (pl-atom.c:2472)" begin
        w1 = LK.lookupAtom(atoms, _aa_bytes("aa_qzx_lk_one"))
        w2 = LK.lookupAtom(atoms, _aa_bytes("aa_qzx_lk_two"))
        a1 = LK.atomValue(atoms, w1)
        @test LK.global_atom(atoms, a1)                           # it has a reference
        bi = LK.atomValue(atoms, LK.builtin_atom("text"))
        @test LK.ATOM_REF_COUNT(@atomic bi.references) == 0 && LK.global_atom(atoms, bi)   # a built-in atom's count is 0: its index decides
        # not found, found and not unique (the common text of `one` and `two` after the prefix), found and unique
        @test LK.extendAtom(atoms, _aa_bytes("aa_qzx_nomatch")) == (false, true, UInt8[])
        found, uniq, common = LK.extendAtom(atoms, _aa_bytes("aa_qzx_lk"))
        @test found && !uniq && String(common) == "_"
        found, uniq, common = LK.extendAtom(atoms, _aa_bytes("aa_qzx_lk_o"))
        @test found && uniq && String(common) == "ne"
        found, uniq, common = LK.extendAtom(atoms, _aa_bytes("aa_qzx_lk_one"))
        @test found && uniq && isempty(common)                    # the prefix is the whole atom
        @test LK.extendAtom(atoms, _aa_bytes("aa_qzx_lk_one_")) == (false, true, UInt8[])   # longer than the atom
        # an atom without references is not offered
        a2 = LK.atomValue(atoms, w2)
        saved = @atomic a2.references
        @atomic a2.references = LK.ATOM_VALID_REFERENCE
        @test !LK.global_atom(atoms, a2)
        found, uniq, common = LK.extendAtom(atoms, _aa_bytes("aa_qzx_lk"))
        @test found && uniq && String(common) == "_one"
        @atomic a2.references = saved
        @test LK.global_atom(atoms, a2)
        # the name is a C string: cut at its first NUL
        LK.lookupAtom(
            atoms, UInt8[_aa_bytes("aa_qzx_nul")..., 0x00, UInt8('t'), UInt8('l')]
        )
        found, uniq, common = LK.extendAtom(atoms, _aa_bytes("aa_qzx_nu"))
        @test found && uniq && String(common) == "l"
        @test LK.extendAtom(atoms, UInt8[_aa_bytes("aa_qzx_nul")..., 0x00]) ==
            (false, true, UInt8[])
        # strlen < LINESIZ: an atom of 1023 bytes is offered, one of 1024 and one of 1030 are not
        @test LK.LINESIZ == 1024
        LK.lookupAtom(atoms, _aa_bytes("aa_qzx_b3_" * 'x'^1013))
        LK.lookupAtom(atoms, _aa_bytes("aa_qzx_b4_" * 'y'^1014))
        LK.lookupAtom(atoms, _aa_bytes("aa_qzx_b5_" * 'z'^1020))
        found, uniq, common = LK.extendAtom(atoms, _aa_bytes("aa_qzx_b"))
        @test found && uniq && length(common) == 1015 && String(common[1:2]) == "3_"
        @test LK.extendAtom(atoms, _aa_bytes("aa_qzx_b4")) == (false, true, UInt8[])
        @test LK.extendAtom(atoms, _aa_bytes("aa_qzx_b5")) == (false, true, UInt8[])
    end

    @testset "register and unregister of the four API functions (pl-atom.c:1071, :1090, :1591, :1751)" begin
        gd = LK.PL_global_data{_AAT}()
        ld = LK.PL_local_data{_AAT}(gd)
        a = _aas(_AAT, "aa_qzx_counted")
        rec = LK.atomValue(gd.atoms, LK._atom_word!(ld, a))
        before = LK.ATOM_REF_COUNT(@atomic rec.references)
        for (reg, unreg) in (
            (() -> LK.PL_register_atom(ld, a), () -> LK.PL_unregister_atom(ld, a)),
            (
                () -> LK._PL_debug_register_atom(ld, a, "pl-atom.c", 1, "f"),
                () -> LK._PL_debug_unregister_atom(ld, a, "pl-atom.c", 1, "f")
            )
        )
            reg()
            @test LK.ATOM_REF_COUNT(@atomic rec.references) == before + 1
            unreg()
            @test LK.ATOM_REF_COUNT(@atomic rec.references) == before
        end
    end
end

# NOT RUN (edit-only lane, LEFTROWS10): expected values are hand-written from pl-atom.c:2336-2348 at the pin (PRED_IMPL("$atom_references", 2)).
@testset "'\$atom_references'/2 (pl-atom.c:2337): the reference count of the atom record" begin
    T = _AAT
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    a = _aas(T, "aa_qzx_refcount")
    w = LK._atom_word!(ld, a)                                   # the word cache gives the reference of its lookup back
    LK.PL_register_atom(ld, a)
    count = Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(ld.atoms, w).references))
    @test count >= 1
    # PL_unify_integer(A2, ATOM_REF_COUNT(av->references)): an unbound A2 is bound to the count
    t = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_atom(ld, t, a)
    @test LK.pl_atom_references2_va(ld, t, 2, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, t + 1) == count
    # a bound A2 is compared: the count succeeds, any other integer fails
    t2 = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_atom(ld, t2, a)
    @test LK.PL_put_integer(ld, t2 + 1, count)
    @test LK.pl_atom_references2_va(ld, t2, 2, ctx) == LK.FTRUE
    t3 = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_atom(ld, t3, a)
    @test LK.PL_put_integer(ld, t3 + 1, count + 1)
    @test LK.pl_atom_references2_va(ld, t3, 2, ctx) == LK.FFALSE
    t4 = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_atom(ld, t4, a)
    @test LK.PL_put_integer(ld, t4 + 1, 0)
    @test LK.pl_atom_references2_va(ld, t4, 2, ctx) == LK.FFALSE
    # PL_get_atom_ex fails for a non-atom: an integer (type_error) and an unbound variable (instantiation_error)
    t5 = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_integer(ld, t5, 7)
    @test LK.pl_atom_references2_va(ld, t5, 2, ctx) == LK.FFALSE
    t6 = LK.PL_new_term_refs(ld, 2)
    @test LK.pl_atom_references2_va(ld, t6, 2, ctx) == LK.FFALSE
    # the count is the one record's: two atoms keep separate counts, and asking twice gives the same answer
    b = _aas(T, "aa_qzx_refcount_b")
    wb = LK._atom_word!(ld, b)
    cb = Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(ld.atoms, wb).references))
    t7 = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_atom(ld, t7, b)
    @test LK.PL_put_integer(ld, t7 + 1, cb)
    @test LK.pl_atom_references2_va(ld, t7, 2, ctx) == LK.FTRUE
    @test LK.pl_atom_references2_va(ld, t7, 2, ctx) == LK.FTRUE
end

# NOT RUN (edit-only lane, LEFTROWS10): expected values are hand-written from pl-atom.c:2353-2600 at the pin ($atom_completions/2,
# extend_alternatives, is_identifier_text, compareMatch) and pl-fli.c:877 (get_atom_ptr_text); the order is `strcmp` of the record's `name`.
_aa_txt(s::AbstractString) =
    if all(c -> UInt32(c) <= 0xff, s)
        LK.PL_chars_t(UInt8[UInt8(c) for c in s], length(s), LK.ENC_ISO_LATIN_1, true)
    else
        cs = UInt32[UInt32(c) for c in s]
        LK.PL_chars_t(
            Vector{UInt8}(reinterpret(UInt8, cs)), length(cs), LK.ENC_WCHAR, true
        )
    end
_aa_rec(ld, w) = LK.atomValue(ld.atoms, w)

"The atom texts of the list `l` (a proper list of atoms), or `nothing`."
function _aa_texts(ld, l::Int)
    h = LK.PL_new_term_ref(ld)
    t = LK.PL_new_term_ref(ld)
    out = String[]
    cur = LK.PL_copy_term_ref(ld, l)
    while LK.PL_get_list(ld, cur, h, t)
        a = LK.PL_get_atom(ld, h)
        a === nothing && return nothing
        push!(out, LK.sym_text(a))
        LK.PL_put_term(ld, cur, t)
    end
    return LK.PL_get_nil(ld, cur) ? out : nothing
end

@testset "'\$atom_completions'/2 and its helpers (pl-atom.c:2353-2600)" begin
    T = _AAT
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    atoms = ld.atoms

    @testset "get_atom_ptr_text (pl-fli.c:877)" begin
        w = LK.lookupAtom(atoms, _aa_bytes("aa_qzx_gat"))
        h = LK.get_atom_ptr_text(_aa_rec(ld, w))
        @test h isa LK.PL_chars_t && h.encoding === LK.ENC_ISO_LATIN_1 && h.canonical
        @test h.length == 10 && String(copy(h.text)) == "aa_qzx_gat"
        wu = LK.lookupUCSAtom(atoms, UInt32[0x61, 0x100, 0x62])
        hu = LK.get_atom_ptr_text(_aa_rec(ld, wu))
        @test hu isa LK.PL_chars_t && hu.encoding === LK.ENC_WCHAR && hu.canonical
        @test hu.length == 3 && length(hu.text) == 12
        @test [LK.text_get_char(hu, i) for i in 0:2] == [0x61, 0x100, 0x62]
        # a non-textual atom (`[]`, reserved_symbol: PL_BLOB_UNIQUE only): false
        @test LK.get_atom_ptr_text(_aa_rec(ld, ld.atom_nil_w)) === nothing
    end

    @testset "is_identifier_text (pl-atom.c:2370)" begin
        for s in ("a", "abc", "abC", "a_b1", "a1_", "ét", "αβ", "aĀ")
            @test LK.is_identifier_text(_aa_txt(s))
        end
        for s in
            ("", "Abc", "_ab", "1ab", "a b", "a-b", "a.b", "ab-", "Ét", "Āa", "[]", "+")
            @test !LK.is_identifier_text(_aa_txt(s))
        end
        @test_throws AssertionError LK.is_identifier_text(     # main's CLAATOM port: `@assert false` for another encoding
            LK.PL_chars_t(UInt8[0x61], 1, LK.ENC_UTF8, false)
        )
    end

    @testset "compareMatch (pl-atom.c:2528): strcmp of the names, unsigned bytes" begin
        r(s) = _aa_rec(ld, LK.lookupAtom(atoms, s isa String ? _aa_bytes(s) : s))
        @test LK.compareMatch(r("aa_qzx_abc"), r("aa_qzx_abd")) == -1
        @test LK.compareMatch(r("aa_qzx_abd"), r("aa_qzx_abc")) == 1
        @test LK.compareMatch(r("aa_qzx_abc"), r("aa_qzx_abc")) == 0
        @test LK.compareMatch(r("aa_qzx_ab"), r("aa_qzx_abc")) == -1       # a prefix is less
        # 0xE9 (e acute) is above 'z' for strcmp (unsigned char)
        @test LK.compareMatch(r(UInt8[0x61, 0xe9]), r(UInt8[0x61, 0x7a])) == 1
        # a ucs_text atom's name ends at its first zero byte: 'a',0,0,0,... compares as "a"
        u = _aa_rec(ld, LK.lookupUCSAtom(atoms, UInt32[0x61, 0x101]))
        @test LK.compareMatch(u, r("a")) == 0
        @test LK.compareMatch(u, r("b")) == -1
    end

    @testset "the predicate: identifier atoms with the prefix, sorted, ALT_SIZ" begin
        pre = "aa_qzx_cmp"
        n79 = pre * 'y'^69
        n80 = pre * 'y'^70
        @test length(n79) == 79 && length(n80) == 80 && LK.ALT_SIZ == 80
        names = [
            pre * "_b", pre * "_a", pre * "_ab", pre, pre * "Z",
            pre * "\u0101",                         # ucs_text: its name is 4 bytes per code point, so strcmp reads only "a"
            pre * " x", pre * "-", pre * "_X", "aa_qzx_cm", "Aa_qzx_cmp", "aa_qzx_cmq", n79,
            n80
        ]
        # registered: the completion offers an atom something references (pl-atom.c:2368 global_atom: ATOM_REF_COUNT != 0)
        for n in names
            LK.PL_register_atom(ld, _aas(T, n))
        end
        # an atom made on bytes has no symbol yet: extend_alternatives finds it and the predicate lists it, as swipl lists every atom
        wns = LK.lookupAtom(atoms, _aa_bytes(pre * "_nosym"))
        @test LK.atomSymbol(ld.atom_symbols, LK.indexAtom(wns)) === nothing
        @test any(
            a -> a === _aa_rec(ld, wns), LK.extend_alternatives(ld, _aa_txt(pre))
        )
        t = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_atom(ld, t, _aas(T, pre))
        @test LK.pl_atom_completions2_va(ld, t, 2, ctx) == LK.FTRUE
        got = _aa_texts(ld, t + 1)
        # strcmp order: the ucs atom (key "a") first, then the prefix itself, 'Z' (0x5a) < '_' (0x5f) < 'y' (0x79), "_X" (0x58) < "_a"
        @test got ==
            [
            pre * "\u0101",
            pre,
            pre * "Z",
            pre * "_X",
            pre * "_a",
            pre * "_ab",
            pre * "_b",
            pre * "_nosym",
            n79
        ]
        @test !(n80 in got) && !(pre * " x" in got) && !(pre * "-" in got) &&
            !("aa_qzx_cm" in got) && !("Aa_qzx_cmp" in got)
        # a bound second argument is compared with the list: a different list fails, the same list succeeds
        t2 = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_atom(ld, t2, _aas(T, pre))
        @test LK.PL_put_atom(ld, t2 + 1, _aas(T, "foo"))
        @test LK.pl_atom_completions2_va(ld, t2, 2, ctx) == LK.FFALSE
        # a prefix with no completion gives []
        t3 = LK.PL_new_term_refs(ld, 2)
        # a STRING prefix makes no atom (PL_get_text takes it)
        LK.putSlotValue!(ld, t3 + 1, lk_gnd(T, "aa_qzx_nosuchprefix"))
        @test LK.pl_atom_completions2_va(ld, t3, 2, ctx) == LK.FTRUE
        @test _aa_texts(ld, t3 + 1) == String[]
        # an ATOM nothing references is not offered, the prefix itself included (global_atom; swipl:
        # `'$atom_completions'(aa_qzx_nosuchprefix, L)` gives [])
        t3a = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_atom(ld, t3a, _aas(T, "aa_qzx_nosuchprefix"))
        @test LK.pl_atom_completions2_va(ld, t3a, 2, ctx) == LK.FTRUE
        @test _aa_texts(ld, t3a + 1) == String[]
        # ... and its unify_nil is checked: a bound non-list second argument fails
        t3b = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_atom(ld, t3b, _aas(T, "aa_qzx_nosuchprefix"))
        @test LK.PL_put_atom(ld, t3b + 1, _aas(T, "foo"))
        @test LK.pl_atom_completions2_va(ld, t3b, 2, ctx) == LK.FFALSE
        # CVT_ALL: an integer prefix is its text; no identifier starts with a digit
        t4 = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_integer(ld, t4, 12)
        @test LK.pl_atom_completions2_va(ld, t4, 2, ctx) == LK.FTRUE
        @test _aa_texts(ld, t4 + 1) == String[]
    end

    @testset "ALT_MAX: the first 256 atoms of the table, sorted" begin
        @test LK.ALT_MAX == 256
        for i in 0:299
            LK.PL_register_atom(ld, _aas(T, "aa_qzx_cap_" * lpad(i, 3, '0')))    # (global_atom, as above)
        end
        t = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_put_atom(ld, t, _aas(T, "aa_qzx_cap_"))
        @test LK.pl_atom_completions2_va(ld, t, 2, ctx) == LK.FTRUE
        got = _aa_texts(ld, t + 1)
        @test got !== nothing && length(got) == 256
        @test got == ["aa_qzx_cap_" * lpad(i, 3, '0') for i in 0:255]
        alts = LK.extend_alternatives(ld, _aa_txt("aa_qzx_cap_"))
        @test alts isa Vector{LK.atom} && length(alts) == 256
    end

    @testset "CVT_EXCEPTION: an unbound prefix fails (instantiation error)" begin
        ld2 = LK.PL_local_data{T}(gd)
        t5 = LK.PL_new_term_refs(ld2, 2)
        @test LK.pl_atom_completions2_va(ld2, t5, 2, ctx) == LK.FFALSE
    end
end
