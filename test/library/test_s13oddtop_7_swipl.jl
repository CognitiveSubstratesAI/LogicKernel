# ORIGINAL: print_message/2's text of every message head of boot/messages.pl (s13oddtop_msg_terms.pl, written by
# s13oddtop_msg_gen.pl) with ordinary and unusual arguments, against swipl 11.1.0.
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OM = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_om_norm(s::String) = replace(
    replace(s, joinpath(dirname(dirname(@__DIR__)), "home") => "<home>",
        joinpath(pkgdir(LogicKernel)::String, "home") => "<home>",
        homedir() => "<userhome>"),
    r"_[G_L]?\d+" => "_N", r"0x[0-9a-f]+" => "0xN")

# the line of the current input a row runs at is the harness's own. The C-stack limit is the machine's `ulimit -s` (rows 25-28),
# so both sides say LIMIT for it.
_om_line(s::String) = replace(
    s,
    r"<stream>\(0xN\),\d+,1\]" => "<stream>(0xN),L,1]",
    r"<stream>\(0xN\):\d+:1:" => "<stream>(0xN):L:1:",
    r"(C-stack limit \(~D bytes\) exceeded\.'-\[)\d+\]" => s"\g<1>LIMIT]",
    r"C-stack limit \([\d,]+ bytes\)" => "C-stack limit (LIMIT bytes)"
)

# KNOWN DIFFERENCE of the two trees, not of the code: the swipl that wrote the .out has no library(help) (its build holds no
# manual), so `documentaton` (boot/messages.pl) stops after the address; this tree has the library, and says the second line.
# Both places of the two rows that print it are added to swipl's line.
function _om_help(s::String)::String
    s = replace(s,
        "url('https://www.swi-prolog.org')" => "url('https://www.swi-prolog.org'),nl,'For built-in help, use ',ansi(code,'?- help(Topic).',[]),' or ',ansi(code,'?- apropos(Word).',[])";
        count=1)
    return replace(s,
        "visit https://www.swi-prolog.org\\n" => "visit https://www.swi-prolog.org\\nERROR: [Thread main] For built-in help, use ?- help(Topic). or ?- apropos(Word).\\n";
        count=1)
end

"Run the rows and compare as they come: the first 60 differing rows are printed; a progress line every 100 rows."
function _om_check(::Type{T}) where {T}
    # backcomp(init_file_moved(F)) (boot/messages.pl) asks for app_config('init.pl') and has no text when the configuration
    # folder does not exist, which is a property of the machine: the rows run with XDG_CONFIG_HOME naming a folder that holds one.
    # The .out was written on a machine whose folder was <userhome>/.config.
    cfg = realpath(mktempdir())
    mkdir(joinpath(cfg, "swi-prolog"))
    want = String[
        replace(w, "<userhome>/.config/" => "<cfg>/")
        for w in readlines(joinpath(@__DIR__, "test_s13oddtop_7_swipl.out"))
    ]
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    for f in ("s13oddtop_msg_terms.pl", "s13oddtop_msg_rows.pl")
        st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, f))
        @test st === :ok && ball === nothing
    end
    differ = 0
    withenv("XDG_CONFIG_HOME" => cfg) do
        for (i, w) in enumerate(want)
            goal = LK.mk_expr(
                T, T[lk_sym(T, :msg_line), lk_gnd(T, i), lk_var(T, UInt64(1))]
            )
            got = "(none)"
            try
                for a in LK.query_answers(ld, goal)
                    got = _om_norm(
                        replace(String(lk_value(LK.child(a, 3))), cfg => "<cfg>")
                    )
                    break
                end
            catch err
                got = "JULIA: " * first(sprint(showerror, err), 300)
            end
            w = _om_line(
                if occursin(" prolog_message ", w) &&
                    occursin("For online help and background", w)
                    _om_help(w)
                else
                    w
                end
            )
            got = _om_line(got)
            if got != w
                differ += 1
                differ <= 60 &&
                    println(
                        "DIFF\n  kernel: ", first(got, 600), "\n  want:   ", first(w, 600)
                    )
            end
            i % 100 == 0 && println("S13ODDTOP 7: ", i, " rows, ", differ, " differ")
            flush(stdout)
        end
    end
    @test differ == 0
    return differ
end

@testset "S13ODDTOP 7: message texts == swipl" begin
    _om_check(_OM)
end
