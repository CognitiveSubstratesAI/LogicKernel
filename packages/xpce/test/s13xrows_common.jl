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

"The rows whose digits come from a chain of calls of the C library: the distance of two colours."
const _XR_LIBM_ROWS = ("g(colour_distance)", "c(colour,call(g,distance,ok))")

"""
The calls of the C library that the rows of `_XR_LIBM_ROWS` make, each with its answer where the rows were recorded (glibc 2.39 on a
processor without FMA). glibc has other code for a processor with FMA, and a later glibc has other functions; the last digit then differs,
in swipl's own answer as in ours.
"""
const _XR_LIBM = (
    (:atan2, (-0.37845418276049037, 0.2085821333256647), -1.067076483310396),
    (:atan2, (3.976596296695334e-6, -1.4912235878530598e-5), 2.880990257934493),
    (:atan2, (3.976596296695334e-6, -9.95564877949182e-6), 2.761576755754534),
    (:atan2, (67.20319651585297, 80.09300678025028), 0.6981110687077734),
    (:atan2, (67.20319651585297, 80.20652217477021), 0.6974137724549656),
    (:atan2, (83.17932050269783, -86.18330521241188), 2.373929629438597),
    (:atan2, (83.17932050269783, -86.18346698768111), 2.373930567400737),
    (:atan2, (94.4779750536703, -21.553935928437912), 1.7950947396596577),
    (:cbrt, (0.01775658275396527,), 0.2608874151906247),
    (:cbrt, (0.10946796102238184,), 0.4783682453554584),
    (:cbrt, (0.1272245437763471,), 0.5029486352860132),
    (:cbrt, (0.2122307574140552,), 0.5964894608184407),
    (:cbrt, (0.21223075741405523,), 0.5964894608184407),
    (:cbrt, (0.21223077863713097,), 0.5964894807014222),
    (:cbrt, (0.2126729,), 0.5969033977698895),
    (:cbrt, (0.376209769903311,), 0.7218994150278782),
    (:cbrt, (0.43394994055572506,), 0.7570883169627118),
    (:cbrt, (0.7151522,), 0.8942648478689476),
    (:cbrt, (0.810159710459036,), 0.9322310141216102),
    (:cbrt, (0.9278251,), 0.9753385105543647),
    (:exp, (-2.963245248617937,), 0.05165102447750535),
    (:exp, (-38.721359387979945,), 1.5259042618496553e-17),
    (:exp, (-49.50936045917961,), 3.150343790392579e-22),
    (:exp, (-55.94592211393241,), 5.046551864267098e-25),
    (:hypot, (-1.4912235878530598e-5, 3.976596296695334e-6), 1.5433343675426472e-5),
    (:hypot, (-21.553748216377233, 94.4779750536703), 96.90537566315366),
    (:hypot, (-21.553935928437912, 94.4779750536703), 96.90541741434869),
    (:hypot, (-86.18271642053466, 83.17932050269783), 119.77587390168699),
    (:hypot, (-86.18330521241188, 83.17932050269783), 119.77629755768154),
    (:hypot, (-86.18346698768111, 83.17932050269783), 119.77641396079301),
    (:hypot, (-9.941490741738335e-6, 3.976596296695334e-6), 1.0707313214572555e-5),
    (:hypot, (-9.95564877949182e-6, 3.976596296695334e-6), 1.0720459912125413e-5),
    (:hypot, (0.13905475773318132, -0.37845418276049037), 0.4031920064896431),
    (:hypot, (0.2085821333256647, -0.37845418276049037), 0.4321273825986916),
    (:hypot, (80.09245959641115, 67.20319651585297), 104.55176567686986),
    (:hypot, (80.09300678025028, 67.20319651585297), 104.55218485067431),
    (:hypot, (80.20652217477021, 67.20319651585297), 104.63916963221878),
    (:pow, (0.5242077873803551, 2.4), 0.21223075741405523),
    (:pow, (1.0, 2.4), 1.0),
    (:sin, (-0.2894179138705397,), -0.2853943962239831),
    (:sin, (0.05408882634963913,), 0.05406245648535212),
    (:sin, (0.8379092803654119,), 0.7432460158947692),
    (:sin, (1.0320814916497842,), 0.8583687223724232),
    (:sin, (1.1675592829673485,), 0.9197956063202051),
    (:sin, (1.597923206369411e-17,), 1.597923206369411e-17),
    (:sin, (13.821164704620083,), 0.9504853920527255),
    (:sin, (16.665437061645836,), -0.8177401261146988),
    (:sin, (2.5832179002697826,), 0.5298084984262442),
    (:sin, (2.776692815301347,), 0.3568557292518231),
    (:sin, (3.1317102047267946,), 0.009882288005853666),
    (:sin, (3.2990323027265163e-22,), 3.2990323027265163e-22),
    (:sin, (4.642837024941267,), -0.9975822376381024),
    (:sin, (5.029786855004396,), -0.9500507451283723),
    (:sin, (5.095747092098439,), -0.9274138093135514),
    (:sin, (5.28473675424713e-25,), 5.28473675424713e-25),
    (:sin, (5.739821633855291,), -0.5170181294830184),
    (:sin, (6.283577129134112,), 0.0003918219444994092),
    (:sin, (6.61532029433121,), 0.32606207658742314),
    (:sin, (6.864001874228805,), 0.5487067818476227),
    (:sin, (7.3892199544574675,), 0.8939284085612943),
    (:sin, (7.929054042505148,), 0.9971833899480773),
    (:sin, (8.809289512159257,), 0.5773574052984863),
    (:sin, (9.66789540859858,), -0.24072956193022163)
)

"The calls of `_XR_LIBM` this machine's C library answers with another number."
_xr_libm_other() = [
    (f, x, c_library) for (f, x, recorded) in _XR_LIBM for
    c_library in (getfield(LK.XPCE, Symbol(:c_, f))(x...),) if c_library !== recorded
]

"""
Whether the row `key` is the KNOWN DIFFERENCE of another C library: one of `_XR_LIBM_ROWS`, on a machine where a call it makes has another
answer than where it was recorded (`other`). Then the numbers of the two answers may differ in their last digits, and nothing else may.
"""
function _xr_libm_digit(
    key::AbstractString, want::AbstractString, got::AbstractString;
    other::Bool=(!isempty(_xr_libm_other()))
)::Bool
    other && key in _XR_LIBM_ROWS || return false
    number = r"[0-9]+\.[0-9]+"
    replace(want, number => "#") == replace(got, number => "#") || return false
    values(text) = [parse(Float64, m.match) for m in eachmatch(number, text)]
    return all(((a, b),) -> isapprox(a, b; rtol=64 * eps()), zip(values(want), values(got)))
end

"""
Whether the row `key` is answered in the FIRST HOUR of the day: its sample `1` is read as the hour 1:00 of today (getdate-source.y:402-425, a
number alone), so a date made now is after it from 01:00 on and not before. It was recorded later in the day; on a run of 2 January 2027, 00:49Z, it differed.
The hour a minute ago counts too: the row may have run just before the hour ended.
"""
function _xr_first_hour(key::AbstractString, got::AbstractString; now::Float64=time())::Bool
    key == "c(date,call(s,after,ok))" && got == "date-s-after-ok-false" || return false
    return any(t -> Libc.strftime("%H", t) == "00", (now, now - 60))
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
            _xr_first_hour(key, got) || _xr_libm_digit(key, want, got)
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
            for (f, x, y) in _xr_libm_other()
                _xr_say("S13XROWS: another C library than the rows': ", f, x, " = ", y)
            end
            cd(tmp) do
                n, differ = _xr_compare(ld, out)
                @test n > 0
                @test differ == 0
            end
        end
    end
    return nothing
end
