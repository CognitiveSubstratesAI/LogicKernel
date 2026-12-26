# ORIGINAL: INIT3's gate (third round): `setTraditional!` and `openResourceDB` of pl-init.c (src/pl-init.jl), swipl-devel 18168e629eab.
# test/core_lang/test_init3_swipl.jl — setTraditional!, the `--traditional` option through parseCommandLineOptions, openResourceDB, SWIPL_BOOT_BASE.
#   * EXPECTED VALUES: none of these is reachable from a predicate (swipl 10.1.20 cannot be asked: both are static or C-only), so every value is derived from the
#     C at the pin (src/pl-init.c: setTraditional 1095-1103, openResourceDB 1341-1391, the `--traditional` branch 1194-1195, replace_extension 1323) and from
#     src/os/pl-os.c (PrologPath, DirName). The lengths are those of the C tests: `strlen(exedir)+strlen("/swipl.prc")+1 < PATH_MAX` and
#     `strlen(home)+1+strlen(SWIPL_BOOT_BASE) < PATH_MAX`, PATH_MAX = 4096.
#   * The search order is read through an OPENER the test passes: it records every (name, flags) it is asked and answers a symbol (the stand-in for a
#     zipper) or `nothing` (NULL). The 4-argument method is the one with the real `zip_open_archive`: a zipper over an archive, NULL for what is none.
#   * The fatal error of the `-x` branch runs with the halt seam off (`gd.halt_exit = false`): the status is read from `gd.halt_exited`, the text from a memory stream.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _I3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and a local data of it."
function _i3_dbs()
    gd = LK.PL_global_data{_I3}()
    ld = LK.PL_local_data{_I3}(gd)
    return gd, ld
end

"""
An opener for `openResourceDB`: records `(name, flags)` in `log`, leaves `errno` as `err` (untouched for `nothing`) and answers `answers[name]`
(`nothing` for a name not in it).
"""
function _i3_opener(log, answers; err::Union{Nothing, Int}=0)
    return function (ld, file, flags)
        push!(log, (file, flags))
        err === nothing || Libc.errno(err)
        return get(answers, file, nothing)
    end
end

"Run `f(ld)` with `user_error` (and `user_input`, so that neither is a terminal) on memory streams; the text written to `user_error`."
function _i3_err(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    stand_in = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    old_err = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    old_in = ld.IO_streams[LK.SNO_USER_INPUT + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = stand_in
    ld.S__iob[LK.SNO_USER_INPUT + 1] = stand_in
    try
        f(ld)
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old_err
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old_err
        ld.IO_streams[LK.SNO_USER_INPUT + 1] = old_in
        ld.S__iob[LK.SNO_USER_INPUT + 1] = old_in
    end
    LK.Sclose(s)
    LK.Sclose(stand_in)
    b = bufp[]
    return (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
end

"The exception `f()` raises, `nothing` where it returns."
function _i3_caught(f)
    try
        f()
    catch e
        return e
    end
    return nothing
end

const _I3_EXE = "/opt/swi/bin/prog"                      # tmp = "/opt/swi/bin/prog.prc", the directory "/opt/swi/bin"
const _I3_PRC = "/opt/swi/bin/prog.prc"
const _I3_SWIPL = "/opt/swi/bin/swipl.prc"
const _I3_HOME = "/opt/swi/home"
const _I3_BOOT = "/opt/swi/home/boot.prc"
const _I3_RDONLY = 1                                    # RC_RDONLY (pl-zip.h)

# pl-init.c:1095-1103 setTraditional: the atom table, where it exists, makes `resetListAtoms` run. On a finished SWI-7 database that is a named refusal, raised
# before the flag write (DIVERGES: upstream writes first): a refused call leaves the database as it was.
@testset "setTraditional!" begin
    gd, _ = _i3_dbs()
    atoms = gd.atoms
    was = atoms.initialised
    try
        atoms.initialised = false                       # GD->atoms.table == NULL
        gd.options.traditional = false
        @test LK.setTraditional!(gd) === true
        @test gd.options.traditional === true

        gd.options.traditional = false
        atoms.initialised = true                        # the table exists: resetListAtoms()
        e = _i3_caught(() -> LK.setTraditional!(gd))
        @test e isa LK.NotPortedError
        @test e.step == "R2 LB7"
        @test LK.sym_text(e.culprit) == "traditional"
        @test e.what ==
            "--traditional (setTraditional, resetListAtoms) on a database made without it"
        @test gd.options.traditional === false          # refused: nothing written
    finally
        atoms.initialised = was
    end
end

# pl-init.c:1194-1195: `--traditional` calls setTraditional(): refused on a finished SWI-7 database, taken where the atom table does not exist yet
@testset "--traditional through parseCommandLineOptions" begin
    for initialised in (true, false)
        gd, ld = _i3_dbs()
        was = gd.atoms.initialised
        try
            gd.atoms.initialised = initialised
            @test gd.options.traditional === false
            parse =
                () -> LK.parseCommandLineOptions(
                    gd, ld, gd.options, gd.cmdline, ["--traditional"]
                )
            if initialised
                e = _i3_caught(parse)
                @test e isa LK.NotPortedError
                @test e.step == "R2 LB7" && occursin("made without it", e.what)
            else
                @test parse() == String[]
            end
            @test gd.options.traditional === !initialised
        finally
            gd.atoms.initialised = was
        end
    end
    gd, ld = _i3_dbs()                                  # another long option does not touch it
    @test LK.parseCommandLineOptions(gd, ld, gd.options, gd.cmdline, ["--quiet"]) ==
        String[]
    @test gd.options.traditional === false
end

# pl-init.c:1347 (SWIPL_BOOT_BASE, config.h's default)
@testset "SWIPL_BOOT_BASE" begin
    @test LK.SWIPL_BOOT_BASE == "boot.prc"
end

# pl-init.c:1352-1391 openResourceDB: the order of the names, the first that opens ends the search
@testset "openResourceDB: the search order" begin
    gd, ld = _i3_dbs()
    gd.defaults_home = _I3_HOME
    gd.options.bootFrom = nothing

    log = Tuple{String, Int}[]                          # nothing opens: all three are tried, in this order
    @test LK.openResourceDB(
        gd, ld, _I3_EXE, false, _i3_opener(log, Dict{String, Any}())
    ) ===
        nothing
    @test log == [(_I3_PRC, _I3_RDONLY), (_I3_SWIPL, _I3_RDONLY), (_I3_BOOT, _I3_RDONLY)]

    log = Tuple{String, Int}[]                          # the executable's own .prc ends it
    r = LK.openResourceDB(
        gd,
        ld,
        _I3_EXE,
        false,
        _i3_opener(
            log, Dict{String, Any}(_I3_PRC => :z1, _I3_SWIPL => :z2, _I3_BOOT => :z3)
        )
    )
    @test r === :z1
    @test log == [(_I3_PRC, _I3_RDONLY)]

    log = Tuple{String, Int}[]                          # swipl.prc next to it
    r = LK.openResourceDB(
        gd,
        ld,
        _I3_EXE,
        false,
        _i3_opener(log, Dict{String, Any}(_I3_SWIPL => :z2, _I3_BOOT => :z3))
    )
    @test r === :z2
    @test log == [(_I3_PRC, _I3_RDONLY), (_I3_SWIPL, _I3_RDONLY)]

    log = Tuple{String, Int}[]                          # boot.prc of the home: its answer is the answer
    r = LK.openResourceDB(
        gd, ld, _I3_EXE, false, _i3_opener(log, Dict{String, Any}(_I3_BOOT => :z3))
    )
    @test r === :z3
    @test length(log) == 3

    log = Tuple{String, Int}[]                          # no home: no third try
    gd.defaults_home = nothing
    @test LK.openResourceDB(
        gd, ld, _I3_EXE, false, _i3_opener(log, Dict{String, Any}(_I3_BOOT => :z3))
    ) ===
        nothing
    @test log == [(_I3_PRC, _I3_RDONLY), (_I3_SWIPL, _I3_RDONLY)]
    gd.defaults_home = _I3_HOME

    # the extension is replaced (replace_extension), `.prc` appended where there is none
    log = Tuple{String, Int}[]
    LK.openResourceDB(
        gd, ld, "/opt/swi/bin/prog.exe", false, _i3_opener(log, Dict{String, Any}())
    )
    @test log[1] == (_I3_PRC, _I3_RDONLY)
    log = Tuple{String, Int}[]
    LK.openResourceDB(gd, ld, "bin/prog", false, _i3_opener(log, Dict{String, Any}()))
    @test log == [("bin/prog.prc", 1), ("bin/swipl.prc", 1), (_I3_BOOT, 1)]
    log = Tuple{String, Int}[]                          # a file in the working directory: DirName is "."
    LK.openResourceDB(gd, ld, "prog", false, _i3_opener(log, Dict{String, Any}()))
    @test log[1:2] == [("prog.prc", 1), ("./swipl.prc", 1)]
end

# pl-init.c:1358-1364: `-x file` is the only name tried, unless the program is a #! script
@testset "openResourceDB: -x" begin
    gd, ld = _i3_dbs()
    gd.halt_exit = false                                # a fatal error here is recorded: it must not end the test process
    empty!(gd.halt_exited)
    gd.defaults_home = _I3_HOME
    gd.options.bootFrom = "/x/state.zip"

    log = Tuple{String, Int}[]
    r = LK.openResourceDB(
        gd,
        ld,
        _I3_EXE,
        false,
        _i3_opener(log, Dict{String, Any}("/x/state.zip" => :zx, _I3_PRC => :z1))
    )
    @test r === :zx
    @test log == [("/x/state.zip", _I3_RDONLY)]
    @test isempty(gd.halt_exited)

    log = Tuple{String, Int}[]                          # is_hash_bang: the -x file is not looked at
    r = LK.openResourceDB(
        gd,
        ld,
        _I3_EXE,
        true,
        _i3_opener(log, Dict{String, Any}("/x/state.zip" => :zx, _I3_PRC => :z1))
    )
    @test r === :z1
    @test log == [(_I3_PRC, _I3_RDONLY)]
end

# pl-init.c:1360-1362: a -x file that does not open is a fatal error naming the file and the OS error, or "not a ZIP file" where errno is 0
@testset "openResourceDB: -x that does not open" begin
    # errno left by the opener
    gd, ld = _i3_dbs()
    gd.halt_exit = false
    empty!(gd.halt_exited)
    gd.options.bootFrom = "/x/state.zip"
    log = Tuple{String, Int}[]
    r = nothing
    out = _i3_err(ld) do ld
        r = LK.openResourceDB(
            gd, ld, _I3_EXE, false, _i3_opener(log, Dict{String, Any}(); err=2)
        )
    end
    @test r === nothing                                 # DIVERGES (3): the seam returns where upstream never does
    @test log == [("/x/state.zip", _I3_RDONLY)]         # nothing else is tried
    @test endswith(
        out,
        "\n\tCould not open resource database \"/x/state.zip\": " * Libc.strerror(2) *
        "]\n"
    )
    @test gd.halt_exited == [134]

    # errno 0 at the end: "not a ZIP file"
    gd, ld = _i3_dbs()
    gd.halt_exit = false
    gd.options.bootFrom = "/x/state.zip"
    out = _i3_err(ld) do ld
        LK.openResourceDB(
            gd,
            ld,
            _I3_EXE,
            false,
            _i3_opener(Tuple{String, Int}[], Dict{String, Any}(); err=0)
        )
    end
    @test endswith(
        out, "\n\tCould not open resource database \"/x/state.zip\": not a ZIP file]\n"
    )

    # errno = 0 at the start: a stale errno of the caller is not reported when the opener leaves it alone
    gd, ld = _i3_dbs()
    gd.halt_exit = false
    gd.options.bootFrom = "/x/state.zip"
    out = _i3_err(ld) do ld
        Libc.errno(5)
        LK.openResourceDB(
            gd,
            ld,
            _I3_EXE,
            false,
            _i3_opener(Tuple{String, Int}[], Dict{String, Any}(); err=nothing)
        )
    end
    @test endswith(
        out, "\n\tCould not open resource database \"/x/state.zip\": not a ZIP file]\n"
    )
end

# pl-init.c:1370-1384: the length tests of the names built from the executable's directory and the home
@testset "openResourceDB: name lengths" begin
    pmax = 4096                                         # PATH_MAX
    gd, ld = _i3_dbs()
    gd.defaults_home = nothing
    gd.options.bootFrom = nothing
    # the directory of the executable: strlen(exedir)+strlen("/swipl.prc")+1 < PATH_MAX, so at most 4084 bytes
    for (len, tried) in ((4084, true), (4085, false))
        dir = "/" * "d"^(len - 1)
        exe = dir * "/prog"
        log = Tuple{String, Int}[]
        LK.openResourceDB(gd, ld, exe, false, _i3_opener(log, Dict{String, Any}()))
        @test length(log) == (tried ? 2 : 1)
        tried && @test log[2] == (dir * "/swipl.prc", _I3_RDONLY)
    end
    # tmp of PATH_MAX bytes or more: PrologPath fails, no second name (exedir 4087 + "/prog.prc" = 4096)
    exe = "/" * "d"^4086 * "/prog"
    log = Tuple{String, Int}[]
    LK.openResourceDB(gd, ld, exe, false, _i3_opener(log, Dict{String, Any}()))
    @test length(log) == 1
    # the same with a short directory and a long base name: the directory alone would pass the length test
    exe = "/d/" * "p"^4100
    log = Tuple{String, Int}[]
    LK.openResourceDB(gd, ld, exe, false, _i3_opener(log, Dict{String, Any}()))
    @test length(log) == 1

    # the home: strlen(home)+1+strlen("boot.prc") < PATH_MAX, so at most 4086 bytes; a longer one leaves errno = ENAMETOOLONG and answers NULL
    for (len, tried) in ((pmax - 10, true), (pmax - 9, false))
        gd.defaults_home = "/" * "h"^(len - 1)
        log = Tuple{String, Int}[]
        r = LK.openResourceDB(
            gd, ld, _I3_EXE, false, _i3_opener(log, Dict{String, Any}(); err=nothing)
        )
        e = Libc.errno()
        @test r === nothing
        @test length(log) == (tried ? 3 : 2)
        tried || @test e == 36                          # ENAMETOOLONG
        tried && @test log[3] == (gd.defaults_home * "/boot.prc", _I3_RDONLY)
    end
end

"An archive of one stored entry `a` with the bytes `AB` (the zip format), as `_l16_zip1` of test_leftrows16.jl."
function _i3_zip1()::Vector{UInt8}
    le(v, n) = UInt8[(v >> (8 * i)) & 0xff for i in 0:(n - 1)]
    loc = vcat(
        UInt8[0x50, 0x4b, 3, 4, 20, 0, 0, 0, 0, 0, 0, 0, 0xcf, 0x50, 0, 0, 0, 0],
        le(2, 4), le(2, 4), le(1, 2), UInt8[0, 0], UInt8[0x61], UInt8[0x41, 0x42]
    )
    cdir = vcat(
        UInt8[0x50, 0x4b, 1, 2, 20, 0, 20, 0, 0, 0, 0, 0, 0, 0, 0xcf, 0x50, 0, 0, 0, 0],
        le(2, 4), le(2, 4), le(1, 2), UInt8[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        le(0, 4), UInt8[0x61]
    )
    return vcat(
        loc, cdir, UInt8[0x50, 0x4b, 5, 6, 0, 0, 0, 0], le(1, 2), le(1, 2),
        le(length(cdir), 4), le(length(loc), 4), UInt8[0, 0]
    )
end

# DIVERGES (2): the 4-argument method opens with `zip_open_archive`: NULL for a name that cannot be opened or is no archive, a zipper for an archive
@testset "openResourceDB: the real opener" begin
    gd, ld = _i3_dbs()
    gd.defaults_home = _I3_HOME
    gd.options.bootFrom = nothing
    @test LK.openResourceDB(gd, ld, _I3_EXE, false) === nothing     # none of the three names exists
    @test LK.openResourceDB(gd, ld, _I3_EXE, true) === nothing

    mktempdir() do d
        exe = joinpath(d, "prog")
        write(joinpath(d, "prog.prc"), UInt8[1, 2, 3, 4])
        @test LK.openResourceDB(gd, ld, exe, false) === nothing     # a file that is no archive is passed over
        write(joinpath(d, "swipl.prc"), _i3_zip1())                # the next name is an archive
        z = LK.openResourceDB(gd, ld, exe, false)
        @test z isa LK.zipper
        if z !== nothing
            @test LK.zipper_file(z) == string(d, "/swipl.prc")
            LK.zip_close_archive(z)
        end
    end

    gd.halt_exit = false
    empty!(gd.halt_exited)
    gd.options.bootFrom = "/x/state.zip"
    r = :unset
    out = _i3_err(ld) do ld
        r = LK.openResourceDB(gd, ld, _I3_EXE, false)
    end
    @test r === nothing
    @test occursin("Could not open resource database \"/x/state.zip\": ", out)
    @test gd.halt_exited == [134]
end
