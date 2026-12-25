# ORIGINAL: INIT7's gate: the licenses of pl-fli.c (swipl-devel 18168e629eab) in src/pl-fli.jl
# test/core_lang/test_init7_swipl.jl — PL_license, registerForeignLicenses. The reset hooks and the initialise hooks of the same C
# region have the port of FLIGAP1 (test/core_lang/test_fligap1_wb.jl).
#   * Neither function is reached by a Prolog predicate (the list of kept licenses is `static` state): swipl cannot be asked, so each
#     expected value is HAND-WRITTEN from the C source at the pin (src/pl-fli.c: PL_license 6118, registerForeignLicenses 6146: the
#     line of each function's name).
#   * The license rows run on the UNBOOTED database with `system:license/2` defined here as
#     `license(L, M) :- assertz(user:lic_seen(L, M))` (boot/license.pl is not loaded there); the effect read is the facts `lic_seen/2`.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

# `system:license(L, M) :- assertz(user:lic_seen(L, M))` on the unbooted database
function _i7_db(initialised::Bool)::_RDB
    db = _RDB_unbooted()
    gd, ld = db.gd, db.ld
    sys = LK.MODULE_system(gd)
    head = _rf("license", _rv(1), _rv(2))
    pr = LK.lookupProcedure(_rs("license"), 2, sys)
    body = _rf("assertz", _rf(":", _rs("user"), _rf("lic_seen", _rv(1), _rv(2))))
    cl = LK.compileClause(gd, ld, head, body, pr, sys)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    gd.initialised = initialised
    return db
end

# the facts lic_seen/2 in assertion order, as write_canonical writes them; before the first assertz the procedure does not exist
# (the query is not made: an unknown-procedure answer would depend on the unbooted database's flags, `_rcall` writes it as a line)
function _i7_seen(db::_RDB)::Vector{String}
    LK.isCurrentProcedure(sym_key(_rs("lic_seen")), 2, db.user) === nothing &&
        return String[]
    ans = _rcall(db, _rf("lic_seen", _rv(1), _rv(2)))
    (length(ans) == 1 && startswith(ans[1][1], "exception")) && return String[]
    return [a[1] for a in ans]
end

@testset "PL_license before the system is initialised keeps the pair (pl-fli.c: pre_registered, newest first)" begin
    db = _i7_db(false)
    gd, ld = db.gd, db.ld
    @test isempty(gd.foreign_pre_registered_licenses)     # pre_registered == NULL
    @test LK.PL_license(gd, ld, "gpl", "mod_a") === nothing
    @test gd.foreign_pre_registered_licenses == [LK.ForeignLicense("gpl", "mod_a")]
    LK.PL_license(gd, ld, "mit", "mod_b")
    @test gd.foreign_pre_registered_licenses ==
        [LK.ForeignLicense("mit", "mod_b"), LK.ForeignLicense("gpl", "mod_a")]
    @test _i7_seen(db) == String[]                        # nothing was called
    @test LK.ForeignLicense("gpl", "mod_a").license_id == "gpl"
    @test LK.ForeignLicense("gpl", "mod_a").module_id == "mod_a"
end

@testset "registerForeignLicenses (pl-fli.c: each kept pair through PL_license, newest first, then none)" begin
    db = _i7_db(false)
    gd, ld = db.gd, db.ld
    LK.PL_license(gd, ld, "gpl", "mod_a")
    LK.PL_license(gd, ld, "mit", "mod_b")
    LK.PL_license(gd, ld, "bsd", "mod_c")
    @test length(gd.foreign_pre_registered_licenses) == 3 # non-vacuity
    gd.initialised = true                         # PL_initialise's tail has run
    @test LK.registerForeignLicenses(gd, ld) === nothing
    @test isempty(gd.foreign_pre_registered_licenses)     # pre_registered = NULL
    @test _i7_seen(db) ==
        ["lic_seen(bsd,mod_c)", "lic_seen(mit,mod_b)", "lic_seen(gpl,mod_a)"]
    LK.registerForeignLicenses(gd, ld)                    # nothing left: nothing more
    @test length(_i7_seen(db)) == 3
end

@testset "PL_license after initialisation calls system:license/2 at once (pl-fli.c)" begin
    db = _i7_db(true)
    gd, ld = db.gd, db.ld
    @test _i7_seen(db) == String[]                        # non-vacuity: nothing seen yet
    @test LK.PL_license(gd, ld, "gpl", "mod_a") === nothing
    @test _i7_seen(db) == ["lic_seen(gpl,mod_a)"]
    @test isempty(gd.foreign_pre_registered_licenses)     # not kept
    LK.PL_license(gd, ld, "mit", "mod_b")
    @test _i7_seen(db) == ["lic_seen(gpl,mod_a)", "lic_seen(mit,mod_b)"]
    # the foreign frame is closed and the two term references dropped: the query API still works
    @test LK.registerForeignLicenses(gd, ld) === nothing
    @test length(_i7_seen(db)) == 2
end
