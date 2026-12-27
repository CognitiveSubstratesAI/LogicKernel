# ORIGINAL: rows of the blob hooks S13CQ installed: `compare` (pl-prims.c compareAtoms, pl-fli.c compareUCSAtom, pl-ressymbol.c
# compareReservedSymbol), `acquire` (pl-atom.c lookupBlob) and the closure's `write` (pl-wrap.c write_closure). The order of the
# atoms and the raw form of a written closure are swipl 10.1.20's answers (named at each testset); what a type made here answers
# is hand-written, swipl having no such type.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/S13CQ.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the hooks are reached through the term layer (cells, `writeAtom`): src/pl-atom.jl, src/pl-prims.jl, src/pl-wrap.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BQ = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh unbooted engine: `(gd, ld)` with the foreign frame open."
function _bq_engine()
    gd = LK.setupProlog(_BQ)
    ld = LK.PL_local_data{_BQ}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The standard order of the atoms `a` and `b`, compared as cells."
function _bq_cmp(ld, a, b)
    t = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_atom(ld, t, a)
    @test LK.PL_put_atom(ld, t + 1, b)
    return LK.compareStandard_cells(ld, -(t + 1), -(t + 2), false)
end

# swipl 10.1.20: `msort/2` of the atoms of the codes [0x200], [0x1FF,0'a], z, [0xE9], [0x1FF] answers
# z, [0xE9], [0x1FF], [0x1FF,0'a], [0x200]. U+01FF and U+0200 order by code point, not by the bytes of a little-endian unit.
@testset "wide atoms: by code points, then by length (pl-fli.c compareUCSAtom)" begin
    gd, ld = _bq_engine()
    atoms = [lk_sym(_BQ, Symbol(s)) for s in ("z", "é", "ǿ", "ǿa", "Ȁ")]
    @test LK.atomValue(ld.atoms, LK._atom_word!(ld, atoms[3])).type === LK.ucs_atom
    @test LK.atomValue(ld.atoms, LK._atom_word!(ld, atoms[5])).type === LK.ucs_atom
    for i in 1:(length(atoms) - 1)
        @test _bq_cmp(ld, atoms[i], atoms[i + 1]) == LK.CMP_LESS
        @test _bq_cmp(ld, atoms[i + 1], atoms[i]) == LK.CMP_GREATER
    end
    w(i) = LK._atom_word!(ld, atoms[i])
    @test LK.compareUCSAtom(ld, w(3), w(5)) == LK.CMP_LESS
    @test LK.compareUCSAtom(ld, w(4), w(3)) == LK.CMP_GREATER
    @test LK.compareUCSAtom(ld, w(3), w(3)) == LK.CMP_EQUAL
end

# Hand-written from pl-ressymbol.c compareReservedSymbol (bytes, then length): `$` is 0x24, `[` is 0x5B.
@testset "reserved symbols: by their bytes (pl-ressymbol.c compareReservedSymbol)" begin
    gd, ld = _bq_engine()
    r(s) = LK.new_reserved_symbol(ld.atoms, ncodeunits(s), Vector{UInt8}(codeunits(s)))
    @test LK.compareReservedSymbol(ld, r("\$expr"), r("[]")) == LK.CMP_LESS
    @test LK.compareReservedSymbol(ld, r("[]"), r("\$expr")) == LK.CMP_GREATER
    @test LK.compareReservedSymbol(ld, r("[]"), r("[]")) == LK.CMP_EQUAL
end

@testset "a type with a compare hook is ordered by it on cells; acquire is called once per new blob (pl-prims.c, pl-atom.c)" begin
    gd, ld = _bq_engine()
    seen = Tuple{Any, UInt64}[]
    bytes_of(w) = LK.atomValue(ld.atoms, w).name
    # the reverse of the order of the bytes, so the answer is the hook's and not the default's
    cmp_rev(l, a, b) = bytes_of(a) == bytes_of(b) ? 0 : (bytes_of(a) < bytes_of(b) ? 1 : -1)
    acq(data, aref) = push!(seen, (data, aref))
    ty = LK.PL_blob_t(
        LK.PL_BLOB_UNIQUE, "s13cq_probe", nothing, cmp_rev, nothing, acq, nothing, nothing
    )
    a = LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, ty)
    @test length(seen) == 1
    # the hook is given what upstream's reads with `PL_blob_data`: the atom's bytes, a copy of the caller's (not `PL_BLOB_NOCOPY`)
    @test seen[1][1] === bytes_of(LK.blob_handle(a)) && seen[1][2] == LK.blob_handle(a)
    @test seen[1][1] == UInt8[1, 2, 3]
    again = LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, ty)        # found, not made: no acquire
    @test LK.blob_handle(again) == LK.blob_handle(a)
    @test length(seen) == 1
    b = LK.PL_new_blob(ld, UInt8[1, 2, 4], 3, ty)
    @test length(seen) == 2 && seen[2][2] == LK.blob_handle(b) &&
        seen[2][1] == UInt8[1, 2, 4]
    @test _bq_cmp(ld, a, b) == LK.CMP_GREATER
    @test _bq_cmp(ld, b, a) == LK.CMP_LESS
    @test _bq_cmp(ld, a, a) == LK.CMP_EQUAL
end

# swipl 10.1.20, `C` a closure of foo/0: `write(=(C))` style outputs are `=<closure>(foo/0)`, `a<closure>(foo/0)`: raw, no space
# between a symbol character and `<`. The predicate here is system:atom_length/2; its name is `_autoload_predicate_name`'s.
@testset "a closure is written by its type's hook, raw (pl-wrap.c write_closure)" begin
    gd, ld = _bq_engine()
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_BQ, :atom_length)), 2, LK.MODULE_system(gd)
    )
    @test proc !== nothing
    def = proc.definition
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    @test LK.unify_closure(gd, ld, t, def, def.codes, LK.ClauseRef{_BQ}[])
    a = LK.PL_get_atom(ld, t)
    @test a !== nothing && is_blob(a)
    text = "<closure>(" * LK._autoload_predicate_name(gd, def) * ")"
    for prefix in ("", "=", "a", "-")
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        s = LK.Sopenmem(bufp, sizep, "w")
        prefix == "" || LK.Sfputs(prefix, s)
        @test LK.writeAtom(a, LK.write_options(gd, ld, s)) == 1
        LK.Sclose(s)
        @test String(bufp[][1:sizep[]]) == prefix * text
    end
end

# Hand-written from pl-locale.c write_locale_ref (`<locale>(%p)`: here the locale's number) and acquire_locale_ref (one
# reference); swipl prints an address there, which cannot be compared.
@testset "a locale blob: acquired once when made, written <locale>(0x…) (pl-locale.c)" begin
    gd, ld = _bq_engine()
    l = LK.new_locale(_BQ, ld.locale_current)
    @test l.references[] == 0
    t = LK.PL_new_term_refs(ld, 2)
    @test LK.unifyLocale(gd, ld, t, l, false)
    @test l.references[] == 1
    @test LK.unifyLocale(gd, ld, t + 1, l, false)            # the symbol is kept: no new atom, no acquire
    @test l.references[] == 1
    a = LK.PL_get_atom(ld, t)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    @test LK.writeAtom(a, LK.write_options(gd, ld, s)) == 1
    LK.Sclose(s)
    @test String(bufp[][1:sizep[]]) == "<locale>(0x" * string(l.serial; base=16) * ")"
end

# Hand-written from pl-write.c writeBlob (swipl has no such type here): the blob's data in hexadecimal.
@testset "a blob of a type with no write hook is written by writeBlob (pl-write.c writeAtom)" begin
    gd, ld = _bq_engine()
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "s13cx_probe")
    a = LK.PL_new_blob(ld, UInt8[9], 1, ty)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    @test LK.writeAtom(a, LK.write_options(gd, ld, s)) == 1
    LK.Sclose(s)
    @test String(bufp[][1:sizep[]]) == "<#09>"
end
