# ORIGINAL: PFLAG1's gate — the named pieces of pl-prologflag.c's initPrologFlags (set_arch, set_libswipl, setTmpDirPrologFlag, setTZPrologFlag,
# setVersionPrologFlag), initPrologFlagTable and cleanupPrologFlags, against swipl 10.1.20 where swipl can answer.
# test/core_lang/test_pflag1_swipl.jl
#   * `arch`, `timezone`, `version`, `version_data` and `tmp_dir` are asked of the live `swipl` (skipped with a note where none is on PATH); `tmp_dir`
#     is asked under TMP unset, empty, a path, a path swipl keeps as written, and a value longer than PATH_MAX bytes (Getenv answers NULL: the default).
#   * Hand-written, each with its reason: the flag access bits (`arch`, `timezone`, `version_data` read only; `tmp_dir` writable: the C's FF_READONLY
#     arguments, read from the table's own record), `libswipl` (the kernel's is the LIBPL_PATH fallback, WRITABLE, a path ending `lib/libswipl.so`; swipl's
#     is the loaded library's path, read only: pinned in test_debug_flag_swipl.jl too), `version_git` (the PREFIX `10.1.20-1-g18168e62`; swipl's hash is
#     nine digits long, the kernel's constant eight), and the table functions (`cleanupPrologFlags!`, `initPrologFlagTable`: no swipl predicate reaches them).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — flag definitions of a database (src/os/pl-prologflag.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_pfs(x) = lk_sym(_PF, Symbol(x))

"The atom or integer value of a flag of `gd`, as text, or `nothing` where it has none."
function _pf_val(gd, name::String)
    a = LK.PL_current_prolog_flag(gd, _pfs(name), :atom)
    a === nothing || return sym_text(a)
    i = LK.PL_current_prolog_flag(gd, _pfs(name), :integer)
    return i === nothing ? nothing : string(i)
end

"The flag record of `name` in `gd`, or `nothing`."
_pf_rec(gd, name::String) =
    LK.lookupFlag(gd, LK._atom_word!(gd.atoms, gd.atom_symbols, _pfs(name)))

"The answer of the live swipl for flag `name`, written with `write/1`, with TMP set to `tmp`, or unset where `unset`, or `nothing` without swipl."
function _pf_swipl(name::String; tmp::Union{Nothing, String}=nothing, unset::Bool=false)
    Sys.which("swipl") === nothing && return nothing
    goal = "current_prolog_flag($name, V), write(V), nl"
    cmd = if unset
        `env -u TMP swipl -g $goal -t halt`
    elseif tmp !== nothing
        `env TMP=$tmp swipl -g $goal -t halt`
    else
        `swipl -g $goal -t halt`
    end
    return chomp(read(pipeline(cmd; stderr=devnull), String))
end

@testset "PFLAG1: the flags the named functions define, against swipl" begin
    Sys.which("swipl") === nothing &&
        @info "no swipl on PATH: the live rows are skipped, the pinned ones run"
    gd = LK.PL_global_data{_PF}()
    ld = LK.PL_local_data{_PF}(gd)
    # set_arch: the flag `arch`, read only
    @test _pf_val(gd, "arch") == LK.PLARCH == "x86_64-linux"
    live = _pf_swipl("arch")
    live === nothing || @test _pf_val(gd, "arch") == live
    @test (_pf_rec(gd, "arch").flags & LK.FF_READONLY) != 0
    # setTZPrologFlag: the flag `timezone`, read only, the seconds west of Greenwich
    live = _pf_swipl("timezone")
    live === nothing || @test _pf_val(gd, "timezone") == live
    @test _pf_val(gd, "timezone") == string(LK._timezone_seconds())
    @test (_pf_rec(gd, "timezone").flags & LK.FF_READONLY) != 0
    # setVersionPrologFlag: `version_data` is swi(Major, Minor, Patch, []) of PLVERSION, read only; `version_git` is read only
    live = _pf_swipl("version")
    @test _pf_val(gd, "version") == "110100"
    live === nothing || @test live == "110100"
    if LK._holds_payload(_PF, Int64)                    # the record holds integers (setVersionPrologFlag)
        live = _pf_swipl("version_data")
        fid = LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_current_prolog_flag(gd, ld, _pfs("version_data"), t)
        vd = lk_answers(ld, t)[1]
        @test (_pf_rec(gd, "version_data").flags & LK.FF_READONLY) != 0
        @test sym_text(child(vd, 1)) == "swi" && nchildren(vd) == 5
        @test [lk_value(child(vd, i)) for i in 2:4] ==
            [LK.PLVERSION ÷ 10000, (LK.PLVERSION ÷ 100) % 100, LK.PLVERSION % 100] ==
            [11, 1, 0]
        @test is_nil(child(vd, 5))
        live === nothing || @test live == "swi(11,1,0,[])"
        LK.PL_close_foreign_frame(ld, fid)
    end
    @test _pf_val(gd, "version_git") == "11.1.0-10-gaf9e2e7e"
    live = _pf_swipl("version_git")
    # `git describe` counts from the newest tag the clone has (a clone without V11.1.0 says 10.1.21-86-g…): the commit is what every build names
    live === nothing || @test occursin(r"^\d+\.\d+\.\d+-\d+-gaf9e2e7e", live)
    @test (_pf_rec(gd, "version_git").flags & LK.FF_READONLY) != 0
    # set_libswipl: writable (the LIBPL_PATH fallback), the path of the library under the package directory
    lp = _pf_val(gd, "libswipl")
    @test endswith(lp, joinpath("lib", "libswipl." * LK.SO_EXT))
    @test (_pf_rec(gd, "libswipl").flags & LK.FF_READONLY) == 0
end

@testset "PFLAG1: setTmpDirPrologFlag reads TMP as Getenv and PrologPath do" begin
    gd = LK.PL_global_data{_PF}()
    saved = get(ENV, "TMP", nothing)
    try
        long = "/" * "a"^5000                         # Getenv: a value of PATH_MAX bytes or more does not fit: NULL, the default
        for (val, label) in (
            (nothing, "unset"), ("", "empty"), ("/some/dir", "a path"),
            ("/a//b/./c/", "a path kept as written"), (long, "longer than PATH_MAX")
        )
            val === nothing ? delete!(ENV, "TMP") : (ENV["TMP"] = val)
            LK.setTmpDirPrologFlag(gd)
            got = _pf_val(gd, "tmp_dir")
            live = _pf_swipl("tmp_dir"; tmp=val, unset=(val === nothing))
            expect = val === nothing || length(val) >= LK.PATH_MAX ? LK.SWIPL_TMP_DIR : val
            @test got == expect
            live === nothing || @test got == live
            @test (_pf_rec(gd, "tmp_dir").flags & LK.FF_READONLY) == 0     # writable: FT_ATOM only
        end
    finally
        saved === nothing ? delete!(ENV, "TMP") : (ENV["TMP"] = saved)
    end
end

@testset "PFLAG1: cleanupPrologFlags! and initPrologFlagTable" begin
    gd = LK.PL_global_data{_PF}()
    ld = LK.PL_local_data{_PF}(gd)
    tbl = gd.prolog_flag
    n = length(tbl.entries)
    mask = tbl.mask
    @test n > 100 && !isempty(tbl.table) && _pf_val(gd, "arch") !== nothing
    # initPrologFlagTable: the table that is there, its flags left alone (the `if ( !table )` branch is the constructor's)
    @test LK.initPrologFlagTable(gd) === tbl
    @test length(tbl.entries) == n && _pf_val(gd, "arch") == LK.PLARCH
    # cleanupPrologFlags!: every flag gone, the mask of the initial thread kept
    @test LK.cleanupPrologFlags!(gd, ld) === nothing
    @test isempty(tbl.entries) && isempty(tbl.names) && isempty(tbl.table)
    @test tbl.mask == mask
    @test _pf_val(gd, "arch") === nothing && _pf_val(gd, "version") === nothing &&
        _pf_val(gd, "tmp_dir") === nothing
    @test _pf_rec(gd, "iso") === nothing
    @test LK.initPrologFlagTable(gd) === tbl && isempty(tbl.entries)       # nothing is made again
    # a second cleanup of an empty table is harmless
    @test LK.cleanupPrologFlags!(gd, ld) === nothing && isempty(tbl.entries)
    # the named functions define their flags in a table that is empty: the flag is created (read only where the C says so), in order
    LK.set_arch(gd)
    LK.setTZPrologFlag(gd)
    LK.setTmpDirPrologFlag(gd)
    LK.set_libswipl(gd)
    @test length(tbl.entries) == 4
    @test [sym_text(x) for x in tbl.names] == ["arch", "timezone", "tmp_dir", "libswipl"]
    @test (_pf_rec(gd, "tmp_dir").flags & LK.FF_READONLY) == 0         # made here by setTmpDirPrologFlag: FT_ATOM only
    @test _pf_val(gd, "arch") == LK.PLARCH &&
        _pf_val(gd, "timezone") == string(LK._timezone_seconds())
    # setVersionPrologFlag: version_data (a term of integers, so for a term type that holds them), version_git and cmake_build_type, in that order
    LK.setVersionPrologFlag(gd, ld)
    nm = [sym_text(x) for x in tbl.names]
    @test nm[end - 1] == "version_git" && _pf_val(gd, "version_git") == LK.GIT_VERSION
    @test count(==("version_data"), nm) == (LK._holds_payload(_PF, Int64) ? 1 : 0)
    @test nm[5:end] == (
        if LK._holds_payload(_PF, Int64)
            ["version_data", "version_git", "cmake_build_type"]
        else
            ["version_git", "cmake_build_type"]
        end
    )
end
