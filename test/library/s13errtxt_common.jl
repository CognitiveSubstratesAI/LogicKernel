# ORIGINAL: the shared part of test_s13errtxt_*_swipl.jl — what a whole session of `swipl` prints for the programs of
# test_s13errtxt_swipl.in (compiler, loader, goals, threads) and test_s13errtxt_lib_swipl.in (each library of the home loaded
# alone): exit status, standard output and standard error, against swipl 11.1.0 (the .out files, s13errtxt_gen.py, 60
# programs a file, each with -q (`/q`) and without (`/v`); `+src`: what swipl prints with the libraries read from source).
# The programs of a file run in one process, a new database each; those that halt run as a program of their own.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — `swipl` runs on the default term type only.
const _ET_ROOT = dirname(dirname(@__DIR__))
const _ET_EXE = joinpath(_ET_ROOT, "bin", "swipl")
const _ET_CHUNK = 60
# seconds; library(doc_files) alone takes about 160 s where its libraries are read from source
const _ET_LIMIT = 900

_et_alarm(seconds::Int)::Nothing =
    (Sys.isunix() && ccall(:alarm, Cuint, (Cuint,), seconds); nothing)
_et_esc(s::String) = replace(s, "\\" => "\\\\", "\n" => "\\n", "\t" => "\\t", "\r" => "\\r")

# The masks of s13errtxt_gen.py `norm`.
function _et_norm(s::String, dir::String)::String
    # the banner's help line: swipl prints it where library(help) exists (boot/messages.pl); the reference build has no
    # manual, hence no such library, while the kernel's home has it
    s = replace(s, "\nFor built-in help, use ?- help(Topic). or ?- apropos(Word)." => "")
    s = replace(s, dir => "<dir>", joinpath(_ET_ROOT, "home") => "<home>",
        joinpath(pkgdir(LogicKernel)::String, "home") => "<home>")
    return replace(s, r"<home>/library/ext/[^/]+/" => "<home>/library/",
        r"_[GL]?\d+" => "_N", r"0x[0-9a-f]+" => "0xN", r"\d+\.\d+ sec" => "T sec",
        r"([Tt]hread>?[ (]+)\d+" => s"\1N")
end

"The programs of a table: (name, arguments, files)."
function _et_table(path::String)
    out = Tuple{String, Vector{String}, Vector{Pair{String, String}}}[]
    for l in eachline(path)
        if startswith(l, '=')
            push!(out, (String(SubString(l, 2)), String[], Pair{String, String}[]))
        elseif startswith(l, "#file ")
            push!(out[end][3], String(SubString(l, 7)) => "")
        elseif isempty(out[end][3])
            append!(out[end][2], String.(split(l, '\t'; keepempty=false)))
        else
            f = out[end][3]
            f[end] = f[end].first => f[end].second * l * "\n"
        end
    end
    return out
end

_et_programs() = vcat(_et_table(joinpath(@__DIR__, "test_s13errtxt_swipl.in")),
    _et_table(joinpath(@__DIR__, "test_s13errtxt_lib_swipl.in")))

# a halt while a file is loading ends the program; with `gd.halt_exit` off the load would go on
const _ET_CHILD = ("halt-", "script-", "init-goal-", "error-status-", "warning-count-")
_et_in_child(name::String)::Bool = any(p -> startswith(name, p), _ET_CHILD)

"Run one program: status, standard output and standard error as the .out file's cells."
function _et_run(name::String, args::Vector{String}, files, quiet::Bool)::String
    mktempdir() do dir
        dir = realpath(dir)
        for (n, text) in files
            write(joinpath(dir, n), text)
        end
        argv = String["swipl"]
        quiet && push!(argv, "-q")
        append!(argv, ["-f", "none", "-F", "none"])
        append!(argv, isempty(args) ? ["-t", "halt", "a.pl"] : args)
        infile, outfile, errfile = joinpath(dir, ".in"),
        joinpath(dir, ".out"),
        joinpath(dir, ".err")
        write(infile, "")
        status = -1
        thrown = ""
        env = ("HOME" => dir, "TZ" => "UTC", "LANG" => "C.UTF-8", "TERM" => "dumb")
        if _et_in_child(name)
            # (a child that counts coverage compiles the start anew: over three minutes a program on GitHub)
            julia = `$(Base.julia_cmd()) --code-coverage=none --project=$(Base.active_project()) --startup-file=no --threads=4,1`
            entry =
                "using LogicKernel; ccall(:alarm, Cuint, (Cuint,), $_ET_LIMIT); " *
                "exit(LogicKernel.start_swipl(ARGS[2:end], ARGS[1]))"
            cmd = addenv(Cmd(`$julia -e $entry -- $_ET_EXE $argv`; dir=dir), env...,
                "JULIA_DEPOT_PATH" => join(Base.DEPOT_PATH, ':'))      # HOME moves; the packages do not
            p = run(
                pipeline(ignorestatus(cmd); stdin=infile, stdout=outfile, stderr=errfile)
            )
            status = p.exitcode
        else
            _et_alarm(_ET_LIMIT)
            open(infile) do i
                open(outfile, "w") do o
                    open(errfile, "w") do e
                        redirect_stdio(; stdin=i, stdout=o, stderr=e) do
                            withenv(env...) do
                                cd(dir) do
                                    try
                                        gd, ld = LK._swipl_engine(argv, _ET_EXE)
                                        gd.halt_exit = false
                                        status = LK.main(gd, ld, argv; os_signals=false)
                                        isempty(gd.halt_exited) ||
                                            (status = gd.halt_exited[1])
                                    catch err
                                        thrown = first(sprint(showerror, err), 300)
                                    end
                                end
                            end
                        end
                    end
                end
            end
            _et_alarm(0)
        end
        cell(f) = _et_esc(_et_norm(String(read(f)), dir))
        res = string(status & 0xff, '\t', cell(outfile), '\t', cell(errfile))
        return isempty(thrown) ? res : res * "\tJULIA: " * _et_esc(thrown)
    end
end

"`a` from a little before where it and `b` first differ, 500 characters of it."
function _et_part(a::String, b::String)::String
    x, y = collect(a), collect(b)
    i = something(findfirst(j -> x[j] != y[j], 1:min(length(x), length(y))),
        min(length(x), length(y)) + 1)
    return "@" * string(i) * " " * String(x[max(1, i - 100):min(length(x), i + 400)])
end

# KNOWN DIFFERENCE: the reference build of swipl 11.1.0 has no manual and therefore no library(help) ("source_sink
# `library(help)' does not exist", status 2); the kernel's home has it. Pinned: the kernel's answer. Without autoload the library wants
# library(pce) at once: where the home has no xpce, the text is swipl 11.1.0's own for this help.pl, loaded by its path (31 December 2026).
const _ET_HELP_OFF =
    "ERROR: <home>/library/help.pl:63:\\nERROR:    source_sink `library(pce)' does not exist\\n" *
    "Warning: <home>/library/help.pl:63:\\n" *
    "Warning:    Goal (directive) failed: prolog_help:autoload(library(pce),[send/3,get/3])\\n"
function _et_known(key::String, w::String)::String
    startswith(key, "lib-help-") || return w
    startswith(key, "lib-help-off") || return "0\t\t"
    pce = isdir(joinpath(_ET_ROOT, "home", "library", "ext", "xpce"))
    return "0\t\t" *
           (endswith(key, "/v") ? "% Disabled autoloading (loaded 0 files)\\n" : "") *
           (pce ? "" : _ET_HELP_OFF)
end

# The undefined exports of a module come in the order of a hash table on both sides (pl-modul.c `undefined_export`, `module->public`), which follows
# the numbers of the atoms: swipl 11.0.4 and 11.1.0 name `nope/0` and `q/2` in one order, 11.1.2 and 11.1.3 in the other, for one file.
"Whether `got` is the text `want` of `key`; the lines of an undefined export in any order."
function _et_same(key::String, got::String, want::String)::Bool
    got == want && return true
    startswith(key, "export-undefined-") || return false
    lines(x) = sort(split(x, r"\t|\\n"))          # status, output and messages, a tab between them
    return lines(got) == lines(want)
end

"Run the programs of chunk `k`; print each differing one; return the number of differing results."
function _et_check(k::Int)::Int
    want = Dict{String, String}()
    for l in eachline(joinpath(@__DIR__, "test_s13errtxt_$(k)_swipl.out"))
        name, rest = split(l, '\t'; limit=2)
        want[name] = rest
    end
    all = _et_programs()
    programs = all[(_ET_CHUNK * (k - 1) + 1):min(_ET_CHUNK * k, length(all))]
    n = differ = 0
    for (name, args, files) in programs, (mode, quiet) in (("q", true), ("v", false))
        # the libraries of files 5, 6 and 9 without -q answered as swipl but for library(help) (GitHub, 31 December); each file has ten minutes
        # there, so the libraries run with -q only
        mode == "v" && startswith(name, "lib-") && !startswith(name, "lib-help-") &&
            continue
        key = name * "/" * mode
        println("S13ERRTXT-RUN ", key)
        flush(stdout)
        got = _et_run(name, args, files, quiet)
        n += 1
        if !_et_same(key, got, _et_known(key, want[key])) &&
            got != get(want, key * "+src", nothing)
            differ += 1
            println("DIFF ", key, "\n  want:   ", _et_part(want[key], got), "\n  kernel: ",
                _et_part(got, want[key]))
        end
    end
    println("S13ERRTXT ", k, ": ", n, " results, ", differ, " differ")
    @test differ == 0
    return differ
end
