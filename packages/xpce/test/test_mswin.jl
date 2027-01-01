# ORIGINAL: test of packages/xpce/src/msw/mswin.jl. The expected values are read from mswin.c, whose lines are named. Nothing here calls
# Windows: the process id, the directory, the messages, the metrics and the pipes themselves have never run.
include("booted_items.jl")
include("msw_files.jl")
load_msw(X, "mswin")

wchars(s) = transcode(Cwchar_t, s)
narrow_(v) = transcode(String, v)

@testset "texts of Windows (mswin.c:49-55)" begin
    @test X.TCHARToName(push!(wchars("abc"), 0, 'x')) == X.CtoName("abc")        # up to the 0
    @test X.TCHARToName(wchars("abc")) == X.CtoName("abc")
    @test narrow_(filter(!iszero, X.nameToTCHAR(X.CtoName("a b")))) == "a b"
end

@testset "DllMain; DIVERGES: nothing calls it (mswin.c:65-78)" begin
    @test X.S_mswin.ThePceHInstance == C_NULL && X.S_mswin.ThePceThread == 0
    @test X.DllMain(Ptr{Cvoid}(5), X.DLL_THREAD_ATTACH, C_NULL) &&
        X.S_mswin.ThePceHInstance == C_NULL
    @test X.DllMain(Ptr{Cvoid}(5), X.DLL_PROCESS_ATTACH, C_NULL) &&
        X.S_mswin.ThePceHInstance == Ptr{Cvoid}(5)
    X.S_mswin.ThePceHInstance = C_NULL
end

@testset "the path of ws_appdata (mswin.c:96-112)" begin
    buf = push!(wchars("C:\\Users\\me\\Roaming"), 0, 'x')
    @test narrow_(X.appdata_mswin(buf, "xpce")) == "C:/Users/me/Roaming/xpce"
    @test narrow_(X.appdata_mswin(buf, nothing)) == "C:/Users/me/Roaming"
end

@testset "the message of an error (mswin.c:148-155 of 11.0.4, c1de7c73d)" begin
    none = zeros(Cwchar_t, 8)
    @test narrow_(X.message_mswin(none, 0, 0x00000005)) == "Windows error 5"
    @test narrow_(X.message_mswin(none, 0, 0xffffffff)) == "Windows error -1"         # %d
    text(s) = narrow_(X.message_mswin(push!(wchars(s), 0, 'x'), length(s), 2))
    @test text("Access is denied.\r\n") == "Access is denied"
    @test text("%1 is not a file. Really. \r\n") == "%1 is not a file. Really"        # only at the end
    @test text(".\r\n") == ""
end

@testset "names of pipes (mswin.c:210-211)" begin
    n = @atomic X.S_mswin.pipe_gensym
    @test X.pipe_name_mswin(UInt32(77)) == "\\\\.\\Pipe\\anon.77.$(n + 1)"
    @test X.pipe_name_mswin(0xffffffff) == "\\\\.\\Pipe\\anon.4294967295.$(n + 2)"
end
