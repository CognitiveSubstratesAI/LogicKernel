# ORIGINAL: S13PLAT7, white-box rows for the Windows and macOS arms whose logic any system can call. Each expected value is worked out
# from the C or the header named beside it; swipl on Linux has no answer for them.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

@testset "apple_current_locale_identifier/1 (pl-apple.c:57-79)" begin
    db = _RDB()
    ld = db.ld
    p(n) = Ptr{Cvoid}(UInt(n))
    # CFStringGetMaximumSizeForEncoding(5, UTF-8) is 15 here; the buffer has one byte more for the NUL
    mk(; locale=p(1), identifier=p(2), text="en_NL") = begin
        log = Any[]
        w = (
            copy_current=() -> locale,
            get_identifier=l -> (push!(log, (:identifier, l)); identifier),
            length=s -> 5,
            maximum_size=(n, e) -> 3n,
            get_cstring=(s, buffer, e) -> begin
                push!(log, (:text, s, length(buffer), e))
                text === nothing && return false
                copyto!(buffer, codeunits(text))
                return true
            end,
            release=o -> (push!(log, (:release, o)); nothing)
        )
        (w, log)
    end
    w, log = mk()
    t = LK.PL_new_term_ref(ld)
    @test LK.apple_current_locale_identifier(ld, w, t) === true
    a = lk_answer(ld, t)
    @test kind(a) === SYM && String(lk_name(a)) == "en_NL"
    # kCFStringEncodingUTF8 0x08000100; the locale is released, the identifier is not ours
    @test log == Any[(:identifier, p(1)), (:text, p(2), 16, 0x08000100), (:release, p(1))]
    # no locale: false, nothing to release; no identifier: false, the locale released
    w, log = mk(locale=C_NULL)
    @test LK.apple_current_locale_identifier(ld, w, LK.PL_new_term_ref(ld)) === false
    @test isempty(log) && LK.PL_exception(ld, 0) == 0
    w, log = mk(identifier=C_NULL)
    @test LK.apple_current_locale_identifier(ld, w, LK.PL_new_term_ref(ld)) === false
    @test log == Any[(:identifier, p(1)), (:release, p(1))] && LK.PL_exception(ld, 0) == 0
    # no text: resource_error(memory), the locale released
    w, log = mk(text=nothing)
    @test LK.apple_current_locale_identifier(ld, w, LK.PL_new_term_ref(ld)) === false
    @test last(log) == (:release, p(1)) && LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test Sys.isapple() == any(
        e -> e.predicate_name == "apple_current_locale_identifier", LK._FOREIGN_VA
    )
end

@testset "is_absolute_path (catalog.c:150-157)" begin
    abs(s, win) = LK.is_absolute_path(UInt32[UInt32(c) for c in s], win)
    @test abs("/a", false) && abs("/a", true)
    @test !abs("c:/a", false) && abs("c:/a", true)              # iswalpha(name[0]) && name[1] == ':'
    @test !abs("1:/a", true) && !abs("ca:/", true) && !abs("c", true)
    @test !abs("\\a", false) && abs("\\a", true)                 # isDirSep: `\\` too (S13RULE1I)
end

@testset "localpath, DirName (catalog.c:119-205; S13RULE1I)" begin
    u(s) = UInt32[UInt32(c) for c in s]
    path(ref, name, win) = String(Char.(LK.localpath(u(ref), u(name), win)))
    @test path("/d/cat", "x.dtd", false) == "/d/x.dtd"
    @test path("c:\\d\\cat", "x.dtd", true) == "c:\\d\\x.dtd"
    @test path("c:/d/cat", "x.dtd", true) == "c:/d\\x.dtd"          # DIRSEPSTR joins, whatever the reference uses
    @test path("c:\\d\\cat", "x.dtd", false) == "./x.dtd"          # `\\` is no separator elsewhere
    @test path("cat", "x.dtd", true) == ".\\x.dtd"
    @test path("c:\\d\\cat", "\\x.dtd", true) == "\\x.dtd"          # absolute: as it is
end

@testset "WIFSTOPPED on macOS (xnu bsd/sys/wait.h:151) and Linux (S13RULE1J)" begin
    stopped, continued = 0x7f | 17 << 8, 0x7f | 19 << 8           # 19 = 0x13
    @test LK._wifstopped(stopped, true) && LK._wifstopped(stopped, false)
    @test !LK._wifstopped(continued, true) && LK._wifstopped(continued, false)
    @test !LK._wifstopped(3 << 8, true) && !LK._wifstopped(9, true)
end

@testset "sysconf/1's names (unix.c:473-500; S13RULE1I)" begin
    linux, apple = LK._confs(false), LK._confs(true)
    @test Set(last.(linux)) == union(Set(last.(apple)), Set(["avphys_pages"]))
    @test LK.confs === LK._confs(Sys.isapple())
    pagesize(t) = only(code for (code, name) in t if name == "pagesize")
    @test (pagesize(linux), pagesize(apple)) == (30, 29)
    # Apple's Libc include/unistd.h:229-233, 259, 286-287, 383
    @test Dict(name => code for (code, name) in apple) == Dict(
        "arg_max" => 1, "child_max" => 2, "clk_tck" => 3, "open_max" => 5, "pagesize" => 29,
        "phys_pages" => 200, "nprocessors_conf" => 57, "nprocessors_onln" => 58
    )
    @static if Sys.isunix()
        @test ccall(:sysconf, Clong, (Cint,), pagesize(LK.confs)) == LK.pgsize() ==
            LK.round_pages(1)
    end
end
