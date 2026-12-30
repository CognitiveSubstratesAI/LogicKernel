# ORIGINAL: no swipl-devel counterpart — the system image of the kernel (S13SYSIMG; docs/architecture.md "The system image"). Upstream's
# nearest thing is the saved state (library/qsave.pl): that holds Prolog clauses, this holds Julia's compiled methods.
#
#   tools/julia_pin.sh run julia --startup-file=no tools/build_sysimage.jl [options]
#     --cpu-target T    native (default: this machine only), sysimage (the targets of Julia's own image, for a file that is passed on),
#                       `portable` (PackageCompiler's `default_app_cpu_target()`: a baseline for every processor of the architecture,
#                       with faster clones for the newer ones), or a list as `julia --cpu-target` takes it
#     --no-workload     do not trace the starts of tools/sysimage/cases.tsv: only what the package's own precompile workload compiled
#
# It builds the image of the commit that is checked out into <dir>/<commit>/ (<dir>: tools/sysimage/image.sh dir):
#     LogicKernel.so    the image                    Manifest.toml   the versions of the dependencies in it
#     image.info        `key=value`: commit, inputs, clean, checkout, cpu (tools/sysimage/image.sh facts), julia, cpu_target, workload,
#                       packagecompiler, size_bytes, seconds, built_at
# The folder is written as <commit>.part and renamed at the end, so a build that was stopped leaves no image.
# REFUSED (exit 7): another Julia than tools/WARM_JULIA_VERSION; (exit 1): changes in src/, packages/ or Project.toml that are not
# committed, as the folder's name would be untrue; an image of this commit that is there already (remove the folder first).
# The environment is tools/sysimage/Project.toml. A C compiler (gcc or clang) must be on the machine (PackageCompiler).

const _SI_ROOT = realpath(joinpath(@__DIR__, ".."))
const _SI_ENV = joinpath(@__DIR__, "sysimage")
const _SI_SH = joinpath(_SI_ENV, "image.sh")

"Say why nothing is built and end the process."
function _si_refuse(why::String, status::Int)::Union{}
    println(stderr, "build_sysimage: REFUSED — ", why)
    exit(status)
end

"The pinned version, the `X.Y.Z` of tools/WARM_JULIA_VERSION."
function _si_pin()::VersionNumber
    m = match(
        r"^\s*(\d+\.\d+\.\d+)"m, read(joinpath(@__DIR__, "WARM_JULIA_VERSION"), String)
    )
    m === nothing && _si_refuse("tools/WARM_JULIA_VERSION holds no version", 7)
    return VersionNumber(m.captures[1]::SubString{String})
end

"The command line: the processor target and whether the workload is traced."
function _si_options(args::Vector{String})::Tuple{String, Bool}
    cpu, workload = "native", true
    i = 1
    while i <= length(args)
        if args[i] == "--no-workload"
            workload = false
        elseif args[i] == "--cpu-target" && i < length(args)
            i += 1
            cpu = args[i]
        else
            _si_refuse("unknown argument $(args[i]) (--cpu-target T, --no-workload)", 64)
        end
        i += 1
    end
    return cpu, workload
end

# before PackageCompiler is loaded: another Julia must not touch the environment's manifest
VERSION == _si_pin() ||
    _si_refuse(
        "this is Julia $VERSION, the pin is $(_si_pin()) (tools/julia_pin.sh run julia ...)",
        7
    )
const _SI_CPU, _SI_WORKLOAD = _si_options(ARGS)

"The `key=value` lines tools/sysimage/image.sh prints for this checkout."
_si_facts()::String = read(`bash $_SI_SH facts`, String)
"The value of `key` in such lines."
function _si_value(facts::String, key::String)::String
    for line in eachsplit(facts, '\n')
        startswith(line, key * "=") && return String(line[(ncodeunits(key) + 2):end])
    end
    return _si_refuse("tools/sysimage/image.sh facts gave no $key", 1)
end

const _SI_FACTS = _si_facts()
_si_value(_SI_FACTS, "clean") == "yes" ||
    _si_refuse("src/, packages/ or Project.toml has changes that are not committed", 1)
const _SI_COMMIT = _si_value(_SI_FACTS, "commit")
const _SI_DIR = joinpath(readchomp(`bash $_SI_SH dir`), _SI_COMMIT)
ispath(_SI_DIR) && _si_refuse("$_SI_DIR is there already", 1)

import Pkg
Pkg.activate(_SI_ENV)
Pkg.instantiate()
using PackageCompiler: PackageCompiler, create_sysimage

"A start of tools/sysimage/cases.tsv: the arguments and standard input, and what swipl answers."
struct _SiCase
    name::String
    args::Vector{String}
    input::String
    output::String
    message::String
end

"The rows of tools/sysimage/cases.tsv."
function _si_cases()::Vector{_SiCase}
    cases = _SiCase[]
    text(x) = x == "-" ? "" : replace(x, "\\n" => "\n")
    for line in eachline(joinpath(_SI_ENV, "cases.tsv"))
        startswith(line, '#') && continue
        name, args, input, output, message = split(line, '\t')
        push!(
            cases,
            _SiCase(
                name,
                split(replace(args, "{dir}" => _SI_ENV), ' '),
                text(input),
                text(output),
                text(message)
            )
        )
    end
    return cases
end

"""
Write the program PackageCompiler runs under `--trace-compile` for the start `c`, in `dir`: the standard streams are files, then
tools/sysimage/start.jl as the start script runs it. Each start has a process of its own, as `halt` ends the process.
"""
function _si_trace_file(dir::String, c::_SiCase)::String
    write(joinpath(dir, c.name * ".in"), c.input)
    path = joinpath(dir, c.name * ".jl")
    write(
        path,
        """
        redirect_stdin(open($(repr(joinpath(dir, c.name * ".in")))))
        redirect_stdout(open($(repr(joinpath(dir, c.name * ".out"))), "w"))
        redirect_stderr(open($(repr(joinpath(dir, c.name * ".err"))), "w"))
        atexit(() -> (flush(stdout); flush(stderr)))
        append!(empty!(ARGS), $(repr(c.args)))
        include($(repr(joinpath(_SI_ENV, "start.jl"))))
        """
    )
    return path
end

"""
Write the program that runs after the traced starts `cases`, before the image is made: it raises, and with it the build, unless each
start answered as swipl does.
"""
function _si_check_file(dir::String, cases::Vector{_SiCase})::String
    rows = [(joinpath(dir, c.name), c.output, c.message) for c in cases]
    path = joinpath(dir, "check.jl")
    write(
        path,
        """
        for (file, output, message) in $(repr(rows))
            out, err = read(file * ".out", String), read(file * ".err", String)
            good = out == output && (isempty(message) ? isempty(err) : occursin(message, err))
            good || error("the start ", file, " answered\\n", out, "\\nand on standard error\\n", err)
        end
        """
    )
    return path
end

"Build the image into `part`; the seconds it took."
function _si_build(part::String)::Float64
    # the home tree the workload boots from (the links only; tools/build_home.jl)
    run(`$(Base.julia_cmd()) --startup-file=no $(joinpath(@__DIR__, "build_home.jl"))`)
    dir = mktempdir()
    programs = String[]
    if _SI_WORKLOAD
        cases = _si_cases()
        append!(programs, [_si_trace_file(dir, c) for c in cases])
        push!(programs, _si_check_file(dir, cases))
    end
    cpu = _SI_CPU == "portable" ? PackageCompiler.default_app_cpu_target() : _SI_CPU
    t0 = time()
    create_sysimage(
        ["LogicKernel"];
        sysimage_path=joinpath(part, "LogicKernel.so"),
        project=_SI_ROOT,
        incremental=true,                      # on Julia's own image: its compiled Base stays
        cpu_target=cpu,
        precompile_execution_file=programs,
        import_into_main=false,                # `Main` as in a start without the image
        show_timing=true
    )
    return time() - t0
end

function _si_main()::Nothing
    part = _SI_DIR * ".part"
    rm(part; recursive=true, force=true)       # what a stopped build of this commit left
    mkpath(part)
    seconds = _si_build(part)
    # the build is long: the checkout must still be the one the folder is named by
    _si_facts() == _SI_FACTS ||
        _si_refuse("the checkout changed during the build; $part is left", 1)
    cp(joinpath(_SI_ROOT, "Manifest.toml"), joinpath(part, "Manifest.toml"))
    size = filesize(joinpath(part, "LogicKernel.so"))
    open(joinpath(part, "image.info"), "w") do io
        print(io, _SI_FACTS)
        println(io, "julia=", VERSION)
        println(
            io,
            "cpu_target=",
            _SI_CPU == "portable" ? PackageCompiler.default_app_cpu_target() : _SI_CPU
        )
        println(io, "workload=", _SI_WORKLOAD ? "yes" : "no")
        println(io, "packagecompiler=", pkgversion(PackageCompiler))
        println(io, "size_bytes=", size)
        println(io, "seconds=", round(Int, seconds))
        println(io, "built_at=", readchomp(`date -u +%Y-%m-%dT%H:%M:%SZ`))
    end
    mv(part, _SI_DIR)
    println("build_sysimage: ", _SI_DIR)
    print(read(joinpath(_SI_DIR, "image.info"), String))
    return nothing
end

_si_main()
