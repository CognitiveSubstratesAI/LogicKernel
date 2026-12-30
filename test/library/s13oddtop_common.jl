# ORIGINAL: the shared part of test_s13oddtop_*_swipl.jl — whole sessions of the command `swipl`: what it writes on standard
# output and standard error, and its exit status, for the arguments and the input lines of test_s13oddtop_K_swipl.in, against
# swipl 11.1.0 (the .out files, s13oddtop_gen.py: one swipl process a session, two runs compared). The kernel runs every
# session of a file in one process: a new database each, the standard streams redirected to files, `gd.halt_exit` off.
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — `swipl` runs on the default term type only.
const _OT_ROOT = dirname(dirname(@__DIR__))
const _OT_EXE = joinpath(_OT_ROOT, "bin", "swipl")
const _OT_BASE = String["swipl", "-q", "-f", "none", "-F", "none"]

_ot_esc(s::String) = replace(s, "\\" => "\\\\", "\n" => "\\n", "\t" => "\\t", "\r" => "\\r")
_ot_norm(s::String, dir::String) =
    replace(
        replace(
            replace(s, dir => "<dir>", joinpath(_OT_ROOT, "home") => "<home>",
                joinpath(pkgdir(LogicKernel)::String, "home") => "<home>",
                _OT_ROOT => "<root>"),
            r"_[G_L]?\d+" => "_N"), r"0x[0-9a-f]+" => "0xN")

"The sessions of chunk `k`: (name, arguments, input lines)."
function _ot_sessions(k::Int)
    out = Tuple{String, Vector{String}, Vector{String}}[]
    for l in eachline(joinpath(@__DIR__, "test_s13oddtop_$(k)_swipl.in"))
        if startswith(l, '=')
            cells = String.(split(SubString(l, 2), '\t'))
            push!(out, (cells[1], String[c for c in cells[2:end] if !isempty(c)], String[]))
        else
            push!(out[end][3], String(SubString(l, 2)))
        end
    end
    return out
end

"Run one session in this process: status, standard output and standard error as the .out file's cells."
function _ot_session(name::String, args::Vector{String}, lines::Vector{String})::String
    mktempdir() do dir
        dir = realpath(dir)
        text = lines
        if startswith(name, "script")
            cut = findfirst(==("#input"), lines)::Int
            write(joinpath(dir, "s.pl"), join(l * "\n" for l in lines[2:(cut - 1)]))
            text = lines[(cut + 1):end]
        end
        infile, outfile, errfile = joinpath(dir, ".in"),
        joinpath(dir, ".out"),
        joinpath(dir, ".err")
        write(infile, join(l * "\n" for l in text))
        status = -1
        thrown = ""
        open(infile) do i
            open(outfile, "w") do o
                open(errfile, "w") do e
                    redirect_stdio(; stdin=i, stdout=o, stderr=e) do
                        withenv("HOME" => dir, "LANG" => "C.UTF-8", "TERM" => "dumb") do
                            cd(dir) do
                                try
                                    argv = String[_OT_BASE; args]
                                    gd, ld = LK._swipl_engine(argv, _OT_EXE)
                                    gd.halt_exit = false
                                    status = LK.main(gd, ld, argv; os_signals=false)
                                    isempty(gd.halt_exited) || (status = gd.halt_exited[1])
                                catch err
                                    thrown = first(sprint(showerror, err), 300)
                                end
                            end
                        end
                    end
                end
            end
        end
        cell(f) = _ot_esc(_ot_norm(String(read(f)), dir))
        res = string(status & 0xff, '\t', cell(outfile), '\t', cell(errfile))
        return isempty(thrown) ? res : res * "\tJULIA: " * _ot_esc(thrown)
    end
end

"`a` from a little before where it and `b` first differ, 900 characters of it."
function _ot_part(a::String, b::String)::String
    x, y = collect(a), collect(b)
    i = something(
        findfirst(j -> x[j] != y[j], 1:min(length(x), length(y))),
        min(length(x), length(y)) + 1
    )
    return "@" * string(i) * " " * String(x[max(1, i - 200):min(length(x), i + 700)])
end

# A `halt` that comes while a goal is running (the tracer's `e`, `halt/1` inside a break) ends the program. With `gd.halt_exit`
# off the call returns and the goal goes on, so these sessions run `swipl` as a program of its own.
const _OT_CHILD = ("trace-18", "halt-58")

"Run one session as a process of its own, as `bin/swipl` starts it: the same three cells."
function _ot_child(args::Vector{String}, lines::Vector{String})::String
    mktempdir() do dir
        dir = realpath(dir)
        infile, outfile, errfile = joinpath(dir, ".in"),
        joinpath(dir, ".out"),
        joinpath(dir, ".err")
        write(infile, join(l * "\n" for l in lines))
        julia = `$(Base.julia_cmd()) --project=$(Base.active_project()) --startup-file=no --threads=4,1`
        entry = "using LogicKernel; exit(LogicKernel.start_swipl(ARGS[2:end], ARGS[1]))"
        cmd = `$julia -e $entry -- $_OT_EXE $(_OT_BASE) $args`
        cmd = addenv(Cmd(cmd; dir=dir), "HOME" => dir, "LANG" => "C.UTF-8",
            "TERM" => "dumb",
            "JULIA_DEPOT_PATH" => join(Base.DEPOT_PATH, ':'))          # HOME moves; the packages do not
        p = run(pipeline(ignorestatus(cmd); stdin=infile, stdout=outfile, stderr=errfile))
        cell(f) = _ot_esc(_ot_norm(String(read(f)), dir))
        return string(p.exitcode, '\t', cell(outfile), '\t', cell(errfile))
    end
end

"""
Run the sessions of chunk `k` in order and compare as they come: the first 60 differing sessions are printed with their
input, swipl's result and the kernel's; one progress line every 20 sessions. Returns the number of differing sessions.
"""
function _ot_check(k::Int; from::Int=1, to::Int=typemax(Int))
    want = Dict{String, String}()
    for l in eachline(joinpath(@__DIR__, "test_s13oddtop_$(k)_swipl.out"))
        name, rest = split(l, '\t'; limit=2)
        want[name] = rest
    end
    sessions = _ot_sessions(k)
    @test length(sessions) == length(want)
    differ = 0
    for (i, (name, args, lines)) in enumerate(sessions)
        w = want[name]
        w in ("unstable", "timeout") && continue
        from <= i <= to || continue
        println("S13ODDTOP-RUN ", name)
        flush(stdout)
        got = name in _OT_CHILD ? _ot_child(args, lines) : _ot_session(name, args, lines)
        if got != w
            differ += 1
            differ <= 60 &&
                println("DIFF ", name, " args=", args, " in=", first(repr(lines), 300),
                    "\n  want:   ", _ot_part(w, got), "\n  kernel: ", _ot_part(got, w))
        end
        i % 20 == 0 && println("S13ODDTOP ", k, ": ", i, " sessions, ", differ, " differ")
    end
    @test differ == 0
    return differ
end
