# ORIGINAL: the choice of bin/swipl between a system image and none (S13SYSIMG); no swipl-devel counterpart.
# test/test_sysimage_tool.jl — nothing is built and no kernel is started: the scripts are copied into a small git repository of
# their own, the image is a file of a few bytes, and `julia` is a shell script that prints the arguments it was given.
# An image that does not fit must never be used: `using LogicKernel` would answer the image's module and not look at src/.
using Test
using LogicKernel: LogicKernel

const _SYSI_TOOLS = joinpath(@__DIR__, "..", "tools")
const _SYSI_IMAGE = "eleven byte"

"Run git in `root`, away from the machine's own configuration."
_sysi_git(root::String, args::Vector{String}) = run(
    pipeline(
        `git -C $root -c user.name=test -c user.email=test@example.com -c core.hooksPath=/dev/null $args`;
        stdout=devnull
    )
)

"A repository with the scripts, one source file and the `julia` that prints its arguments; answers its folder."
function _sysi_repo(dir::String)::String
    root = joinpath(realpath(dir), "checkout")
    foreach(
        d -> mkpath(joinpath(root, d)),
        ["src", "packages", "docs", "tools/sysimage", "home/boot", "bin", "fake"]
    )
    cp(
        joinpath(_SYSI_TOOLS, "sysimage", "image.sh"),
        joinpath(root, "tools", "sysimage", "image.sh")
    )
    cp(joinpath(_SYSI_TOOLS, "..", "bin", "swipl"), joinpath(root, "bin", "swipl"))
    write(joinpath(root, "tools", "WARM_JULIA_VERSION"), "1.13.5\n")
    write(joinpath(root, ".gitignore"), "/.sysimage/\n/home/\n/fake/\n/Manifest.toml\n")
    write(joinpath(root, "Project.toml"), "name = \"Fake\"\n")
    write(joinpath(root, "Manifest.toml"), "")
    write(joinpath(root, "src", "pl-main.jl"), "")         # bin/swipl knows the project by it
    write(joinpath(root, "src", "a.jl"), "a = 1\n")
    write(joinpath(root, "packages", "b.jl"), "b = 1\n")
    write(joinpath(root, "docs", "c.md"), "c\n")
    write(joinpath(root, "home", "boot", "init.pl"), "")
    julia = joinpath(root, "fake", "julia")
    write(
        julia,
        "#!/bin/sh\n[ \"\$1\" = --version ] && { echo \"julia version \$FAKE_JULIA\"; exit 0; }\nprintf '%s\\n' \"\$@\"\n"
    )
    chmod(julia, 0o755)
    _sysi_git(root, ["init", "-q"])
    _sysi_commit(root, "first")
    return root
end

"Commit everything in `root`; the commit."
function _sysi_commit(root::String, message::String)::String
    _sysi_git(root, ["add", "-A"])
    _sysi_git(root, ["commit", "-q", "-m", message])
    return readchomp(`git -C $root rev-parse HEAD`)
end

"""
An image of the commit in `root`, as tools/build_sysimage.jl leaves one: the lines of `image.sh facts`, then its own. `change`: lines
that replace the recorded ones. Answers the image's path.
"""
function _sysi_image(
    root::String, change::Dict{String, String}=Dict{String, String}()
)::String
    facts = readlines(`bash $(joinpath(root, "tools", "sysimage", "image.sh")) facts`)
    commit = only(l[8:end] for l in facts if startswith(l, "commit="))
    lines = [
        facts; "julia=1.13.5"; "cpu_target=native"; "size_bytes=$(ncodeunits(_SYSI_IMAGE))"
    ]
    keys_ = [String(first(split(l, '='))) for l in lines]
    @test issubset(keys(change), keys_)              # a misspelt key would change nothing
    dir = mkpath(joinpath(root, ".sysimage", commit))
    write(
        joinpath(dir, "image.info"),
        join(
            [haskey(change, k) ? "$k=$(change[k])" : l for (k, l) in zip(keys_, lines)] .*
            "\n"
        )
    )
    write(joinpath(dir, "LogicKernel.so"), _SYSI_IMAGE)
    return joinpath(dir, "LogicKernel.so")
end

"Start `-g main x.pl` in `root` under Julia `version`: (the image `julia` was given or `nothing`, standard error)."
function _sysi_start(
    root::String; version::String="1.13.5",
    vars::Vector{Pair{String, String}}=Pair{String, String}[]
)::Tuple{Union{Nothing, String}, String}
    out, err = IOBuffer(), IOBuffer()
    start = joinpath(root, "bin", "swipl")
    julia = joinpath(root, "fake", "julia")
    cmd = addenv(
        `$start -g main x.pl`, "LOGICKERNEL_JULIA" => julia, "FAKE_JULIA" => version,
        vars...
    )
    run(pipeline(cmd; stdout=out, stderr=err))
    args = split(String(take!(out)), '\n'; keepempty=false)
    @test last(args, 3) == ["-g", "main", "x.pl"]          # the arguments go on unchanged
    at = findfirst(startswith("--sysimage="), args)
    image = at === nothing ? nothing : String(chopprefix(args[at], "--sysimage="))
    return image, String(take!(err))
end

# variables of the machine that would change what the copied bin/swipl and image.sh do
const _SYSI_VARS = [
    "LOGICKERNEL_SYSIMAGE" => nothing, "LOGICKERNEL_SYSIMAGE_DIR" => nothing,
    "LOGICKERNEL_JULIA_FLAGS" => nothing, "GIT_DIR" => nothing,
    "GIT_WORK_TREE" => nothing, "GIT_INDEX_FILE" => nothing
]

const _SYSI_SAY = ["LOGICKERNEL_SYSIMAGE" => "say"]

# Linux only: the image is built and offered there (bin/swipl, image.sh and these fake programs are shell scripts)
Sys.islinux() && withenv(_SYSI_VARS...) do
    @testset "bin/swipl uses the image that fits" begin
        mktempdir() do dir
            root = _sysi_repo(dir)
            image = _sysi_image(root)
            @test _sysi_start(root) == (image, "")
            args, err = _sysi_start(root; vars=_SYSI_SAY)
            @test args == image && occursin("starting with the system image $image", err)
            # a commit that changes no source keeps the image
            write(joinpath(root, "docs", "c.md"), "d\n")
            _sysi_commit(root, "docs")
            @test first(_sysi_start(root)) == image
            # and with images of other sources beside it, the one that fits is found
            write(joinpath(root, "src", "a.jl"), "a = 2\n")
            _sysi_commit(root, "source")
            second = _sysi_image(root)
            @test second != image
            @test first(_sysi_start(root)) == second
            # another folder of images; the switch that asks for none
            other = joinpath(realpath(dir), "images")
            mv(joinpath(root, ".sysimage"), other)
            @test _sysi_start(root) == (nothing, "")
            @test occursin(
                "no folder of system images", last(_sysi_start(root; vars=_SYSI_SAY))
            )
            moved = joinpath(other, relpath(second, joinpath(root, ".sysimage")))
            there = ["LOGICKERNEL_SYSIMAGE_DIR" => other]
            @test first(_sysi_start(root; vars=there)) == moved
            @test _sysi_start(root; vars=[there; "LOGICKERNEL_SYSIMAGE" => "off"]) ==
                (nothing, "")
        end
    end

    @testset "bin/swipl starts without an image that does not fit, and says why when asked" begin
        rows = [
            ("julia", "1.13.4", "built with Julia 1.13.4, this is 1.13.5"),
            ("inputs", "0:0:0", "built from other sources"),
            ("cpu", "0", "processor of another machine"),
            ("size_bytes", "12", "not of the recorded size")
        ]
        for (key, value, why) in rows
            mktempdir() do dir
                root = _sysi_repo(dir)
                _sysi_image(root, Dict(key => value))
                @test _sysi_start(root) == (nothing, "")
                args, err = _sysi_start(root; vars=_SYSI_SAY)
                @test args === nothing
                @test occursin(why, err)
            end
        end
        mktempdir() do dir
            root = _sysi_repo(dir)
            mkpath(joinpath(root, ".sysimage"))
            @test occursin("there is no image", last(_sysi_start(root; vars=_SYSI_SAY)))
            # an image for more than one processor is not tied to the machine that built it
            image = _sysi_image(root, Dict("cpu" => "0", "cpu_target" => "generic;haswell"))
            @test first(_sysi_start(root)) == image
            # the running Julia is another one
            args, err = _sysi_start(root; version="1.13.6", vars=_SYSI_SAY)
            @test args === nothing
            @test occursin("built with Julia 1.13.5, this is 1.13.6", err)
            # sources that are not committed: changed, then a new file
            write(joinpath(root, "src", "a.jl"), "a = 3\n")
            args, err = _sysi_start(root; vars=_SYSI_SAY)
            @test args === nothing
            @test occursin("not committed", err)
            write(joinpath(root, "src", "a.jl"), "a = 1\n")
            @test first(_sysi_start(root)) == image
            write(joinpath(root, "packages", "new.jl"), "")
            @test first(_sysi_start(root)) === nothing
            rm(joinpath(root, "packages", "new.jl"))
            # a build that was stopped
            mv(dirname(image), dirname(image) * ".part")
            @test first(_sysi_start(root)) === nothing
        end
    end
end

"Run tools/sysimage/check_image.py over a file holding `content`: (its status, what it says)."
function _sysi_check(content::String; secret::String="")::Tuple{Int, String}
    mktempdir() do dir
        file = joinpath(dir, "image")
        write(file, content)
        out = IOBuffer()
        script = joinpath(_SYSI_TOOLS, "sysimage", "check_image.py")
        cmd = addenv(
            `python3 -I $script --forbid /home/build --allow /home/build/checkout $file`,
            "LK_SECRET" => secret
        )
        p = run(pipeline(ignorestatus(cmd); stdout=out))
        return p.exitcode, String(take!(out))
    end
end

Sys.islinux() &&
    @testset "check_image.py finds credentials and paths of the build machine" begin
        @test first(
            _sysi_check("\0/home/build/checkout/src/a.jl\0/home/user/b\0/home/builder/c")
        ) == 0
        status, said = _sysi_check("\0/home/build/.netrc\0")
        @test status == 1 && occursin("the path /home/build/.netrc", said)
        token = "ghp_" * "a1"^18                               # made here: no token stands in this file
        status, said = _sysi_check("x\0$token\0")
        @test status == 1 && occursin("a GitHub token", said) && !occursin(token, said)
        status, said = _sysi_check("x\0hidden-value\0"; secret="hidden-value")
        @test status == 1 && occursin("the value of LK_SECRET", said) &&
            !occursin("hidden-value", said)
    end

@testset "the package directory is that of the project that runs, not the one it was compiled in" begin
    mktempdir() do dir
        project = joinpath(dir, "Project.toml")
        @test LogicKernel._package_dir(nothing, "/built") == "/built"
        @test LogicKernel._package_dir(project, "/built") == "/built"   # another project
        mkpath(joinpath(dir, "src"))
        write(joinpath(dir, "src", "LogicKernel.jl"), "")
        @test LogicKernel._package_dir(project, "/built") == dir
    end
    @test isfile(joinpath(LogicKernel._package_dir(), "src", "LogicKernel.jl"))
end

@testset "the build environment names one version of each package, and LogicKernel does not depend on it" begin
    sections = Dict{String, Dict{String, String}}()
    at = ""
    for line in eachline(joinpath(_SYSI_TOOLS, "sysimage", "Project.toml"))
        if startswith(line, '[')
            at = String(strip(line, ['[', ']']))
            sections[at] = Dict{String, String}()
        elseif at != ""
            m = match(r"^(\w+) = \"(.*)\"$", line)
            m === nothing || (sections[at][m[1]] = m[2])
        end
    end
    @test haskey(sections["deps"], "PackageCompiler")
    for d in keys(sections["deps"])
        @test occursin(r"^=\d+\.\d+\.\d+$", get(sections["compat"], d, ""))
    end
    own = read(joinpath(@__DIR__, "..", "Project.toml"), String)
    @test !occursin("PackageCompiler", own)
end
