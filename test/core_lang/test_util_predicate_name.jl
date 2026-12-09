# ORIGINAL: LEFTROWS9 white-box rows — pl-util.c `predicateName` (:137 at the pin 18168e62) as `_autoload_predicate_name`, with its
# `atom_summary(.., 50)` (:105) and `text_summary` (:63) as `atom_summary` / `_text_summary` (src/pl-modul.jl). LK-only: all three are static
# or internal helpers (their text feeds messages and the tracer), swipl 10.1.20 cannot be asked for them; the expected values are HAND-WRITTEN
# from the C:
#     text_summary(txt, 0, maxlen): ASCII text shorter than maxlen is returned as it is; else every character is put, and after the character
#         with index maxlen-6 the text "..." is put and the loop restarts at index length-3 (i = length-4, then i++), maxlen = 0 (no trap again);
#     atom_summary: a text atom -> text_summary; nil -> "[]"; any other blob -> "<blob>";
#     predicateName: [module ':'] atom_summary(name, 50) '/' arity, the module part omitted for `user` and a user-visible system predicate,
#         and "(nil)" in place of the module name when the module is NULL or GD->halt.cleaning == CLN_DATA.
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# test/core_lang/test_util_predicate_name.jl — on every term type:
#   * atom_summary: a short ASCII atom as it is (49 characters at maxlen 50), 50 and 60 characters cut to the first 45 + "..." + the last 3,
#     the cut at maxlen 30, a short non-ASCII atom whole, nil as "[]", a blob as "<blob>";
#   * predicateName: the name and the module's name are summarised at 50; the module is "(nil)" under CLN_DATA (also for a system
#     predicate that `user` can see) and when the definition's module is NULL (index 0); `user` predicates have no prefix in either case.
# Mutation-tested by tools/mutants/CLAPROC2U.py (rows N1-N8).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# 60 distinct-by-position characters: a-z a-z a-h; the summary keeps indexes 0..44 (45 characters), "...", and the last three.
const _PN_TXT = String([Char('a' + (i % 26)) for i in 0:59])
const _PN_CUT50 = _PN_TXT[1:45] * "..." * _PN_TXT[58:60]    # maxlen 50: the trap is at index 44 (= 50 - 6)

@testset "atom_summary / text_summary (pl-util.c:105, :63)" begin
    @test LK.atom_summary(_rs(:foo), 50) == "foo"
    t49 = _PN_TXT[1:49]
    @test LK.atom_summary(_rs(Symbol(t49)), 50) == t49           # length < maxlen and ASCII: as it is
    t50 = _PN_TXT[1:50]
    @test LK.atom_summary(_rs(Symbol(t50)), 50) == t50[1:45] * "..." * t50[48:50]   # length == maxlen: not "shorter": the cut
    @test LK.atom_summary(_rs(Symbol(_PN_TXT)), 50) == _PN_CUT50
    @test length(_PN_CUT50) == 51                                 # non-vacuity: the cut text has 45 + 3 + 3 characters
    @test LK.atom_summary(_rs(Symbol(_PN_TXT)), 30) ==
        _PN_TXT[1:25] * "..." * _PN_TXT[58:60]   # trap at 30 - 6 = 24 (25 characters)
    @test LK.atom_summary(_rs(:café), 50) == "café"              # non-ASCII: not the as-it-is path, still the whole text
    @test LK.atom_summary(LK.mk_nil(_R), 50) == "[]"
    @test LK.atom_summary(mk_blob(_R, UInt64(5), :stream, -3), 50) == "<blob>"
end

@testset "predicateName (pl-util.c:137)" begin
    db = _RDB()
    gd = db.gd
    mm = LK.lookupModule(gd, _rs(:mm))
    pn(def) = LK._autoload_predicate_name(gd, def)

    @testset "the name is summarised at 50" begin
        udef = LK.lookupProcedure(_rs(Symbol(_PN_TXT)), 2, db.user).definition
        @test pn(udef) == _PN_CUT50 * "/2"
        mdef = LK.lookupProcedure(_rs(Symbol(_PN_TXT)), 3, mm).definition
        @test pn(mdef) == "mm:" * _PN_CUT50 * "/3"
    end

    @testset "the module's name is summarised at 50" begin
        lm = LK.lookupModule(gd, _rs(Symbol(_PN_TXT)))
        ldef = LK.lookupProcedure(_rs(:q), 1, lm).definition
        @test pn(ldef) == _PN_CUT50 * ":q/1"
    end

    @testset "(nil) for the module under CLN_DATA" begin
        mdef = LK.lookupProcedure(_rs(:q), 1, mm).definition
        @test pn(mdef) == "mm:q/1"
        sysdef = LK.lookupProcedure(_rs(:rational), 1, LK.MODULE_system(gd)).definition
        @test LK.autoImport(gd, _rs(:rational), 1, db.user) === sysdef    # as test_autoload_trap.jl: now visible in `user`
        @test pn(sysdef) == "rational/1"                          # isUserSystemPredicate: locked, visible, not cleaning
        gd.halt_cleaning = LK.CLN_DATA
        try
            @test pn(mdef) == "(nil):q/1"
            udef = LK.lookupProcedure(_rs(:foo), 0, db.user).definition
            @test pn(udef) == "foo/0"                             # `user` has no prefix, cleaning or not
            @test pn(sysdef) == "(nil):rational/1"                # isUserSystemPredicate is false under CLN_DATA
        finally
            gd.halt_cleaning = LK.CLN_NORMAL
        end
        @test pn(mdef) == "mm:q/1"                                 # back to the module's name
    end

    @testset "(nil) for a NULL module" begin
        mdef = LK.lookupProcedure(_rs(:r), 2, mm).definition
        saved = mdef.module_
        mdef.module_ = 0
        try
            @test pn(mdef) == "(nil):r/2"
        finally
            mdef.module_ = saved
        end
        @test pn(mdef) == "mm:r/2"
    end
end
