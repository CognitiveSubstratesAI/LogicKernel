# ORIGINAL: white-box rows of the pl-modul.c and pl-init.c functions LEFTROWS16 ported (cleanupModules with empty_module and
# unallocModuleSymbol; PL_set_resource_db_mem, findRelHome, getVarFromStream, loadStateOptions) on an unbooted database — no swipl-devel
# counterpart: swipl cannot be asked for a C call (the static helpers, the embedding API), so the rows call the Julia function directly.
# test/core_lang/test_leftrows16.jl — the expected values are written from src/pl-modul.c and src/pl-init.c at the pin 18168e62 (a
# comment per row names the line's logic), never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS16.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the module table and the atoms ride the term layer: src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
const _L16 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_l16s(x) = lk_sym(_L16, Symbol(x))

"A fresh engine without a boot: `(gd, ld)`."
function _l16_engine()
    gd = LK.setupProlog(_L16)
    ld = LK.PL_local_data{_L16}(gd)
    return gd, ld
end

@testset "unallocModuleSymbol and empty_module (pl-modul.c:298, :447): the source and typein modules go back to user" begin
    gd, ld = _l16_engine()
    user = LK.MODULE_user(gd)
    a = LK.lookupModule(gd, _l16s("lr16_a"))
    b = LK.lookupModule(gd, _l16s("lr16_b"))
    @test a.index != user.index && b.index != user.index && a.index != b.index

    # unallocModule(val2ptr(value)): LD->modules.source == m and typein == m become MODULE_user; another module is left alone
    ld.modules_source = a.index
    ld.modules_typein = b.index
    LK.unallocModuleSymbol(gd, ld, a)
    @test ld.modules_source == user.index           # source was a
    @test ld.modules_typein == b.index              # typein was b: not touched

    # the same for the typein module, through empty_module (the hook cleanupModules installs)
    ld.modules_source = b.index
    ld.modules_typein = a.index
    LK.empty_module(gd, ld, a)
    @test ld.modules_source == b.index
    @test ld.modules_typein == user.index

    # neither hook takes the module out of the table: that is destroyHTableWP's, upstream, and cleanupModules!'s here
    @test LK.isCurrentModule(gd.modules, _l16s("lr16_a")) === a
end

@testset "cleanupModules (pl-modul.c:461): the table is emptied and every module freed" begin
    gd, ld = _l16_engine()
    user = LK.MODULE_user(gd)
    a = LK.lookupModule(gd, _l16s("lr16_c"))
    @test length(gd.modules.modules) >= 3           # system, user and the new one
    @test !isempty(gd.modules.names)

    ld.modules_source = a.index
    ld.modules_typein = a.index
    LK.cleanupModules!(gd, ld)

    @test isempty(gd.modules.modules)               # GD->tables.modules = NULL: the table is destroyed
    @test isempty(gd.modules.names)
    @test LK.isCurrentModule(gd.modules, _l16s("lr16_c")) === nothing
    @test LK.isCurrentModule(gd.modules, _l16s("user")) === nothing
    @test ld.modules_source == user.index           # unallocModule(a) went on the way
    @test ld.modules_typein == user.index

    # `if ( (t=GD->tables.modules) )`: a second call has no table and does nothing
    LK.cleanupModules!(gd, ld)
    @test isempty(gd.modules.modules)
    @test ld.modules_source == user.index

    # `system` is a module of the table too: a source module that names it is reset as well
    gd2, ld2 = _l16_engine()
    user2 = LK.MODULE_user(gd2)
    ld2.modules_source = LK.MODULE_system(gd2).index
    ld2.modules_typein = user2.index
    LK.cleanupModules!(gd2, ld2)
    @test ld2.modules_source == user2.index
    @test isempty(gd2.modules.modules)
end

# ── pl-init.c: getVarFromStream, loadStateOptions, findRelHome, PL_set_resource_db_mem (NOT RUN: written from pl-init.c at swipl-devel 18168e62,
# getVarFromStream :1018-1053, loadStateOptions :1055-1066, findRelHome :546-576, PL_set_resource_db_mem :1687-1694) ──

"A read stream on the text `txt`."
function _l16_stream(txt::AbstractString)
    b = Vector{UInt8}(codeunits(txt))
    s = LK.Sopen_string(b, length(b), "r")
    @test s !== nothing
    return s
end

"Every `(name, value)` getVarFromStream answers on `txt`, up to and including the first `nothing`: the pairs and then that `nothing`."
function _l16_vars(txt::AbstractString)
    s = _l16_stream(txt)
    out = Any[]
    while true
        nv = LK.getVarFromStream(s)
        push!(out, nv)
        nv === nothing && return out
        length(out) > 20 && return out              # a loop that does not end must not hang the test
    end
end

@testset "getVarFromStream (pl-init.c:1018): NAME=VALUE lines of a stream" begin
    # `=` ends the name, a newline (or EOF) ends the value
    @test _l16_vars("a=b\n") == Any[("a", "b"), nothing]
    @test _l16_vars("a=b\nc=d\n") == Any[("a", "b"), ("c", "d"), nothing]
    # an empty value, an empty name (`addBuffer(name, EOS)` at once)
    @test _l16_vars("x=\n") == Any[("x", ""), nothing]
    @test _l16_vars("=v\n") == Any[("", "v"), nothing]
    # a newline in the name part: `discardBuffer(name); goto again` - the characters before it are dropped, not joined to the next name
    @test _l16_vars("\n\nk=v\n") == Any[("k", "v"), nothing]
    @test _l16_vars("junk\nk=v\n") == Any[("k", "v"), nothing]
    @test _l16_vars("ab\ncd=e\n") == Any[("cd", "e"), nothing]
    # the value part: EOF ends it as a newline does (`case EOF: case '\n'`)
    @test _l16_vars("k=v") == Any[("k", "v"), nothing]
    @test _l16_vars("k=") == Any[("k", ""), nothing]
    # EOF in the name part: false
    @test _l16_vars("abc") == Any[nothing]
    @test _l16_vars("") == Any[nothing]
    # a second `=` belongs to the value
    @test _l16_vars("k=a=b\n") == Any[("k", "a=b"), nothing]
    # a newline in the value part ends it: the next line is a new name
    @test _l16_vars("k=v\nx\ny=z\n") == Any[("k", "v"), ("y", "z"), nothing]
    # a stream at its end answers nothing again
    s = _l16_stream("")
    @test LK.getVarFromStream(s) === nothing
    @test LK.getVarFromStream(s) === nothing
end

@testset "loadStateOptions (pl-init.c:1055): set_pl_option per line, true when a line was read" begin
    gd = LK.PL_global_data{_L16}()
    ld = LK.PL_local_data{_L16}(gd)
    n0 = length(gd.options.goals)
    # `toplevel` is a string option, `nosignals` a Boolean ("true"/"false"), `goals` a list; `goal` is the HACK name of `goals`;
    # `unknown` is no option: set_pl_option answers false, loadStateOptions has read a line all the same
    @test LK.loadStateOptions(
        gd,
        ld,
        _l16_stream("toplevel=mytop\nnosignals=true\ngoals=g1\ngoal=g2\nunknown=zz\n")
    ) === true
    @test gd.options.topLevel == "mytop"
    @test gd.options.nosignals === true
    @test gd.options.goals == vcat(gd.options.goals[1:n0], ["g1", "g2"])
    @test length(gd.options.goals) == n0 + 2
    @test LK.loadStateOptions(
        gd, ld, _l16_stream("nosignals=false\nstack_limit=12345\n")
    ) === true
    @test gd.options.nosignals === false
    @test gd.options.stackLimit == 12345
    # an option that does not parse is not set, and the line counts
    @test LK.loadStateOptions(gd, ld, _l16_stream("stack_limit=abc\n")) === true
    @test gd.options.stackLimit == 12345
    # only unknown names: still true
    @test LK.loadStateOptions(gd, ld, _l16_stream("zzz=1\n")) === true
    # no line with a name: false (`rc` stays false)
    @test LK.loadStateOptions(gd, ld, _l16_stream("")) === false
    @test LK.loadStateOptions(gd, ld, _l16_stream("\n\n")) === false
    @test LK.loadStateOptions(gd, ld, _l16_stream("abc")) === false
    @test gd.options.topLevel == "mytop"            # nothing changed by the false ones
    @test length(gd.options.goals) == n0 + 2
end

@testset "findRelHome (pl-init.c:546): absoluteFile(dirName(symbols) + \"/\" + PLRELHOME)" begin
    gd = LK.PL_global_data{_L16}()
    ld = LK.PL_local_data{_L16}(gd)
    @test LK.findRelHome(ld, nothing, "..") === nothing      # `if ( symbols )` else NULL
    mktempdir() do root
        exe = root * "/bin/swipl"                            # DirName = root/bin
        @test LK.findRelHome(ld, exe, "..") == root          # root/bin/.. : `..` removed by the canonical form
        @test LK.findRelHome(ld, exe, "../lib/swipl") == root * "/lib/swipl"
        @test LK.findRelHome(ld, exe, "lib") == root * "/bin/lib"
        @test LK.findRelHome(ld, exe, "../..") == dirname(root)
    end
    # the name does not have to exist
    @test LK.findRelHome(ld, "/opt/x/bin/swipl", "../home") == "/opt/x/home"

    msg(f) = fatal_text(f, ld)
    # strlen(bindir)+strlen(PLRELHOME)+2 > sizeof(bindir) (PATH_MAX): fatalError("Executable path name too long"); bindir = "/" * x^k has k+1 bytes
    fits(k, m) = LK.findRelHome(ld, "/" * "x"^k * "/swipl", "y"^m)
    m = 20
    k = LK.PATH_MAX - m - 3                                  # (k+1) + m + 2 == PATH_MAX: fits
    @test fits(k, m) == "/" * "x"^k * "/" * "y"^m
    @test msg(() -> fits(k + 1, m)) == "Executable path name too long"       # PATH_MAX + 1
    @test msg(() -> fits(LK.PATH_MAX - 10, m)) ==
        "Executable path name too long"
    @test msg(() -> LK.findRelHome(ld, "/a/b", "y"^LK.PATH_MAX)) ==
        "Executable path name too long"
end

# the bytes of an archive with one stored entry ("a" holding "AB"): a local header, the central directory and the end record (no CRC: opening reads the
# directory only; the entry is not read back here)
function _l16_zip1()::Vector{UInt8}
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

# S13AT: PL_set_resource_db_mem (pl-init.c:1687-1694) sets `GD->resources.DB` to `zip_open_archive_mem(data, size, RC_RDONLY)` and answers whether it is non-NULL
@testset "PL_set_resource_db_mem (pl-init.c:1687): the archive in memory becomes the resource database" begin
    gd = LK.PL_global_data{_L16}()
    ld = LK.PL_local_data{_L16}(gd)
    @test gd.resources_DB === nothing
    # bytes that are no archive: false, and the database stays NULL
    @test LK.PL_set_resource_db_mem(ld, UInt8[1, 2, 3], 3) == false
    @test gd.resources_DB === nothing
    @test LK.PL_set_resource_db_mem(ld, UInt8[], 0) == false
    @test gd.resources_DB === nothing
    # a good archive: true, the database is a memory zipper with a reader
    bytes = _l16_zip1()
    @test LK.PL_set_resource_db_mem(ld, bytes, length(bytes)) == true
    z = gd.resources_DB
    @test z isa LK.zipper
    @test z.input_type == LK.ZIP_MEMORY
    @test z.reader !== nothing
    @test z.writer === nothing
    # only the first `size` bytes are the archive: the same bytes with a tail are an archive too, a cut one (the end record lost) is not, and the failed call
    # sets the database back to NULL (the field is assigned the open's answer)
    @test LK.PL_set_resource_db_mem(ld, vcat(bytes, UInt8[0, 0, 0]), length(bytes)) == true
    @test gd.resources_DB isa LK.zipper
    @test LK.PL_set_resource_db_mem(ld, bytes, length(bytes) - 22) == false
    @test gd.resources_DB === nothing
end

# S13AU: replace_extension and openResourceDB (pl-init.c:1323-1339, :1351-1394). Both are static C functions swipl cannot be asked: the expected values are written from the C.
@testset "replace_extension (pl-init.c:1323): the text after the last dot of the last component, else .ext appended" begin
    @test LK.replace_extension("/a/b/swipl", "prc") == "/a/b/swipl.prc"       # no dot: appended
    @test LK.replace_extension("/a/b.c/swipl", "prc") == "/a/b.c/swipl.prc"   # the dot is before a slash: the scan stops at the slash
    @test LK.replace_extension("swipl.exe", "prc") == "swipl.prc"             # replaced
    @test LK.replace_extension("/a/swipl.", "prc") == "/a/swipl.prc"          # a trailing dot: the extension is empty
    @test LK.replace_extension("a.b.c", "prc") == "a.b.prc"                   # the last dot
    @test LK.replace_extension("", "prc") == ".prc"                           # s == path: the loop does not run
    @test LK.replace_extension(".bashrc", "prc") == ".prc"                    # a dot at the first byte is a dot
    @test LK.replace_extension("/swipl", "prc") == "/swipl.prc"               # s reaches the slash at byte 1
    @test LK.replace_extension("/a/b/swipl.x", "") == "/a/b/swipl."           # strcpy(s, "")
end

@testset "openResourceDB (pl-init.c:1351): -x file, <exe>.prc, swipl.prc beside the executable, <home>/boot.prc" begin
    gd, ld = _l16_engine()
    bytes = _l16_zip1()
    mktempdir() do d
        bin = joinpath(d, "bin")
        home = joinpath(d, "home")
        mkpath(bin)
        mkpath(home)
        exe = joinpath(bin, "foo.exe")
        gd.halt_exit = false                                              # the fatal error records its status instead of ending the process
        empty!(gd.halt_exited)
        garbage = joinpath(d, "garbage.prc")
        write(garbage, UInt8[1, 2, 3, 4])
        opened = []                                                       # the zippers to close at the end
        function find(; hb=false)
            z = LK.openResourceDB(gd, ld, exe, hb)
            z === nothing || push!(opened, z)
            return z
        end
        # nothing anywhere: NULL (no home either)
        gd.defaults_home = nothing
        @test find() === nothing
        # a home without boot.prc: zip_open_archive's NULL is the answer
        gd.defaults_home = home
        @test find() === nothing
        # <home>/boot.prc
        write(joinpath(home, "boot.prc"), bytes)
        z = find()
        @test z isa LK.zipper
        @test LK.zipper_file(z) == string(home, "/boot.prc")
        # swipl.prc in the directory of the executable comes before the home; a file that is no archive is passed over
        write(joinpath(bin, "swipl.prc"), UInt8[9, 9, 9])
        @test LK.zipper_file(find()) == string(home, "/boot.prc")
        write(joinpath(bin, "swipl.prc"), bytes)
        @test LK.zipper_file(find()) == string(bin, "/swipl.prc")
        # <exe with its extension replaced by prc> comes before both
        write(joinpath(bin, "foo.prc"), bytes)
        @test LK.zipper_file(find()) == string(bin, "/foo.prc")
        # -x file: first of all, and an error when it is no archive (pl-init.c:1358-1362: fatalError)
        gd.options.bootFrom = joinpath(d, "x.prc")
        write(gd.options.bootFrom, bytes)
        @test LK.zipper_file(find()) == joinpath(d, "x.prc")
        gd.options.bootFrom = garbage
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        s = LK.Sopenmem(bufp, sizep, "w")
        old_err = ld.IO_streams[LK.SNO_USER_ERROR + 1]
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
        ld.S__iob[LK.SNO_USER_ERROR + 1] = s
        r = try
            find()
        finally
            ld.IO_streams[LK.SNO_USER_ERROR + 1] = old_err
            ld.S__iob[LK.SNO_USER_ERROR + 1] = old_err
        end
        LK.Sclose(s)
        out = String(bufp[][1:sizep[]])
        @test r === nothing                                               # the seam returns where upstream has ended the process
        @test gd.halt_exited == [134]
        @test occursin("Could not open resource database", out)
        @test occursin(garbage, out)
        @test occursin("not a ZIP file", out)
        # a `#!` script ignores -x (`!is_hash_bang && GD->options.bootFrom`)
        @test LK.zipper_file(find(hb=true)) == string(bin, "/foo.prc")
        gd.options.bootFrom = nothing
        for z in opened
            LK.zip_close_archive(z)
        end
    end
end
