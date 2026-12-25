# ORIGINAL: SMALLGAP1 — white-box rows of the four hooks of the locale blob (pl-locale.c `write_locale_ref`, `release_locale_ref`,
# `save_locale_ref`, `load_locale_ref`; src/os/pl-locale.jl). The hooks are static C functions
# in the slots of `locale_blob`; the rows call the four functions directly (`write`, `save` and
# `load` are slots of `locale_blob`; the atom collector calls `release` by name). The
# expected values are the C text's own at the pin 18168e629eab; where swipl 10.1.20 answers, its answer is named
# (evidence/SMALLGAP1/probe_locale_ref.pl and .out: the text of a locale blob is `<locale>(0x` + hex digits + `)`, one locale
# writes the same text twice, two locales differ, blob/2 names the type `locale`). The pointer in `%p` is a run-dependent
# address in swipl, so the rows compare the SHAPE and the number the kernel prints (the locale's `serial`).
# test/core_text/test_smallgap1.jl — NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SGT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine: `(gd, ld)`."
function _sg_engine()
    gd = LK.PL_global_data{_SGT}()
    return gd, LK.PL_local_data{_SGT}(gd)
end

"A new locale with a blob (`unifyLocale` without the alias): `(l, a)`, `a` the blob's atom; its one reference is the blob's."
function _sg_blob(gd, ld)
    l = LK.new_locale(_SGT, nothing)
    t = LK.PL_new_term_ref(ld)
    @assert LK.unifyLocale(gd, ld, t, l, false)
    return l, l.symbol::_SGT
end

"The atom word of the blob `a`."
_sg_word(ld, a) = LK._atom_word!(ld, a)

"What `write_locale_ref` (the blob's `write` slot) writes for the blob `a`."
function _sg_write(ld, a)
    io = IOBuffer()
    s = LK._std_stream(ld, io, LK.SIO_OUTPUT)
    @assert LK.write_locale_ref(ld, s, _sg_word(ld, a), 0)
    LK.Sflush(s)
    return String(take!(io))
end

# pl-locale.c write_locale_ref: `Sfprintf(s, "<locale>(%p)", ref->data)`. swipl 10.1.20: `<locale>(0x...)`, hex digits, the same
# locale writes the same text, two locales differ, blob(L, locale).
@testset "SMALLGAP1 write_locale_ref ($(LK_TERM_IMPL))" begin
    gd, ld = _sg_engine()
    l1, a1 = _sg_blob(gd, ld)
    l2, a2 = _sg_blob(gd, ld)
    @test l1.serial != 0 && l2.serial != 0 && l1.serial != l2.serial
    w1 = _sg_write(ld, a1)
    @test w1 == "<locale>(0x" * string(l1.serial; base=16) * ")"
    @test occursin(r"^<locale>\(0x[0-9a-f]+\)$", w1)
    @test _sg_write(ld, a1) == w1              # the same locale, the same text (probe: same(true))
    @test _sg_write(ld, a2) != w1              # two locales differ (probe: differs(true))
    @test _sg_write(ld, a2) == "<locale>(0x" * string(l2.serial; base=16) * ")"
    @test string(LK.blob_type(a1)) == "locale"                   # swipl probe: blob(locale)
    # `%p` prints hex: the 26th locale of the database is `0x1a` (a decimal 26 or a letter-free text would differ)
    l26, a26 = (l2, a2)
    while l26.serial < 26
        l26, a26 = _sg_blob(gd, ld)
    end
    @test l26.serial == 26
    @test _sg_write(ld, a26) == "<locale>(0x1a)"
end

# pl-locale.c release_locale_ref: `if ( --ref->data->references == 0 ) free_locale(ref->data); else ref->data->symbol = 0;`, true.
@testset "SMALLGAP1 release_locale_ref ($(LK_TERM_IMPL))" begin
    gd, ld = _sg_engine()
    # the blob's reference was the only one: the locale is freed (free_locale: the strings emptied, magic 0)
    l, a = _sg_blob(gd, ld)
    @test l.references[] == 1 && l.symbol === a && l.magic == LK.LOCALE_MAGIC
    @test LK.release_locale_ref(gd, a) === true
    @test l.references[] == 0
    @test l.magic == 0 && l.decimal_point == "" && l.thousands_sep == "" &&
        l.alias === nothing
    # another reference is left: the locale lives and forgets its blob handle (`symbol = 0`)
    l, a = _sg_blob(gd, ld)
    LK.acquireLocale(l)
    dp, ts, gr = l.decimal_point, l.thousands_sep, copy(l.grouping)
    @test l.references[] == 2
    @test LK.release_locale_ref(gd, a) === true
    @test l.references[] == 1
    @test l.symbol === nothing
    @test l.magic == LK.LOCALE_MAGIC
    @test l.decimal_point == dp && l.thousands_sep == ts && l.grouping == gr   # not freed: the strings are kept
    # the same, the other reference being an alias's (alias_locale: `references++`)
    l, a = _sg_blob(gd, ld)
    @test LK._alias_locale_table!(gd, l, mk_sym(_SGT, :smallgap1_alias))
    @test l.references[] == 2
    @test LK.release_locale_ref(gd, a) === true
    @test l.references[] == 1 && l.symbol === nothing && l.magic == LK.LOCALE_MAGIC
    @test l.alias !== nothing                                    # the alias is kept
    @test_throws TypeError LK.release_locale_ref(gd, mk_sym(_SGT, :smallgap1_plain))
end

# pl-locale.c save_locale_ref: `return PL_warning("Cannot save reference to <locale>(%p)", ref->data);` (PL_warning returns false).
@testset "SMALLGAP1 save_locale_ref ($(LK_TERM_IMPL))" begin
    gd, ld = _sg_engine()
    l, a = _sg_blob(gd, ld)
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    gd.bootsession = true                                        # the text goes to user_error (pl-init.c vwarning)
    @test LK.save_locale_ref(ld, _sg_word(ld, a), LK.Suser_error(ld)) === false
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) ==
        "ERROR: Cannot save reference to <locale>(0x" * string(l.serial; base=16) * ")\n"
    @test l.references[] == 1                                      # nothing else changed
    gd.bootsession = false
end

# pl-locale.c load_locale_ref: `return PL_new_atom("<saved-locale-ref>");` (a plain atom, not a locale blob).
@testset "SMALLGAP1 load_locale_ref ($(LK_TERM_IMPL))" begin
    gd, ld = _sg_engine()
    w = LK.load_locale_ref(ld, LK.Suser_input(ld))
    atom = LK.atomValue(ld.atoms, w)
    @test String(atom.name[1:(atom.length)]) == "<saved-locale-ref>"      # the type's padding byte follows the text
    @test atom.type !== LK.locale_blob                           # it names no locale
    @test LK.load_locale_ref(ld, LK.Suser_input(ld)) == w        # the same atom each time
end
