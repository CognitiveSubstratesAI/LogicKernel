# ORIGINAL: unit tests of the driver part of src/swipl-ld.jl (LD1: the state, the argument lists, the option parser, the defaults, the Prolog query, the compile and link command lines, the saved state, createOutput and main); not term-generic (no term type is built), like test/files/test_swipl_ld.jl. Expected values: the output of the real `swipl-ld` 10.1.20 (evidence/LD1/probe_01..33_*.txt) with its PLBASE replaced by the fake Prolog's, and, where swipl-ld has no query, the C text of src/swipl-ld.c at 18168e629eab, each with the function it follows.
# test/core_lang/test_ld1.jl — UNTESTED when written (LD2 writer, edit-only: no Julia run).
using Test, LogicKernel
const LK = LogicKernel

# The fake Prolog: a shell script that prints what `swipl --dump-runtime-variables` prints (PLBASE, PLARCH, PLSOEXT, PLLIBDIR, PLLIB, PLTHREADS).
const LD1_DIR = mktempdir()
const LD1_WORK = mktempdir()                  # the working directory of the runs: empty, so that `remove(a.o)` finds nothing
const LD1_B = "/opt/pl"
const LD1_L = "$LD1_B/lib/x86_64-linux"
const LD1_PL = joinpath(LD1_DIR, "fakepl.sh")
write(
    LD1_PL,
    "printf 'PLBASE=\"$LD1_B\";\\nPLARCH=\"x86_64-linux\";\\nPLSOEXT=\"so\";\\nPLLIBDIR=\"$LD1_L\";\\nPLLIB=\"-lswipl\";\\nPLTHREADS=\"yes\";\\n'\n"
)
const LD1_PLCMD = "sh $LD1_PL"
const LD1_PID = Libc.getpid()
# the mode createOutput gives the file: 0777 without the process's umask (read when the expected text is built)
function ld1_mode()
    m = LK._umask(0o777)
    LK._umask(m)

    return string(0o777 & ~Int(m); base=8, pad=3)
end

# the verbose lines of getPrologOptions on the fake Prolog's answer
const LD1_HEAD =
    "\teval `$LD1_PLCMD --dump-runtime-variables`\n" *
    "\t\tPLBASE=\"$LD1_B\"\n\t\tPLARCH=\"x86_64-linux\"\n\t\tPLSOEXT=\"so\"\n" *
    "\t\tPLLIBDIR=\"$LD1_L\"\n\t\tPLLIB=\"-lswipl\"\n\t\tPLTHREADS=\"yes\"\n"
# one compile line of compileFile
ld1_cc(opts, obj, src; comp="/usr/bin/cc", pre="-c ", shared=false, inc="") =
    "\t$comp $pre$opts-D_REENTRANT -D_SWIPL_HOME=$LD1_B -D__SWI_PROLOG__ " *
    (shared ? "" : "-D__SWI_EMBEDDED__ ") * "-I$LD1_B/include $(inc)-o $obj $src\n"
# the saved-state lines of createSavedState and createOutput
ld1_state(goal, top, init, cls, files, out) =
    "\t$LD1_PLCMD -f none -F $(goal[1]) -g true -t \"consult($files),qsave_program('pltmp-$LD1_PID',[goal=$(goal[2]),toplevel=$top,init_file=$init$cls])\"\n" *
    "\tcat pltmp-$LD1_PID >> $out\n\tchmod $(ld1_mode()) $out\n"

# the caller's keywords replace the defaults (a NamedTuple merge: the right-hand side wins, no repeated keyword)
ld1_state_new(; kw...) =
    LK.PlldState(; merge((io=IOBuffer(), plld="swipl-ld"), NamedTuple(kw))...)
ld1_text(st) = String(take!(st.io))
# the exit code of a `PlldExit` thrown by f(); `nothing` when f() returns
function ld1_exit(f)
    try
        f()
    catch e
        e isa LK.PlldExit || rethrow()
        return e.code
    end

    return nothing
end
# one run of plld_main in an empty directory: (exit code, the text written to the stream)
function ld1_run(args...; cfg=LK.PlldConfig())
    st = ld1_state_new(; cfg=cfg)
    code = cd(LD1_WORK) do
        LK.plld_main(st, String["swipl-ld", args...])
    end

    return code, ld1_text(st)
end
ld1_fv = ("-f", "-v", "-pl", LD1_PLCMD)

@testset "LD1 PlldState: swipl-ld.c's initial values" begin
    st = LK.PlldState(LK.PlldConfig(), IOBuffer())
    @test st.nostate === true                       # static int nostate = true
    @test st.verbose == 1                           # static int verbose = true
    @test st.fake == 0 && st.nolink == 0
    @test st.soext == "so"                          # static char *soext = SO_EXT
    @test st.pllibs == ""                           # static char *pllibs = ""
    @test st.pl === nothing && st.cc === nothing && st.plbase === nothing &&
        st.out === nothing
    @test isempty(st.ofiles) && isempty(st.libs) && isempty(st.tmpfiles) &&
        isempty(st.plfiles)
    @test st.opt_o === false && st.opt_E === false && st.shared === false &&
        st.embed_shared === false
    @test st.build_defaults === false && st.show_version === false &&
        st.nolibswipl === false
    @test !st.plgoal_specified && !st.pltoplevel_specified && !st.plinitfile_specified &&
        !st.plsysinit_specified
    st.cfiles = ["a.c"]                             # two states do not share their lists
    @test isempty(LK.PlldState(LK.PlldConfig(), IOBuffer()).cfiles)
    @test LK.PlldState(; cfg=LK.PlldConfig(so_ext="dll"), io=IOBuffer()).soext == "dll"
    @test LK.PlldState(LK.PlldConfig(so_ext="dll"), IOBuffer()).soext == "dll"
    cfg = LK.PlldConfig()
    @test cfg.prog_cc == "/usr/bin/cc" && cfg.prog_cxx == "/usr/bin/c++" &&
        cfg.so_ext == "so"
    @test cfg.so_pic == "-fPIC" && cfg.so_PIC === nothing && cfg.plbase === nothing &&
        cfg.o_plmt
end

@testset "LD1 removeTempFiles(state)" begin
    f1 = joinpath(LD1_DIR, "t1")
    f2 = joinpath(LD1_DIR, "t2")
    write(f1, "x")
    write(f2, "y")
    st = ld1_state_new(; tmpfiles=[f1, joinpath(LD1_DIR, "absent"), f2])
    LK.removeTempFiles(st)
    @test ld1_text(st) == "\trm $f1\n\trm $f2\n"       # the state's verbose and stream
    @test !isfile(f1) && !isfile(f2)
    write(f1, "x")
    st = ld1_state_new(; tmpfiles=[f1], verbose=0)
    LK.removeTempFiles(st)
    @test ld1_text(st) == "" && !isfile(f1)             # silent without verbose, the file is removed
end

@testset "LD1 error, caught_signal" begin
    st = ld1_state_new()
    @test LK.plld_error(st, false, "warning", "x y") === nothing
    @test ld1_text(st) == "swipl-ld: warning: x y\n"
    LK.plld_error(st, false, "", "info")                # PLLD_ERRMSG_INFO: no severity
    @test ld1_text(st) == "swipl-ld: info\n"
    LK.plld_error(st, false, nothing, "none")
    @test ld1_text(st) == "swipl-ld: none\n"
    st.plld = nothing
    LK.plld_error(st, false, "error", "m")              # printf("%s", NULL)
    @test ld1_text(st) == "(null): error: m\n"
    st.plld = "swipl-ld"
    f = joinpath(LD1_DIR, "e1")
    write(f, "x")
    push!(st.tmpfiles, f)
    @test ld1_exit(() -> LK.plld_error(st, true, "error", "boom")) == 1
    @test ld1_text(st) == "swipl-ld: error: boom\n\trm $f\n"   # the message, then removeTempFiles
    @test !isfile(f)
    @test ld1_exit(() -> LK.caught_signal(st, 2)) == 1
    @test ld1_text(st) == "swipl-ld: error: caught signnal\n"   # upstream's spelling
    @test LK.PlldExit(3).code == 3
end

@testset "LD1 xmalloc, xrealloc, strdup, strndup" begin
    st = ld1_state_new()
    @test LK.plld_xmalloc(st, 0) === nothing
    @test length(LK.plld_xmalloc(st, 5)) == 5
    @test ld1_exit(() -> LK.plld_xmalloc(st, typemax(Int))) == 1
    @test ld1_text(st) == "swipl-ld: error: Could not allocate $(typemax(Int)) bytes\n"
    @test ld1_exit(() -> LK.plld_xrealloc(st, nothing, typemax(Int))) == 1
    @test ld1_text(st) == "swipl-ld: error: Could nnot allocate $(typemax(Int)) bytes\n"   # upstream's spelling
    @test LK.plld_xrealloc(st, nothing, 0) === nothing
    @test LK.plld_xrealloc(st, UInt8[1, 2], 0) === nothing
    @test length(LK.plld_xrealloc(st, nothing, 4)) == 4
    v = LK.plld_xrealloc(st, UInt8[1, 2, 3], 5)
    @test length(v) == 5 && v[1:3] == UInt8[1, 2, 3]    # the contents are kept
    @test LK.plld_xrealloc(st, UInt8[1, 2, 3], 2) == UInt8[1, 2]
    @test LK.plld_strdup("abc") == "abc"
    @test LK.plld_strndup("abcdef", 3) == "abc"
    @test LK.plld_strndup("abc", 0) == ""
    @test LK.plld_strndup(SubString("xxabcdef", 3), 4) == "abcd"
    @test LK.plld_strndup("é", 2) == "é"                # bytes, not characters
end

@testset "LD1 argument lists" begin
    l = String[]
    @test LK.appendArgList(l, "a") === nothing
    LK.appendArgList(l, "")                             # an empty argument is not appended
    LK.appendArgList(l, "b")
    @test l == ["a", "b"]
    LK.prependArgList(l, "z")
    LK.prependArgList(l, "")                            # but it is prepended
    @test l == ["", "z", "a", "b"]
    @test LK.copyArgList(l) == l
    c = LK.copyArgList(l)
    push!(c, "q")
    @test length(l) == 4                                # a copy of its own
    @test LK.freeArgList(c) === nothing

    to = String[]
    LK.concatArgList(to, "-I", ["a", "b c", ""])
    @test to == ["\x01-Ia", "\x01-I\"b c\"", "\x01-I"]  # the unquoted marker; a blank gets quotes
    to = String[]
    LK.concatArgList(to, "", ["x y"])
    @test to == ["\x01\"x y\""]
    to = String[]
    LK.concatArgList(to, "-L", [repeat("a", 2000)])     # snprintf(buf+1, sizeof buf-1): 1022 bytes after the marker
    @test ncodeunits(to[1]) == 1023 && startswith(to[1], "\x01-Laaa")
    for (n, total) in ((1019, 1022), (1020, 1023), (1021, 1023))   # the text "-L" + n bytes: 1022 bytes are kept, a 1023-byte text is cut
        to = String[]
        LK.concatArgList(to, "-L", [repeat("a", n)])
        @test ncodeunits(to[1]) == total
    end
    to = String[]
    LK.concatArgList(to, "", String[])
    @test isempty(to)

    @test LK.breakargs("a b  c") == ["a", "b", "c"]
    @test LK.breakargs("  x \t y\n") == ["x", "y"]
    @test LK.breakargs("") == String[]
    @test LK.breakargs("   ") == String[]
    @test LK.breakargs("\"a b\" c") == ["a b", "c"]     # Windows-95 quoted arguments
    @test LK.breakargs("\"\"") == [""]                  # an empty quoted argument is kept
    @test LK.breakargs("\"abc") == ["\"abc"]            # no closing quote: an ordinary argument
    @test LK.breakargs("a\"b c\"") == ["a\"b", "c\""]   # a quote not at the start is nothing special
    @test LK.breakargs("\"a\"\"b\"") == ["a", "b"]
    @test LK.breakargs("-lm\t-ldl") == ["-lm", "-ldl"]

    a = String[]
    LK.appendOptions(a, ",-a,-b")                       # the first byte is the separator
    @test a == ["-a", "-b"]
    LK.appendOptions(a, ":-c::-d:")
    @test a == ["-a", "-b", "-c", "-d"]                 # empty pieces are dropped
    LK.appendOptions(a, ",")
    LK.appendOptions(a, "")
    @test length(a) == 4
    a = String[]
    LK.appendOptions(a, ",-Wl,-z")                      # only the first byte separates
    @test a == ["-Wl", "-z"]

    e = ["-a"]
    LK.ensureOption(e, "-a")
    LK.ensureOption(e, "-b")
    LK.ensureOption(e, "-b")
    LK.ensureOption(e, "")                              # an empty option goes through appendArgList
    @test e == ["-a", "-b"]
end

@testset "LD1 dispatchFile" begin
    st = ld1_state_new()
    for (f, list) in (
        ("a.o", :ofiles), ("a.a", :libs), ("a.c", :cfiles), ("a.cpp", :cppfiles),
        ("a.cxx", :cppfiles), ("a.cc", :cppfiles), ("a.C", :cppfiles), ("lib.so", :libs)
    )
        @test LK.dispatchFile(st, f) === true
        @test last(getfield(st, list)) == f
    end
    @test st.nostate && ld1_text(st) == ""              # C and object files leave the state setting alone
    @test !LK.dispatchFile(st, "a.h")                   # an unknown extension
    @test !LK.dispatchFile(st, "noext")
    @test !LK.dispatchFile(st, "-lm")
    @test !LK.dispatchFile(st, "dir.d/x")
    @test !LK.dispatchFile(st, "a.c.bak")
    @test !LK.dispatchFile(st, "a.O")                   # the extension is case sensitive
    @test st.libs == ["a.a", "lib.so"] && st.ofiles == ["a.o"]
    st.soext = nothing
    @test !LK.dispatchFile(st, "lib2.so")               # without a shared-object extension
    st.soext = "dll"
    @test LK.dispatchFile(st, "x.dll") && last(st.libs) == "x.dll"
    @test !LK.dispatchFile(st, "y.so")
    st = ld1_state_new(; cfg=LK.PlldConfig(ext_obj="obj"))
    @test LK.dispatchFile(st, "a.obj") && st.ofiles == ["a.obj"]
    @test !LK.dispatchFile(st, "a.o")

    st = ld1_state_new()                                # a Prolog or Quick Load File asks for a state
    @test LK.dispatchFile(st, "x.pl")
    @test ld1_text(st) == "swipl-ld: warning: -nostate ignored\n"
    @test st.nostate === false && st.plfiles == ["x.pl"]
    @test LK.dispatchFile(st, "y.qlf")
    @test ld1_text(st) == "" && st.qlfiles == ["y.qlf"]  # asked once only
    st = ld1_state_new()                                # a Quick Load File alone asks for it too
    @test LK.dispatchFile(st, "y.qlf")
    @test ld1_text(st) == "swipl-ld: warning: -nostate ignored\n" && st.nostate === false &&
        st.qlfiles == ["y.qlf"]
    st = ld1_state_new(; nostate=false)
    @test LK.dispatchFile(st, "y.qlf")
    @test ld1_text(st) == "" && st.nostate === false
end

@testset "LD1 usage" begin
    st = ld1_state_new()
    @test ld1_exit(() -> LK.plld_usage(st)) == 1
    t = ld1_text(st)
    @test ncodeunits(t) == 2263 && count(==('\n'), t) == 53        # the text of the real swipl-ld -help
    @test startswith(
        t,
        "SWI-Prolog linker utility\nswipl-ld comes with ABSOLUTELY NO WARRANTY. This is free software,\n" *
        "and you are welcome to redistribute it under certain conditions.\n" *
        "Please visit http://www.swi-prolog.org for details.\n\n" *
        "usage: swipl-ld -help\n       swipl-ld [options] inputfile ...\n" *
        "       swipl-ld -shared -o out inputfile ...\n\noptions:\n       -o out           define output file\n"
    )
    @test endswith(
        t,
        "       -Llibdir         Library directory (C/C++ link)\n       -llib            library (C/C++)\n"
    )
    @test occursin("       -F base          Load\tswi(base.rc)\n", t)
    @test occursin("       -class class     {runtime,kernel,development}\n", t)
    st.plld = nothing
    @test ld1_exit(() -> LK.plld_usage(st)) == 1
    @test occursin(
        "usage: (null) -help\n       (null) [options] inputfile ...\n", ld1_text(st)
    )
end

@testset "LD1 parseOptions" begin
    parsed(args...; kw...) =
        (st=ld1_state_new(; kw...); LK.parseOptions(st, String[args...]); st)

    st = parsed("-v", "-v", "-f", "-f", "-f")
    @test st.verbose == 3 && st.fake == 3               # verbose++, fake++
    st = parsed("-c")
    @test st.nolink == 1 && isempty(st.coptions)
    st = parsed("-S")
    @test st.nolink == 1 && st.coptions == ["-S"] && st.cppoptions == ["-S"] && !st.opt_E
    st = parsed("-E")
    @test st.nolink == 1 && st.opt_E && st.coptions == ["-E"] && st.cppoptions == ["-E"]
    st = parsed("--version")
    @test st.show_version && st.coptions == ["--version"] &&
        st.cppoptions == ["--version"] && st.nolink == 0
    st = parsed("-g")
    @test st.coptions == ["-g"] && st.cppoptions == ["-g"] && st.ldoptions == ["-g"]
    st = parsed("-g3", "-pg", "-pg2", "-O2", "-Os", "-Wall", "-W")
    @test st.coptions == ["-g3", "-pg", "-pg2", "-O2", "-Os", "-Wall", "-W"]
    @test st.cppoptions == st.coptions && isempty(st.ldoptions)
    st = parsed("-Wl,-x", "-Wl,-z,now")
    @test st.ldoptions == ["-Wl,-x", "-Wl,-z,now"] && isempty(st.coptions) &&
        isempty(st.cppoptions)
    st = parsed("-gdwarf-4")                            # no `-` before gdwarf in the C: an unknown option (pinned: probe_30)
    @test isempty(st.coptions) &&
        ld1_text(st) == "swipl-ld: warning: Unknown option: -gdwarf-4\n"
    st = parsed("-zzz")
    @test ld1_text(st) == "swipl-ld: warning: Unknown option: -zzz\n"
    st = parsed("-build-defaults", "-nolibswipl")
    @test st.build_defaults && st.nolibswipl && st.nostate
    st = parsed("-state")
    @test st.nostate === false
    st = parsed("-state", "-nostate")
    @test st.nostate === true && ld1_text(st) == ""
    st = parsed("-shared")
    @test st.shared && st.nostate && st.coptions == ["-fPIC"] &&
        st.cppoptions == ["-fPIC"] && ld1_text(st) == ""
    st = parsed("-state", "-shared")
    @test st.nostate === true && ld1_text(st) == "swipl-ld: warning: -state ignored\n"
    st = parsed("-SHARED")                              # SO_PIC undefined: SO_pic
    @test st.shared && st.coptions == ["-fPIC"]
    st = parsed("-state", "-SHARED")
    @test st.nostate === true && ld1_text(st) == "swipl-ld: warning: -state ignored\n"
    st = parsed("-SHARED"; cfg=LK.PlldConfig(so_PIC="-fBIG"))
    @test st.coptions == ["-fBIG"] && st.cppoptions == ["-fBIG"]
    st = parsed("-SHARED"; cfg=LK.PlldConfig(so_PIC=nothing, so_pic=nothing))
    @test st.shared && isempty(st.coptions)
    st = parsed("-shared"; cfg=LK.PlldConfig(so_pic=nothing))
    @test st.shared && isempty(st.coptions)
    st = parsed("-fpic")
    @test st.coptions == ["-fPIC"] && st.cppoptions == ["-fPIC"]
    st = parsed("-fpic"; cfg=LK.PlldConfig(so_pic="-fsmall"))
    @test st.coptions == ["-fsmall"]
    st = parsed("-fPIC")                                # SO_PIC undefined: nothing
    @test isempty(st.coptions)
    st = parsed("-fPIC"; cfg=LK.PlldConfig(so_PIC="-fBIG"))
    @test st.coptions == ["-fBIG"] && st.cppoptions == ["-fBIG"]
    for o in ("-embed-shared", "-dll")
        st = parsed(o)
        @test st.embed_shared && !st.shared && st.coptions == ["-fPIC"] &&
            st.cppoptions == ["-fPIC"]
    end
    st = parsed("-o", "my out", "x.c")
    @test st.out == "my out" && st.opt_o && st.cfiles == ["x.c"]   # the value is not taken for a file
    st = parsed("-goal", "g", "-toplevel", "t", "-initfile", "i", "-F", "s")
    @test (st.plgoal, st.pltoplevel, st.plinitfile, st.plsysinit) == ("g", "t", "i", "s")
    @test st.plgoal_specified && st.pltoplevel_specified && st.plinitfile_specified &&
        st.plsysinit_specified
    st = parsed()
    @test !st.plgoal_specified && st.plgoal === nothing && st.plclass === nothing
    for c in ("runtime", "kernel", "development")
        @test parsed("-class", c).plclass == c
    end
    st = parsed("-pl", "mypl", "-cc", "mycc", "-c++", "mycxx", "-ld", "myld")
    @test (st.pl, st.cc, st.cxx, st.ld) == ("mypl", "mycc", "mycxx", "myld")
    st = parsed("-cc-options,-Wextra,-pipe", "-ld-options:-a:-b", "-pl-options,-q")
    @test st.coptions == ["-Wextra", "-pipe"] && st.cppoptions == ["-Wextra", "-pipe"]
    @test st.ldoptions == ["-a", "-b"] && st.ploptions == ["-q"]
    st = parsed("-cc-options", "-ld-options", "-pl-options")   # an empty remainder: nothing is appended
    @test isempty(st.coptions) && isempty(st.ldoptions) && isempty(st.ploptions)
    st = parsed(
        "-Iinc", "-I", "-Imy dir", "-DFOO", "-DX='a b'", "-UBAR", "-L/x", "-L", "-L/y"
    )
    @test st.includedirs == ["inc", "my dir"]           # an empty directory is dropped by appendArgList
    @test st.coptions == ["-DFOO", "-DX='a b'", "-UBAR"] && st.cppoptions == st.coptions
    @test st.libdirs == ["/x", "/y"]
    st = parsed(
        "-lm", "-lccmalloc", "-lz", "x.a", "y.so", "z.o", "a.c", "b.cpp", "c.pl", "d.qlf"
    )
    @test st.libs == ["-lm", "-lz", "x.a", "y.so"] && st.lastlibs == ["-lccmalloc"]
    @test st.ofiles == ["z.o"] && st.cfiles == ["a.c"] && st.cppfiles == ["b.cpp"]
    @test st.plfiles == ["c.pl"] && st.qlfiles == ["d.qlf"] && st.nostate === false
    st = parsed("-g", "-Wl,-x", "-I.", "-fPIC", "-o", "a.out")      # options after each other
    @test st.coptions == ["-g"] && st.ldoptions == ["-g", "-Wl,-x"] && st.out == "a.out"

    # an option that takes a value and has none, an unknown class, -help
    for o in (
        "-o", "-goal", "-toplevel", "-initfile", "-F", "-class", "-pl", "-cc", "-c++", "-ld"
    )
        st = ld1_state_new()
        @test ld1_exit(() -> LK.parseOptions(st, ["-v", o])) == 1
        @test startswith(ld1_text(st), "SWI-Prolog linker utility\n")
    end
    st = ld1_state_new()
    @test ld1_exit(() -> LK.parseOptions(st, ["-class", "bad"])) == 1
    @test startswith(ld1_text(st), "SWI-Prolog linker utility\n")
    for o in ("-help", "--help")
        st = ld1_state_new()
        @test ld1_exit(() -> LK.parseOptions(st, [o])) == 1
        @test startswith(ld1_text(st), "SWI-Prolog linker utility\n")
    end
    st = ld1_state_new()
    LK.addOptionString(st, "-lm \"-Ld ir\" -DX")        # the same parser on a text
    @test st.libs == ["-lm"] && st.libdirs == ["d ir"] && st.coptions == ["-DX"]
end

@testset "LD1 defaultProgram, defaultPath, tmpPath, setLibDir" begin
    @test LK.defaultProgram(nothing, "cc") == "cc"
    @test LK.defaultProgram("mine", "cc") == "mine"
    @test LK.defaultPath("/p", "/q") == "/p"
    @test LK.defaultPath(nothing, "/a/b") == "/a/b"
    @test LK.defaultPath(nothing, "/a/b///") == "/a/b"  # terminating slashes go, one is kept
    @test LK.defaultPath(nothing, "/") == "/"
    @test LK.defaultPath(nothing, "///") == "/"
    @test LK.defaultPath(nothing, "x") == "x"
    @test LK.defaultPath(nothing, "") == ""
    @test LK.tmpPath(nothing, "ctmp-") == "ctmp-$LD1_PID"
    @test LK.tmpPath("mine", "ctmp-") == "mine"

    st = ld1_state_new()
    LK.setLibDir(st, "/l/lib")
    @test st.pllibdir == "/l/lib" && st.libdirs == ["/l/lib"] &&
        st.ldoptions == ["-Wl,-rpath=/l/lib"]
end

@testset "LD1 fillDefaultOptions" begin
    st = ld1_state_new(; plbase="/b", plarch="a")
    @test LK.fillDefaultOptions(st) === nothing
    @test st.cc == "/usr/bin/cc" && st.cxx == "/usr/bin/c++" && st.ld == "/usr/bin/cc"
    @test st.ctmp == "ctmp-$LD1_PID" && st.pltmp == "pltmp-$LD1_PID" && st.out == "a.out"
    @test (st.plgoal, st.pltoplevel, st.plinitfile, st.plsysinit) ==
        ("version", "prolog", "none", "none")
    @test st.libdirs == ["/b/lib/a"] && st.includedirs == ["/b/include"]
    @test st.coptions == ["-D_SWIPL_HOME=/b"] && st.cppoptions == ["-D_SWIPL_HOME=/b"]
    LK.fillDefaultOptions(st)
    @test st.coptions == ["-D_SWIPL_HOME=/b"]           # ensureOption: not twice
    @test length(st.includedirs) == 2                   # prependArgList: again

    st = ld1_state_new(; plbase="/b", plarch="a", libdirs=["u"], includedirs=["v"])
    LK.fillDefaultOptions(st)
    @test st.libdirs == ["/b/lib/a", "u"] && st.includedirs == ["/b/include", "v"]   # in front of the user's
    st = ld1_state_new(;
        plbase="/b", plarch="a", cc="gcc", out="o", ctmp="c1", pltmp="p1", plgoal="g"
    )
    LK.fillDefaultOptions(st)
    @test st.cc == "gcc" && st.cxx == "g++" && st.ld == "/usr/bin/cc"   # a C compiler named gcc: g++
    @test st.out == "o" && st.ctmp == "c1" && st.pltmp == "p1" && st.plgoal == "g"
    st = ld1_state_new(; plbase="/b", plarch="a", cc="gcc", cppfiles=["a.cc"], ld="myld")
    LK.fillDefaultOptions(st)
    @test st.ld == "myld"
    st = ld1_state_new(; plbase="/b", plarch="a", cppfiles=["a.cc"])
    LK.fillDefaultOptions(st)
    @test st.ld == "/usr/bin/c++"                       # C++ files and the linker is the C compiler: the C++ compiler
    st = ld1_state_new(; plbase="/b", plarch="a", cppfiles=["a.cc"], cc="other", cxx="xx")
    LK.fillDefaultOptions(st)
    @test st.ld == "/usr/bin/cc"                        # the linker is not the C compiler's name
    st = ld1_state_new(; plbase="/b", plarch="a", shared=true, out="x")
    LK.fillDefaultOptions(st)
    @test st.ld == "/usr/bin/cc"                        # SO_LD
    st = ld1_state_new(;
        plbase="/b", plarch="a", shared=true, cfg=LK.PlldConfig(so_ld="/bin/sold"), out="x"
    )
    LK.fillDefaultOptions(st)
    @test st.ld == "/bin/sold"
    st = ld1_state_new(; plbase="/b", plarch="a", shared=true)
    @test ld1_exit(() -> LK.fillDefaultOptions(st)) == 1
    @test ld1_text(st) == "swipl-ld: error: \"-o out\" required for linking shared object\n"
    st = ld1_state_new(; plbase="/b", plarch="a", shared=true, nolink=1)
    @test LK.fillDefaultOptions(st) === nothing         # compiling only: no output name needed
    @test st.out == "a.out"
    st = ld1_state_new(; plbase="/b", plarch="a", pllibdir="/pl/lib")
    LK.fillDefaultOptions(st)
    @test isempty(st.libdirs)                           # Prolog gave its library directory
    st = ld1_state_new()                                # printf("%s", NULL)
    LK.fillDefaultOptions(st)
    @test st.libdirs == ["(null)/lib/(null)"] && st.includedirs == ["(null)/include"]
    @test st.coptions == ["-D_SWIPL_HOME=(null)"]
end

@testset "LD1 getPrologOptions" begin
    function fake(name, body)
        p = joinpath(LD1_DIR, name)
        write(p, body)

        return "sh $p"
    end
    st = ld1_state_new(; pl=LD1_PLCMD)
    @test LK.getPrologOptions(st) === nothing
    @test ld1_text(st) == LD1_HEAD
    @test st.plbase == LD1_B && st.plarch == "x86_64-linux" && st.pllib == "-lswipl" &&
        st.soext == "so"
    @test st.pllibdir == LD1_L && st.libdirs == [LD1_L] &&
        st.ldoptions == ["-Wl,-rpath=$LD1_L"]
    @test st.coptions == ["-D_REENTRANT"] && st.cppoptions == ["-D_REENTRANT"]
    @test st.plexe == "$LD1_B/bin/x86_64-linux/swipl"
    st = ld1_state_new(; pl=LD1_PLCMD, verbose=0)
    LK.getPrologOptions(st)
    @test ld1_text(st) == ""                            # nothing is shown without verbose
    @test st.plbase == LD1_B

    # the lines, their quotes, the unknown names and the lines it cannot parse
    pl = fake(
        "p2.sh",
        "printf 'CC=\"mycc\";\\nPLBASE=/pre/fix///;\\nPLLIBS=\"-lm -ldl\";\\nPLLDFLAGS=\"-Wl,-x  \";\\n" *
        "PLCFLAGS=\"-O2 -g\";\\nPLSOEXT=dll;\\nPLTHREADS=no;\\nOTHER=\"x\";\\ngarbage\\n=x\\nNAME=\\nNAME=;\\nPLARCH=\"a b\";\\n'\n"
    )
    st = ld1_state_new(; pl=pl)
    LK.getPrologOptions(st)
    @test st.cc == "mycc" && st.plbase == "/pre/fix"    # defaultPath: the slashes go
    @test st.pllibs == "-lm -ldl" && st.ldoptions == ["-Wl,-x"]   # a quoted value loses its trailing white space
    @test st.coptions == ["-O2 -g"] && st.cppoptions == ["-O2 -g"]
    @test st.soext == "dll" && st.plarch == "a b"
    @test st.plexe == "/pre/fix/bin/a b/swipl"
    t = ld1_text(st)
    @test startswith(
        t,
        "\teval `$pl --dump-runtime-variables`\n\t\tCC=\"mycc\"\n\t\tPLBASE=\"/pre/fix///\"\n"
    )   # shown as read; stored through defaultPath
    @test occursin(
        "\t\tPLLIBS=\"-lm -ldl\"\n\t\tPLLDFLAGS=\"-Wl,-x\"\n\t\tPLCFLAGS=\"-O2 -g\"\n\t\tPLSOEXT=\"dll\"\n",
        t
    )
    @test !occursin("PLTHREADS", t) && !occursin("OTHER", t)     # not shown: not acted on
    @test !occursin("-D_REENTRANT", join(st.coptions))          # PLTHREADS other than yes
    @test endswith(
        t,
        "swipl-ld: warning: Unparsed Prolog option: garbage\n\n" *
        "swipl-ld: warning: Unparsed Prolog option: =x\n\n" *
        "swipl-ld: warning: Unparsed Prolog option: NAME=\n\n" *
        "swipl-ld: warning: Unparsed Prolog option: NAME=;\n\n\t\tPLARCH=\"a b\"\n"
    )
    # a value the caller set stays (defaultProgram, defaultPath)
    st = ld1_state_new(;
        pl=pl,
        verbose=0,
        cc="mine",
        plbase="/mine",
        plarch="arch",
        plexe="/x/swipl",
        pllib="-lmine"
    )
    LK.getPrologOptions(st)
    @test st.cc == "mine" && st.plbase == "/mine" && st.plarch == "arch" &&
        st.plexe == "/x/swipl" && st.pllib == "-lmine"
    st = ld1_state_new(; pl=LD1_PLCMD, verbose=0, cfg=LK.PlldConfig(prog_pl="pl2"))
    LK.getPrologOptions(st)
    @test st.plexe == "$LD1_B/bin/x86_64-linux/pl2"
    # the C buffer holds 512 bytes of the command (snprintf(cmd, sizeof cmd, ...)): the long command is cut
    st = ld1_state_new(; pl="true " * repeat("a", 600))
    @test LK.getPrologOptions(st) === nothing
    @test ld1_text(st) ==
        "\teval `" * ("true " * repeat("a", 600) * " --dump-runtime-variables")[1:511] *
          "`\n"
end

@testset "LD1 callprog" begin
    st = ld1_state_new(; fake=1)
    @test LK.callprog(
        st, "cc", ["-c", "a b", "-DX='q'", "-DY=\$Z", "\x01-I\"d d\"", "x\"y", "a#b"]
    ) === nothing
    @test ld1_text(st) ==
        "\tcc -c a b \"-DX='q'\" \"-DY=\$Z\" -I\"d d\" \"x\\\"y\" \"a#b\"\n"   # shell_quote on each
    LK.callprog(st, "ld", String[])
    @test ld1_text(st) == "\tld\n"
    st = ld1_state_new(; fake=1, verbose=0)
    LK.callprog(st, "false", ["x"])
    @test ld1_text(st) == ""                            # fake: nothing runs, verbose: nothing is shown
    st = ld1_state_new(; verbose=0)
    @test LK.callprog(st, "true", ["x"]) === nothing    # it runs: status 0
    @test ld1_text(st) == ""
    @test ld1_exit(() -> LK.callprog(st, "false", ["x"])) == 1
    @test ld1_text(st) == "swipl-ld: error: return code 256 from: false x\n"
    f = joinpath(LD1_DIR, "cp1")
    write(f, "x")
    push!(st.tmpfiles, f)
    st.verbose = 1
    @test ld1_exit(() -> LK.callprog(st, "sh", ["-c", "\x01\"exit 3\""])) == 1   # the marker: passed as it is
    @test ld1_text(st) ==
        "\tsh -c \"exit 3\"\nswipl-ld: error: return code 768 from: sh -c \"exit 3\"\n\trm $f\n"   # the shell's status: code * 256
    @test !isfile(f)                                    # the error removes the temporary files
    @test LK._plld_system(st, "true") == 0
    @test LK._plld_system(st, "exit 3") == 768
    @test LK._plld_system(st, "kill -9 \$\$") == 9      # a signal: its number
end

@testset "LD1 compileFile, compileObjectFiles" begin
    st = ld1_state_new(; fake=1, includedirs=["/i", "j k"])
    opts = ["-DX"]
    @test LK.plld_compileFile(st, "CC", opts, "dir/a.c") === nothing
    @test ld1_text(st) ==
        "\tCC -c -DX -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I/i -I\"j k\" -o dir/a.o dir/a.c\n"
    @test opts == ["-DX"]                               # the caller's list is the same
    @test st.ofiles == ["dir/a.o"] && st.tmpfiles == ["dir/a.o"]
    LK.plld_compileFile(st, "CC", String[], "noext")    # no extension: the file's own name
    @test ld1_text(st) ==
        "\tCC -c -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I/i -I\"j k\" -o noext noext\n"
    LK.plld_compileFile(st, "CC", String[], "b.tar.c")
    @test ld1_text(st) ==
        "\tCC -c -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I/i -I\"j k\" -o b.tar.o b.tar.c\n"
    st = ld1_state_new(; fake=1, shared=true, nolink=1)       # shared: no -D__SWI_EMBEDDED__; compile only: nothing to remove
    LK.plld_compileFile(st, "CC", String[], "a.c")
    @test ld1_text(st) == "\tCC -c -D__SWI_PROLOG__ -o a.o a.c\n"
    @test st.ofiles == ["a.o"] && isempty(st.tmpfiles)
    st = ld1_state_new(; fake=1, nolink=1, opt_o=true, out="x.o")       # -c -o: the output name
    LK.plld_compileFile(st, "CC", String[], "a.c")
    @test ld1_text(st) == "\tCC -c -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -o x.o a.c\n"
    st = ld1_state_new(; fake=1, opt_o=true, out="x.o", cfg=LK.PlldConfig(ext_obj="obj"))
    LK.plld_compileFile(st, "CC", String[], "a.c")      # -o without -c: linking, so the object is named after the source
    @test ld1_text(st) == "\tCC -c -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -o a.obj a.c\n"
    st = ld1_state_new(; fake=1, nolink=1, opt_E=true)
    LK.plld_compileFile(st, "CC", String[], "a.c")      # -E: no -c, no -o
    @test ld1_text(st) == "\tCC -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ a.c\n"
    st = ld1_state_new(; fake=1, nolink=1, opt_E=true, opt_o=true, out="pre.i")
    LK.plld_compileFile(st, "CC", String[], "a.c")      # -E -o: the output name
    @test ld1_text(st) == "\tCC -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -o pre.i a.c\n"
    @test st.ofiles == ["pre.i"]

    st = ld1_state_new(;
        fake=1,
        cc="CC1",
        cxx="XX1",
        coptions=["-C"],
        cppoptions=["-P"],
        cfiles=["a.c", "b.c"],
        cppfiles=["c.cc"]
    )
    @test LK.compileObjectFiles(st) === nothing
    @test ld1_text(st) ==
        "\tCC1 -c -C -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -o a.o a.c\n" *
          "\tCC1 -c -C -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -o b.o b.c\n" *
          "\tXX1 -c -P -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -o c.o c.cc\n"
    @test st.ofiles == ["a.o", "b.o", "c.o"]
    st = ld1_state_new(; fake=1, cc="CC1", cxx="XX1")
    LK.compileObjectFiles(st)
    @test ld1_text(st) == "" && isempty(st.ofiles)
end

@testset "LD1 linkBaseExecutable, linkSharedObject" begin
    mk(; kw...) = ld1_state_new(;
        fake=1, ld="LD", out="o", ofiles=["a.o"], libdirs=["/d"], libs=["-lx"],
        lastlibs=["-ly"], pllib="-lswipl", kw...
    )
    st = mk()
    @test LK.linkBaseExecutable(st) === nothing
    @test ld1_text(st) == "\tLD -o o a.o -L/d -lswipl -lx -ly\n"
    st = mk(; pllibs="-lm -ldl", ldoptions=["-Wl,-x"])
    LK.linkBaseExecutable(st)
    @test ld1_text(st) == "\tLD -o o -Wl,-x a.o -L/d -lswipl -lx -lm -ldl -ly\n"   # PLLIBS go through the option parser
    st = mk(; nolibswipl=true, pllibs="-lm")
    LK.linkBaseExecutable(st)
    @test ld1_text(st) == "\tLD -o o a.o -L/d -lx -ly\n"            # neither -lswipl nor its libraries
    st = mk(; embed_shared=true)
    LK.linkBaseExecutable(st)
    @test ld1_text(st) == "\tLD -o o.so -shared a.o -L/d -lx -lswipl -ly\n"

    st = mk(; soext=nothing)
    @test LK.linkSharedObject(st) === nothing
    @test ld1_text(st) == "\tLD -o o.so -shared a.o -L/d -lx -lswipl -ly\n"
    @test st.soext == "so"                              # the default extension is set when Prolog gave none
    st = mk(; out="m.dll", soext="dll")
    LK.linkSharedObject(st)
    @test ld1_text(st) == "\tLD -o m.dll -shared a.o -L/d -lx -lswipl -ly\n"   # an output with an extension is kept
    st = mk(; soext="dll")
    LK.linkSharedObject(st)
    @test startswith(ld1_text(st), "\tLD -o o.dll -shared ")
    st = mk(; nolibswipl=true)
    LK.linkSharedObject(st)
    @test ld1_text(st) == "\tLD -o o.so -shared a.o -L/d -lx -ly\n"            # shared kernel: -lswipl is left out
    st = mk(; nolibswipl=true, cfg=LK.PlldConfig(o_shared_kernel=false))
    LK.linkSharedObject(st)
    @test ld1_text(st) == "\tLD -o o.so -shared a.o -L/d -lx -lswipl -ly\n"
    st = mk(; cfg=LK.PlldConfig(so_ldflags="-dynamiclib"))
    LK.linkSharedObject(st)
    @test startswith(ld1_text(st), "\tLD -o o.so -dynamiclib a.o")
end

@testset "LD1 put_pl_option, createSavedState" begin
    @test LK.put_pl_option("goal", "main") == "goal=main"
    @test LK.put_pl_option("init_file", "i.pl") == "init_file='i.pl'"
    @test LK.put_pl_option("goal", "it's") == "goal='it''s'"
    @test LK.put_pl_option("toplevel", "Foo") == "toplevel='Foo'"

    mk(; kw...) = ld1_state_new(;
        fake=1, pl="PLX", pltmp="pltmp-1", plgoal="version", pltoplevel="prolog",
        plinitfile="none", plsysinit="none", plfiles=["x.pl"], kw...
    )
    st = mk()
    @test LK.createSavedState(st) === nothing
    @test ld1_text(st) ==
        "\tPLX -f none -F none -g true -t \"consult(['x.pl']),qsave_program('pltmp-1',[goal=version,toplevel=prolog,init_file=none])\"\n"
    @test st.tmpfiles == ["pltmp-1"]
    @test st.ploptions == [
        "-f",
        "none",
        "-F",
        "none",
        "-g",
        "true",
        "-t",
        "consult(['x.pl']),qsave_program('pltmp-1',[goal=version,toplevel=prolog,init_file=none])"
    ]
    st = mk(;
        plfiles=["x.pl", "z.pl"],
        qlfiles=["y.qlf"],
        plclass="runtime",
        plsysinit="sys",
        plgoal="main",
        pltoplevel="halt",
        plinitfile="i.pl",
        ploptions=["-q"]
    )
    LK.createSavedState(st)
    # NOTE: swipl-ld writes no comma between the last Prolog file and the first Quick Load File: 'z.pl''y.qlf' (probe_27)
    @test ld1_text(st) ==
        "\tPLX -q -f none -F sys -g true -t \"consult(['x.pl','z.pl''y.qlf']),qsave_program('pltmp-1',[goal=main,toplevel=halt,init_file='i.pl',class=runtime])\"\n"
    st = mk(; plfiles=String[], qlfiles=["a.qlf", "b.qlf"])
    LK.createSavedState(st)
    @test occursin("consult(['a.qlf','b.qlf'])", ld1_text(st))
    st = mk(; plfiles=String[])
    LK.createSavedState(st)
    @test occursin("consult([]),qsave_program(", ld1_text(st))
end

@testset "LD1 copy_fd, createOutput" begin
    fdof(path, flags) = LK._plld_open(path, flags, 0o666)
    # copy_fd: blocks of 8192 bytes
    src = joinpath(LD1_DIR, "cf_src")
    dst = joinpath(LD1_DIR, "cf_dst")
    data = UInt8[UInt8(i % 251) for i in 1:20000]
    write(src, data)
    write(dst, "")
    i = fdof(src, Base.Filesystem.JL_O_RDONLY)
    o = fdof(dst, Base.Filesystem.JL_O_WRONLY)
    st = ld1_state_new()
    @test LK.copy_fd(st, LK._plld_fd(i), LK._plld_fd(o)) === nothing
    close(i)
    close(o)
    @test read(dst) == data
    write(src, "")                                      # an empty file copies nothing
    i = fdof(src, Base.Filesystem.JL_O_RDONLY)
    o = fdof(dst, Base.Filesystem.JL_O_WRONLY)
    LK.copy_fd(st, LK._plld_fd(i), LK._plld_fd(o))
    close(i)
    close(o)
    @test read(dst) == data
    @test ld1_exit(() -> LK.copy_fd(st, Cint(-1), Cint(-1))) == 1
    @test ld1_text(st) == "swipl-ld: error: read failed: Bad file descriptor\n"
    write(src, "abc")
    i = fdof(src, Base.Filesystem.JL_O_RDONLY)
    o = fdof(dst, Base.Filesystem.JL_O_RDONLY)          # not open for writing
    @test ld1_exit(() -> LK.copy_fd(st, LK._plld_fd(i), LK._plld_fd(o))) == 1
    @test ld1_text(st) == "swipl-ld: error: write failed: Bad file descriptor\n"
    close(i)
    close(o)
    i = fdof(src, Base.Filesystem.JL_O_RDONLY)
    @test LK._plld_fd(i) isa Cint && LK._plld_fd(i) >= 0
    close(i)
    @test fdof(joinpath(LD1_DIR, "no-such-file"), Base.Filesystem.JL_O_RDONLY) == 2     # ENOENT

    # createOutput: the saved state is appended to the executable, which is made executable
    exe = joinpath(LD1_DIR, "co_exe")
    stf = joinpath(LD1_DIR, "co_state")
    write(exe, "EXE")
    write(stf, "STATE")
    um = LK._umask(0o027)                               # 0777 without it: 0750
    st = ld1_state_new(; out=exe, pltmp=stf)
    @test LK.createOutput(st) === nothing
    @test read(exe, String) == "EXESTATE"
    @test ld1_text(st) == "\tcat $stf >> $exe\n\tchmod 750 $exe\n"
    @test filemode(exe) & 0o777 == 0o750
    st = ld1_state_new(; out=exe, pltmp=stf, verbose=0)
    LK.createOutput(st)
    @test read(exe, String) == "EXESTATESTATE" && ld1_text(st) == ""
    st = ld1_state_new(; out=exe, pltmp=stf, fake=1)
    @test LK.createOutput(st) === nothing
    @test read(exe, String) == "EXESTATESTATE"          # fake: only the verbose lines
    @test ld1_text(st) == "\tcat $stf >> $exe\n\tchmod $(ld1_mode()) $exe\n"
    st = ld1_state_new(; out=exe, pltmp=stf, fake=1, verbose=0)
    LK.createOutput(st)
    @test ld1_text(st) == ""

    LK._umask(um)
    gone = joinpath(LD1_DIR, "co_gone")
    st = ld1_state_new(; out=gone, pltmp=stf, verbose=0)
    @test ld1_exit(() -> LK.createOutput(st)) == 1
    @test ld1_text(st) ==
        "swipl-ld: error: Could not open $gone: No such file or directory\n"
    @test !isfile(gone)                                 # open(2) without O_CREAT
    write(exe, "EXE")
    st = ld1_state_new(; out=exe, pltmp=joinpath(LD1_DIR, "co_nostate"), verbose=0)
    @test ld1_exit(() -> LK.createOutput(st)) == 1
    @test ld1_text(st) ==
        "swipl-ld: error: Could not open $(joinpath(LD1_DIR, "co_nostate")): No such file or directory\n"
    @test !isfile(exe)                                  # the output is removed when the state cannot be read
end

@testset "LD1 catchSignals" begin
    st = ld1_state_new()
    @test LK.catchSignals(st) === nothing
    @test ld1_text(st) == ""
end

@testset "LD1 plld_main" begin
    had = haskey(ENV, "PLLD")
    old = get(ENV, "PLLD", "")

    # swipl-ld with no argument (probe_15) and the special `-v`
    @test ld1_run() == (1, "swipl-ld: error: No input files\n")
    @test ld1_run("-v"; cfg=LK.PlldConfig(prog_cc="true")) == (0, "")
    @test ENV["PLLD"] == "true"                         # putenv("PLLD=true")
    @test ld1_run("-pl", "x", "-v"; cfg=LK.PlldConfig(prog_cc="true")) == (0, "")
    @test ld1_run("-v"; cfg=LK.PlldConfig(prog_cc="false")) ==
        (1, "swipl-ld: error: return code 256 from: false -v\n")
    @test ld1_run("-pl", "x", "-v"; cfg=LK.PlldConfig(prog_cc="false")) ==
        (1, "swipl-ld: error: return code 256 from: false -v\n")

    # probe_01: C, C++, libraries, options in their order
    code, t = ld1_run(
        ld1_fv..., "-o", "out", "a.c", "b.cpp", "-lm", "-Ldir", "-Iinc", "-DFOO", "-UBAR",
        "-O2", "-Wall",
        "-Wl,-x", "-g3", "x.o", "y.a"
    )
    @test code == 0
    @test t ==
        LD1_HEAD *
          ld1_cc("-DFOO -UBAR -O2 -Wall -g3 ", "a.o", "a.c"; inc="-Iinc ") *
          ld1_cc(
              "-DFOO -UBAR -O2 -Wall -g3 ",
              "b.o",
              "b.cpp";
              comp="/usr/bin/c++",
              inc="-Iinc "
          ) *
          "\t/usr/bin/c++ -o out -Wl,-x -Wl,-rpath=$LD1_L x.o a.o b.o -Ldir -L$LD1_L -lswipl -lm y.a\n"

    # probe_02: a Prolog file asks for a saved state; -goal ... are used
    code, t = ld1_run(
        ld1_fv..., "-o", "out", "a.c", "x.pl", "-goal", "main", "-toplevel", "halt",
        "-initfile", "i.pl",
        "-F", "sys", "-class", "runtime"
    )
    @test code == 0
    @test t ==
        "swipl-ld: warning: -nostate ignored\n" * LD1_HEAD * ld1_cc("", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n" *
          ld1_state(("sys", "main"), "halt", "'i.pl'", ",class=runtime", "['x.pl']", "out")

    # probe_03, probe_04, probe_20, probe_22, probe_23: shared objects
    code, t = ld1_run(ld1_fv..., "-shared", "-o", "out", "a.c")
    @test code == 0
    @test t ==
        LD1_HEAD * ld1_cc("-fPIC ", "a.o", "a.c"; shared=true) *
          "\t/usr/bin/cc -o out.so -shared -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(ld1_fv..., "-shared", "a.c")
    @test code == 1
    @test t == LD1_HEAD * "swipl-ld: error: \"-o out\" required for linking shared object\n"
    code, t = ld1_run(ld1_fv..., "-fpic", "-fPIC", "-SHARED", "-o", "out.so", "a.c")
    @test code == 0
    @test t ==
        LD1_HEAD * ld1_cc("-fPIC -fPIC ", "a.o", "a.c"; shared=true) *
          "\t/usr/bin/cc -o out.so -shared -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(ld1_fv..., "-shared", "-nolibswipl", "-o", "out", "a.c")
    @test t ==
        LD1_HEAD * ld1_cc("-fPIC ", "a.o", "a.c"; shared=true) *
          "\t/usr/bin/cc -o out.so -shared -Wl,-rpath=$LD1_L a.o -L$LD1_L\n"
    code, t = ld1_run(ld1_fv..., "-state", "-shared", "-o", "out", "a.c")
    @test code == 0
    @test t ==
        "swipl-ld: warning: -state ignored\n" * LD1_HEAD *
          ld1_cc("-fPIC ", "a.o", "a.c"; shared=true) *
          "\t/usr/bin/cc -o out.so -shared -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"

    # probe_05, probe_30: an unknown option is a warning
    code, t = ld1_run(ld1_fv..., "-zzz", "a.c", "-o", "out")
    @test code == 0 && startswith(t, "swipl-ld: warning: Unknown option: -zzz\n" * LD1_HEAD)
    code, t = ld1_run(ld1_fv..., "-gdwarf-4", "-pg", "-pg2", "-g3", "-o", "out", "a.c")
    @test t ==
        "swipl-ld: warning: Unknown option: -gdwarf-4\n" * LD1_HEAD *
          ld1_cc("-pg -pg2 -g3 ", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"

    # probe_06, probe_07, probe_14: the usage text, exit 1
    for args in (("-f", "-class", "bad"), ("-help",), ("a.c", "-o"))
        code, t = ld1_run(args...)
        @test code == 1 && startswith(t, "SWI-Prolog linker utility\n") &&
            occursin("usage: swipl-ld -help\n", t)
    end

    # probe_08: -cc-options, -ld-options, -pl-options
    code, t = ld1_run(
        ld1_fv...,
        "-o",
        "out",
        "-cc-options,-Wextra,-pipe",
        "-ld-options,-Wl,-z,now",
        "-pl-options,-q",
        "a.c"
    )
    @test t ==
        LD1_HEAD * ld1_cc("-Wextra -pipe ", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -Wl -z now -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(
        ld1_fv...,
        "-ld-options:-a:-b",
        "-pl-options:-q",
        "-cc-options:-p:-q:",
        "-o",
        "out",
        "a.c"
    )   # probe_28
    @test t ==
        LD1_HEAD * ld1_cc("-p -q ", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -a -b -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"

    # probe_09: --version runs the C compiler with the options
    code, t = ld1_run(ld1_fv..., "--version")
    @test code == 0
    @test t == LD1_HEAD * "\t/usr/bin/cc --version -D_REENTRANT -D_SWIPL_HOME=$LD1_B\n"

    # probe_10, probe_11
    code, t = ld1_run(ld1_fv..., "-embed-shared", "-o", "out", "a.c")
    @test t ==
        LD1_HEAD * ld1_cc("-fPIC ", "a.o", "a.c") *
          "\t/usr/bin/cc -o out.so -shared -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(ld1_fv..., "-nolibswipl", "-o", "out", "a.c")
    @test t ==
        LD1_HEAD * ld1_cc("", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L\n"

    # probe_12, probe_13, probe_21, probe_31: compile only
    code, t = ld1_run(ld1_fv..., "-c", "a.c")
    @test code == 0 && t == LD1_HEAD * ld1_cc("", "a.o", "a.c")
    code, t = ld1_run(ld1_fv..., "-c", "-o", "x.o", "a.c")
    @test t == LD1_HEAD * ld1_cc("", "x.o", "a.c")
    code, t = ld1_run(ld1_fv..., "-E", "a.c")
    @test t ==
        LD1_HEAD *
          "\t/usr/bin/cc -E -D_REENTRANT -D_SWIPL_HOME=$LD1_B -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I$LD1_B/include a.c\n"
    code, t = ld1_run(ld1_fv..., "-c", "a.cpp", "b.C", "c.cxx")
    @test t ==
        LD1_HEAD * ld1_cc("", "a.o", "a.cpp"; comp="/usr/bin/c++") *
          ld1_cc("", "b.o", "b.C"; comp="/usr/bin/c++") *
          ld1_cc("", "c.o", "c.cxx"; comp="/usr/bin/c++")

    # probe_17: a Prolog that names nothing (`true` prints no variables), so PLBASE, PLARCH and PLLIB stay unset
    # KNOWN DIFFERENCE (in kind, not in answer): the C driver has no PLLIB text at the
    # link and its own handler ends the run with "caught signnal", exit 1; the port reaches the same text by _plld_cstr.
    # The `(null)` texts are glibc's printf of a NULL `%s`; the temporary files do not exist (-f), so no `rm` line follows.
    code, t = ld1_run(
        "-f",
        "-v",
        "-pl",
        "true",
        "-cc",
        "mycc",
        "-ld",
        "myld",
        "-c++",
        "mycxx",
        "-o",
        "out",
        "a.c",
        "b.cc"
    )
    @test code == 1
    @test t ==
        "\teval `true --dump-runtime-variables`\n" *
          "\tmycc -c -D_SWIPL_HOME=(null) -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I(null)/include -o a.o a.c\n" *
          "\tmycxx -c -D_SWIPL_HOME=(null) -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I(null)/include -o b.o b.cc\n" *
          "swipl-ld: error: caught signnal\n"
    st = ld1_state_new(; fake=1, ld="LD", out="o", pllib=nothing)
    @test ld1_exit(() -> LK.linkBaseExecutable(st)) == 1 &&
        ld1_text(st) == "swipl-ld: error: caught signnal\n"
    st = ld1_state_new(; fake=1, ld="LD", out="o", pllib=nothing)
    @test ld1_exit(() -> LK.linkSharedObject(st)) == 1 &&
        ld1_text(st) == "swipl-ld: error: caught signnal\n"
    st = ld1_state_new(; fake=1, ld="LD", out="o", pllib=nothing, nolibswipl=true)
    @test LK.linkBaseExecutable(st) === nothing         # -nolibswipl: pllib is not read

    # probe_16: -build-defaults does not ask Prolog
    code, t = ld1_run(
        "-f", "-v", "-build-defaults", "-o", "out", "a.c"; cfg=LK.PlldConfig(plbase=LD1_B)
    )
    @test code == 0
    @test t ==
        "\t/usr/bin/cc -c -fPIC -pthread -D_REENTRANT -D_SWIPL_HOME=$LD1_B -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I$LD1_B/include -o a.o a.c\n" *
          "\t/usr/bin/cc -o out a.o -L$LD1_B/lib/x86_64-linux -lswipl\n"
    code, t = ld1_run(
        "-f",
        "-v",
        "-state",
        "-build-defaults",
        "-c",
        "a.c";
        cfg=LK.PlldConfig(plbase=LD1_B, o_plmt=false)
    )
    @test startswith(
        t,
        "swipl-ld: warning: -state ignored\n\t/usr/bin/cc -c -fPIC -pthread -D_SWIPL_HOME="
    )   # no -D_REENTRANT without threads

    code, t = ld1_run(
        "-f", "-v", "-build-defaults", "-c", "b.cpp"; cfg=LK.PlldConfig(plbase=LD1_B)
    )
    @test t ==
        "\t/usr/bin/c++ -c -fPIC -pthread -D_REENTRANT -D_SWIPL_HOME=$LD1_B -D__SWI_PROLOG__ -D__SWI_EMBEDDED__ -I$LD1_B/include -o b.o b.cpp\n"
    code, t = ld1_run(                                  # the build's libraries and link flags
        "-f", "-v", "-build-defaults", "-o", "out", "a.o";
        cfg=LK.PlldConfig(plbase=LD1_B, c_libs="-lm -ldl", c_ldflags="-Wl,-x")
    )
    @test t ==
        "\t/usr/bin/cc -o out -Wl,-x a.o -L$LD1_B/lib/x86_64-linux -lswipl -lm -ldl\n"
    code, t = ld1_run(
        "-f",
        "-v",
        "-state",
        "-build-defaults",
        "-o",
        "out",
        "x.pl";
        cfg=LK.PlldConfig(plbase=LD1_B)
    )
    @test t ==
        "swipl-ld: warning: -state ignored\n\t/usr/bin/cc -o out -L$LD1_B/lib/x86_64-linux -lswipl\n"   # no state without Prolog

    # the Prolog of the build when -pl is not given
    code, t = ld1_run("-f", "-v", "-o", "out", "a.c"; cfg=LK.PlldConfig(prog_pl=LD1_PLCMD))
    @test code == 0 && startswith(t, LD1_HEAD) &&
        endswith(t, "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n")
    code, t = ld1_run("-f", "-v", "-o", "out", "x.pl"; cfg=LK.PlldConfig(prog_pl=LD1_PLCMD))
    @test occursin("\t$LD1_PLCMD -f none -F none -g true -t ", t)

    # the temporary object file is removed after the link
    cd(LD1_WORK) do
        write("a.o", "x")
        st = ld1_state_new()
        @test LK.plld_main(
            st, ["swipl-ld", "-f", "-v", "-pl", LD1_PLCMD, "-o", "out", "a.c"]
        ) == 0
        @test endswith(ld1_text(st), "-lswipl\n\trm a.o\n") && !isfile("a.o")
        write("a.o", "x")
        st = ld1_state_new()
        @test LK.plld_main(st, ["swipl-ld", "-f", "-v", "-pl", LD1_PLCMD, "-c", "a.c"]) == 0
        @test isfile("a.o")                             # compile only: the object is the result
        rm("a.o")
    end

    # probe_18: the options of a saved state without one
    code, t = ld1_run(
        ld1_fv...,
        "-goal",
        "g",
        "-toplevel",
        "t",
        "-initfile",
        "f",
        "-F",
        "s",
        "-o",
        "out",
        "a.c"
    )
    @test code == 0
    @test t ==
        LD1_HEAD * ld1_cc("", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n" *
          "swipl-ld: warning: option '-goal g' ignored\nswipl-ld: warning: option '-toplevel t' ignored\n" *
          "swipl-ld: warning: option '-initfile f' ignored\nswipl-ld: warning: option '-F s' ignored\n" *
          "swipl-ld: Options that are only meaningful for a saved state: -goal -toplevel -initfile -F\n"
    code, t = ld1_run(ld1_fv..., "-F", "s", "-c", "a.c")
    @test endswith(
        t,
        "swipl-ld: warning: option '-F s' ignored\nswipl-ld: Options that are only meaningful for a saved state: -goal -toplevel -initfile -F\n"
    )

    # LD1-P24, LD1-P25: each of the three warnings asks its OWN flag (swipl-ld.c, `if ( !made_saved_state )`: plgoal_specified,
    # pltoplevel_specified, plinitfile_specified). One option at a time, so a warning that asks a neighbour's flag is missing: P24
    # (`-toplevel` asks the goal's flag) and P25 (`-initfile` asks the toplevel's).
    for (opt, value) in (("-toplevel", "t"), ("-initfile", "f"))
        code, t = ld1_run(ld1_fv..., opt, value, "-o", "out", "a.c")
        @test code == 0
        @test endswith(
            t,
            "swipl-ld: warning: option '$opt $value' ignored\nswipl-ld: Options that are only meaningful for a saved state: -goal -toplevel -initfile -F\n"
        )
    end

    # probe_19, probe_24, probe_25, probe_26, probe_29, probe_32, probe_33
    code, t = ld1_run(ld1_fv..., "-g", "-o", "out", "a.c")
    @test t ==
        LD1_HEAD * ld1_cc("-g ", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -g -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(
        ld1_fv...,
        "-lccmalloc",
        "-lfoo",
        "-o",
        "out",
        "a.c",
        "foo.so",
        "bar.a",
        "baz.o",
        "-L/x",
        "-L/y"
    )
    @test t ==
        LD1_HEAD * ld1_cc("", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L baz.o a.o -L/x -L/y -L$LD1_L -lswipl -lfoo foo.so bar.a -lccmalloc\n"
    code, t = ld1_run(ld1_fv..., "-Imy dir", "-o", "out", "a.c")
    @test t ==
        LD1_HEAD * ld1_cc("", "a.o", "a.c"; inc="-I\"my dir\" ") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(ld1_fv..., "-DX='a b'", "-DY=\$Z", "-o", "out", "a.c")
    @test t ==
        LD1_HEAD * ld1_cc("\"-DX='a b'\" \"-DY=\$Z\" ", "a.o", "a.c") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(ld1_fv..., "-o", "out", "x.pl")
    @test t ==
        "swipl-ld: warning: -nostate ignored\n" * LD1_HEAD *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L -L$LD1_L -lswipl\n" *
          ld1_state(("none", "version"), "prolog", "none", "", "['x.pl']", "out")
    code, t = ld1_run(ld1_fv..., "-cc", "gcc", "-o", "out", "a.cc")
    @test t ==
        LD1_HEAD * ld1_cc("", "a.o", "a.cc"; comp="g++") *
          "\t/usr/bin/cc -o out -Wl,-rpath=$LD1_L a.o -L$LD1_L -lswipl\n"
    code, t = ld1_run(
        ld1_fv..., "-state", "-goal", "it's", "-toplevel", "Foo", "-initfile", "a b",
        "-class", "kernel",
        "-o", "my out", "x.pl"
    )
    @test t ==
        LD1_HEAD * "\t/usr/bin/cc -o my out -Wl,-rpath=$LD1_L -L$LD1_L -lswipl\n" *
          ld1_state(
              ("none", "'it''s'"), "'Foo'", "'a b'", ",class=kernel", "['x.pl']", "my out"
          )

    # without -f and -v the commands run (`true`) and nothing is shown
    # -build-defaults takes PLBASE from the build (swipl-ld.c:1747-1748; the installed swipl-ld shows its home in
    # `-D_SWIPL_HOME=`): without one the link line holds `-L(null)/lib/...`, which the shell refuses
    cd(LD1_WORK) do
        st = ld1_state_new(; cfg=LK.PlldConfig(plbase=LD1_B))
        @test LK.plld_main(
            st,
            [
                "swipl-ld",
                "-build-defaults",
                "-cc",
                "true",
                "-ld",
                "true",
                "-o",
                "out",
                "a.c"
            ]
        ) == 0
        @test ld1_text(st) == ""                        # verbose off, the commands run (`true`)
    end

    if had
        ENV["PLLD"] = old
    else
        delete!(ENV, "PLLD")
    end
end
