# ORIGINAL: unit tests of exportlibdirs and saveExportLib of src/swipl-ld.jl (LEFT1); not term-generic (no term type is built), like test/core_lang/test_ld1.jl. Expected values: the C text of src/swipl-ld.c at 18168e629eab (exportlibdirs line 1332, saveExportLib line 1598), written by hand: both are compiled only for HOST_TOOLCHAIN_MSC, so no swipl-ld on this machine can be asked.
# test/core_lang/test_left1_exportlib.jl — UNTESTED when written (LEFT1 writer, edit-only: no Julia run).
using Test, LogicKernel
const LK = LogicKernel

left1_state(; kw...) =
    LK.PlldState(; merge((io=IOBuffer(), plld="swipl-ld"), NamedTuple(kw))...)
left1_text(st) = String(take!(st.io))
# the exit code of a `PlldExit` thrown by f(); `nothing` when f() returns
function left1_exit(f)
    try
        f()
    catch e
        e isa LK.PlldExit || rethrow()
        return e.code
    end

    return nothing
end

@testset "exportlibdirs (swipl-ld.c)" begin
    # LIB unset: each directory in Windows spelling and a `;` after it; C prints "\t%s\n" of "LIB=..." when verbose
    withenv("LIB" => nothing) do
        st = left1_state(libdirs=["/a/b", "c/d"])
        @test LK.exportlibdirs(st) === nothing
        @test ENV["LIB"] == "\\a\\b;c\\d;"
        @test left1_text(st) == "\tLIB=\\a\\b;c\\d;\n"
    end

    # LIB set: its old value follows the directories as it was
    withenv("LIB" => "X;/Y") do
        st = left1_state(libdirs=["/a"])
        LK.exportlibdirs(st)
        @test ENV["LIB"] == "\\a;X;/Y"
        @test left1_text(st) == "\tLIB=\\a;X;/Y\n"
    end

    # no directories and no old value: LIB is set to the empty text (`putenv("LIB=")`)
    withenv("LIB" => nothing) do
        st = left1_state()
        LK.exportlibdirs(st)
        @test haskey(ENV, "LIB")
        @test ENV["LIB"] == ""
        @test left1_text(st) == "\tLIB=\n"
    end

    # no directories, an old value: the value as it was
    withenv("LIB" => "keep") do
        st = left1_state()
        LK.exportlibdirs(st)
        @test ENV["LIB"] == "keep"
        @test left1_text(st) == "\tLIB=keep\n"
    end

    # without verbose nothing is shown, LIB is set all the same
    withenv("LIB" => nothing) do
        st = left1_state(libdirs=["/a"], verbose=0)
        LK.exportlibdirs(st)
        @test ENV["LIB"] == "\\a;"
        @test left1_text(st) == ""
    end

    # `fake` does not stop it: C's putenv has no `fake` test
    withenv("LIB" => nothing) do
        st = left1_state(libdirs=["/a/b"], fake=1)
        LK.exportlibdirs(st)
        @test ENV["LIB"] == "\\a\\b;"
        @test left1_text(st) == "\tLIB=\\a\\b;\n"
    end

    # a directory already in Windows spelling and one with several slashes; the order of the list is kept
    withenv("LIB" => nothing) do
        st = left1_state(libdirs=["C:\\x\\y", "//u//v", "z"])
        LK.exportlibdirs(st)
        @test ENV["LIB"] == "C:\\x\\y;\\\\u\\\\v;z;"
    end

    # the state's directory list stays as it was
    withenv("LIB" => nothing) do
        st = left1_state(libdirs=["/a", "/b"])
        LK.exportlibdirs(st)
        @test st.libdirs == ["/a", "/b"]
    end
end

@testset "saveExportLib (swipl-ld.c)" begin
    # `ctmp` and `out` with the extension replaced by `lib`: the first is renamed to the second
    mktempdir() do d
        ctmp = joinpath(d, "t.tmp")
        out = joinpath(d, "o.exe")
        write(joinpath(d, "t.lib"), "export")
        st = left1_state(ctmp=ctmp, out=out)
        @test LK.saveExportLib(st) === nothing
        @test !isfile(joinpath(d, "t.lib"))
        @test read(joinpath(d, "o.lib"), String) == "export"
        @test left1_text(st) ==
            "\tren \"$(joinpath(d, "t.lib"))\" \"$(joinpath(d, "o.lib"))\"\n"
    end

    # a name without an extension gets `.lib`
    mktempdir() do d
        write(joinpath(d, "t.lib"), "one")
        st = left1_state(ctmp=joinpath(d, "t"), out=joinpath(d, "o"), verbose=0)
        LK.saveExportLib(st)
        @test !isfile(joinpath(d, "t.lib"))
        @test read(joinpath(d, "o.lib"), String) == "one"
        @test left1_text(st) == ""
    end

    # an existing target is replaced (rename(2))
    mktempdir() do d
        write(joinpath(d, "t.lib"), "new")
        write(joinpath(d, "o.lib"), "old")
        st = left1_state(ctmp=joinpath(d, "t.x"), out=joinpath(d, "o.y"), verbose=0)
        LK.saveExportLib(st)
        @test read(joinpath(d, "o.lib"), String) == "new"
        @test !isfile(joinpath(d, "t.lib"))
    end

    # only the last extension is replaced
    mktempdir() do d
        write(joinpath(d, "t.a.lib"), "two")
        st = left1_state(ctmp=joinpath(d, "t.a.b"), out=joinpath(d, "o.c.d"), verbose=0)
        LK.saveExportLib(st)
        @test read(joinpath(d, "o.c.lib"), String) == "two"
    end

    # `fake`: the command is shown with verbose and nothing is renamed
    mktempdir() do d
        write(joinpath(d, "t.lib"), "stay")
        st = left1_state(ctmp=joinpath(d, "t.tmp"), out=joinpath(d, "o.exe"), fake=1)
        LK.saveExportLib(st)
        @test isfile(joinpath(d, "t.lib"))
        @test !isfile(joinpath(d, "o.lib"))
        @test left1_text(st) ==
            "\tren \"$(joinpath(d, "t.lib"))\" \"$(joinpath(d, "o.lib"))\"\n"
    end

    # `fake` without verbose: silent and nothing renamed
    mktempdir() do d
        write(joinpath(d, "t.lib"), "stay")
        st = left1_state(
            ctmp=joinpath(d, "t.tmp"), out=joinpath(d, "o.exe"), fake=1, verbose=0
        )
        LK.saveExportLib(st)
        @test isfile(joinpath(d, "t.lib"))
        @test left1_text(st) == ""
    end

    # a failed rename ends the run with error(true, ...): the message names both files and the OS error
    mktempdir() do d
        ilib = joinpath(d, "t.lib")
        olib = joinpath(d, "o.lib")
        st = left1_state(ctmp=joinpath(d, "t.tmp"), out=joinpath(d, "o.exe"), verbose=0)
        @test left1_exit(() -> LK.saveExportLib(st)) == 1
        @test left1_text(st) ==
            "swipl-ld: error: Could not rename export lib $ilib to $olib: No such file or directory\n"
        @test !isfile(olib)
    end

    # the end of the run removes the temporary files of the state (error(true, ...) calls removeTempFiles)
    mktempdir() do d
        tmpf = joinpath(d, "scratch")
        write(tmpf, "x")
        st = left1_state(
            ctmp=joinpath(d, "t.tmp"), out=joinpath(d, "o.exe"), verbose=0, tmpfiles=[tmpf]
        )
        @test left1_exit(() -> LK.saveExportLib(st)) == 1
        @test !isfile(tmpf)
    end

    # a `ctmp` or `out` that is not set: the signal handler's message, exit 1
    st = left1_state(out="o.exe")
    @test left1_exit(() -> LK.saveExportLib(st)) == 1
    @test left1_text(st) == "swipl-ld: error: caught signnal\n"
    st = left1_state(ctmp="t.tmp")
    @test left1_exit(() -> LK.saveExportLib(st)) == 1
    @test left1_text(st) == "swipl-ld: error: caught signnal\n"
end
