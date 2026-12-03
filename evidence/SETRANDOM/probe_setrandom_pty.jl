# !!! RUNNING THIS IN THE WARM DAEMON KILLED THE DAEMON (run 1, probe_pty_run1.txt: the daemon DIED, no output): Julia's open(2) has no O_NOCTTY, the
# !!! pty slave becomes the process's controlling terminal and the master's close hangs the session up. Run it only in a throwaway process, never in a daemon.
# ORIGINAL: SETRANDOM-PROBE-1 (audit D-1221 (2)), R29: a character device that hands out EXACTLY 16 bytes, through the real code (no hook).
# probe_setrandom.jl's pty block (run 2) closed the master before the slave was opened: open(2) of a hung-up slave fails (EIO), so
# seed_from_dev answered false before reading. Here the master stays open and the slave is raw with VMIN=0, VTIME=1: a read() returns the
# bytes there are, or 0 after 0.1 s, so readbytes! (which reads until 128 bytes or end of file) ends after the 16 bytes.
# Run:  tools/warm.sh send evidence/SETRANDOM/probe_setrandom_pty.jl
using LogicKernel
const LK = LogicKernel
const REPO = "/home/shivaji1012/code/lk-evshard"
isdefined(Main, :LKAltTerm) || Base.include(Main, joinpath(REPO, "test", "core_lang", "alt_term.jl"))
const T3 = [LK.Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}, Main.LKAltTerm.AltTerm{false}, Main.LKAltTerm.AltTerm{true}]
function fn_text(name)
    lines = readlines(joinpath(REPO, "src/pl-arith.jl"))
    i = findfirst(l -> startswith(l, "function $name("), lines)
    return join(lines[i:findnext(==("end"), lines, i)], "\n") * "\n"
end
const SFD = fn_text("seed_from_dev")
count("if rd >= 16", SFD) == 1 || error("old occurs not once")
Base.include_string(LK, replace(SFD, "function seed_from_dev(" => "function sfd_orig2("; count = 1), "SETRANDOM:orig")
Base.include_string(LK, replace(replace(SFD, "function seed_from_dev(" => "function sfd_mut2("; count = 1), "if rd >= 16" => "if rd >= 17"; count = 1), "SETRANDOM:mut")
F(sym) = Base.invokelatest(getfield, LK, sym)
function pty16(nbytes)
    mfd = ccall(:posix_openpt, Cint, (Cint,), 2 | 256)
    mfd < 0 && return nothing
    (ccall(:grantpt, Cint, (Cint,), mfd) == 0 && ccall(:unlockpt, Cint, (Cint,), mfd) == 0) || return nothing
    name = unsafe_string(ccall(:ptsname, Cstring, (Cint,), mfd))
    sfd = ccall(:open, Cint, (Cstring, Cint), name, 2 | 256)
    buf = zeros(UInt8, 256)
    ccall(:tcgetattr, Cint, (Cint, Ptr{UInt8}), sfd, buf)
    ccall(:cfmakeraw, Cvoid, (Ptr{UInt8},), buf)
    buf[17 + 5 + 1] = 1          # c_cc[VTIME] (index 5, after c_line at byte 16): 0.1 s
    buf[17 + 6 + 1] = 0          # c_cc[VMIN]  (index 6)
    ccall(:tcsetattr, Cint, (Cint, Cint, Ptr{UInt8}), sfd, 0, buf)
    data = collect(UInt8, 1:nbytes)
    ccall(:write, Int, (Cint, Ptr{UInt8}, Csize_t), mfd, data, nbytes)
    return (name, sfd, mfd)
end
fails = 0
for T in T3, nbytes in (15, 16, 17, 128)
    for (nm, f) in (("orig", :sfd_orig2), ("mut", :sfd_mut2), ("real", :seed_from_dev))
        h = pty16(nbytes)
        h === nothing && (println("SETRANDOM-PROBE R29-PTY: no pty here"); continue)
        ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
        r = try Base.invokelatest(F(f), ld, h[1]) catch e; "threw " * first(sprint(showerror, e), 80) end
        println("SETRANDOM-PROBE R29-PTY[$(nameof(T))$(T <: LK.Term ? "" : "")]: device answers $nbytes bytes: $nm seed_from_dev = $r; state words $(length(ld.random_state))")
        ccall(:close, Cint, (Cint,), h[2]); ccall(:close, Cint, (Cint,), h[3])
    end
end
