# ORIGINAL: the shared part of test_s13xrows_*_swipl.jl: the rows of s13xrows_rows.pl on the kernel against swipl 11.1.0 with xpce.
# A line of an .out file is `key<TAB>answer`; s13xrows_gen.py wrote them on the reference. One xpce a process: one file a process.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel

include(joinpath(@__DIR__, "upstream_tests.jl"))     # LK, UP_T, UP_DRIVER, up_missing, _pk_holds

_xr_say(parts...) = (println(stderr, parts...); flush(stderr))

"Our answer of the row `key`: the atom of row/2, or what stopped it."
function _xr_row(ld, key::AbstractString)::String
    g = LK.mk_expr(
        UP_T,
        UP_T[
            lk_sym(UP_T, :s13x_row),
            lk_sym(UP_T, Symbol(key)),
            lk_var(UP_T, UInt64(1))
        ]
    )
    try
        for a in LK.query_answers(ld, g)
            return String(lk_name(LK.child(a, 3)))
        end
    catch e
        e isa InterruptException && rethrow()
        return string("JULIA ", typeof(e), " ", first(sprint(showerror, e), 200))
    end
    return "NOANSWER"
end

"""
Whether `got` is a KNOWN DIFFERENCE of a slot of alien type: xpce answers the memory word at the slot's place, which is an address in C
and a cell of ours here, so both are some integer. `want` names the address, or it is the one row below.
"""
function _xr_memory_word(want::AbstractString, got::AbstractString)::Bool
    m = match(r"^([a-z_]+-slot\([a-z_]+,ok\()address\)\)$", want)
    # graphics.h: `int selection_depth, selection_dirty` share one word, so the slot after them is read behind the object's end
    head = if m !== nothing
        m[1]
    elseif want == "list_browser-slot(selection_before,ok(0))"
        "list_browser-slot(selection_before,ok("
    else
        return false
    end
    return startswith(got, head) &&
           occursin(r"^[0-9]+\)\)$", SubString(got, ncodeunits(head) + 1))
end

"""
Whether the row `key` is the KNOWN DIFFERENCE where C reads behind an object. The row hands show_pullright_menu a menu_item whose
popup is @nil: popup.c:405 reads `mi->popup->members` behind the constant, takes the foreign word for a chain with members, and
area_menu_item() then divides by zero (menu.c:189-193): signal(fpe,8). Our read of a slot that is not there is a BoundsError.
"""
_xr_behind_object(key::AbstractString, got::AbstractString)::Bool =
    key == "c(popup,call(s,show_pullright_menu,wrong))" &&
    startswith(got, "JULIA BoundsError ")

"The rows whose digits come from the C library's cbrt(): the distance of two colours."
const _XR_CBRT = ("g(colour_distance)", "c(colour,call(g,distance,ok))")

"""
Whether the row `key` is the KNOWN DIFFERENCE of another C library. The rows were recorded with glibc 2.39, whose cbrt(27) is
3.0000000000000004; later ones round it to 3 (`exact`), and swipl's own answer there ends in another digit too. Then the numbers of
the two answers may differ by a few units in the last place, and by nothing else.
"""
function _xr_cbrt_digit(
    key::AbstractString, want::AbstractString, got::AbstractString;
    exact::Bool=LK.XPCE.c_cbrt(27.0) == 3.0
)::Bool
    exact && key in _XR_CBRT || return false
    number = r"[0-9]+\.[0-9]+"
    replace(want, number => "#") == replace(got, number => "#") || return false
    values(text) = [parse(Float64, m.match) for m in eachmatch(number, text)]
    return all(((a, b),) -> isapprox(a, b; rtol=8 * eps()), zip(values(want), values(got)))
end

"""
Run the rows of `file` in the order they stand and print each differing one at once, so that a row that ends or blocks the process
leaves the report of the rows before it. Returns (rows, differing rows); the known differences are counted apart and said at the end.
"""
function _xr_compare(ld, file::String)::Tuple{Int, Int}
    n = differ = known = 0
    for line in eachline(file)
        key, want = split(line, '\t'; limit=2)
        got = _xr_row(ld, key)
        n += 1
        if got != want && (
            _xr_memory_word(want, got) || _xr_behind_object(key, got) ||
            _xr_cbrt_digit(key, want, got)
        )
            known += 1
        elseif got != want
            differ += 1
            _xr_say(
                "DIFF ", key, "\n  swipl ", first(want, 300), "\n  ours  ", first(got, 300)
            )
        end
        n % 100 == 0 && _xr_say("S13XROWS: ", n, " rows done, ", differ, " differ")
    end
    _xr_say(
        "S13XROWS: ", n, " rows, ", differ, " differ, ", known, " known differences"
    )
    return n, differ
end

"Start library(pce) in a fresh database, load the rows program and require that no row of `name`'s .out file differs."
function _xr_check(name::String)::Nothing
    missing_ = up_missing()
    if !isempty(missing_)
        @info "rows of xpce skipped: not on this system: $(join(missing_, ", "))"
        @test_skip isempty(missing_)
        return nothing
    end
    out = joinpath(@__DIR__, name * ".out")
    mktempdir() do tmp
        withenv("SDL_VIDEODRIVER" => "dummy", "XDG_CONFIG_HOME" => tmp, "TZ" => "UTC") do
            gd = LK.PL_global_data{UP_T}()
            gd.halt_exit = false
            ld = LK.PL_local_data{UP_T}(gd)
            driver = joinpath(tmp, "s13x_driver.pl")
            rows = joinpath(@__DIR__, "s13xrows_rows.pl")
            write(
                driver,
                UP_DRIVER * """
                :- use_module('$rows', []).
                s13x_row(Key, Line) :- s13xrows_rows:row(Key, Line).
                % not up_has_pce: it imports library(pce) into user, whose operator `@` then changes what is written
                s13x_has_pce :- current_prolog_flag(xpce, true).
                """
            )
            st, ball = LK.load_file!(gd, ld, driver)
            @test st === :ok && ball === nothing
            started = _pk_holds(ld, UP_T, lk_sym(UP_T, :s13x_has_pce))
            @test started
            started || return nothing
            # The rows were recorded on a swipl built without FFmpeg, which has no video backend; a machine that has it (sdl/headers.jl
            # HAVE_VIDEO) would answer the calls of class video with success. sdlvideo.jl:187-191 reads this flag.
            LK.XPCE.S_sdlvideo.have_video = false
            cd(tmp) do
                n, differ = _xr_compare(ld, out)
                @test n > 0
                @test differ == 0
            end
        end
    end
    return nothing
end
