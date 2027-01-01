# ORIGINAL: what the tests of src/msw share. XPCE.jl includes those files on Windows only; the tests put them into XPCE on every system,
# where all they hold can be loaded and what calls no Windows function can be run. NOTHING of src/msw has run on Windows yet.
"Loads the files `names` of src/msw into the module `X`, unless they are there: msw/headers.jl first."
function load_msw(X, names...)
    for (stem, seen) in
        ("headers" => :COLOR_WINDOW, "mscolour" => :S_mscolour, "mswin" => :S_mswin,
        "win_cmdline" => :wbuf, "msprocess" => :os_file_nameW,
        "msuxnt" => :with_errno_msuxnt)
        stem in ("headers", names...) || continue
        isdefined(X, seen) ||
            Base.include(X, joinpath(@__DIR__, "..", "src", "msw", stem * ".jl"))
    end
end
