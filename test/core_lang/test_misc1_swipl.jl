# ORIGINAL: white-box and swipl-differential rows of PORT-MISC1: pl-debug.c's topics and switching (src/pl-debug.jl), pl-funct.c's
# `cleanupFunctors` / `maybe_free_functor_tables` (src/pl-funct.jl) and pl-pro.c's `PL_check_data` and data checkers (src/pl-pro.jl).
# test/core_lang/test_misc1_swipl.jl — where swipl 10.1.20 can answer, the expected value is ITS answer (run 2026-12-11, one process per
# row, `catch(prolog_debug(T), error(E, _), write_canonical(E))`): foo -> domain_error(debug_topic, foo); '' -> domain_error(debug_topic, '');
# '7x' -> domain_error(debug_topic, '7x'); 3 -> type_error(string, 3); an unbound topic -> instantiation_error; msg_vmi, 'MSG_*', "CHK_SECURE"
# (a string), '^MSG_VMI', '*', ' 7', 'msg_vmi*' and '-5' succeed; prolog_nodebug(foo) -> domain_error(debug_topic, foo).
# What swipl cannot show — the level and the bits a call sets (GD->debug_level, GD->debug_topics), the message text `Sdprintf` writes, the
# status of PL_halt, the functor tables after `cleanupFunctors`, the answers of a release build's data checkers — is hand-written from
# pl-debug.c / pl-debug.h / pl-funct.c / pl-pro.c at 18168e629eab, each row with its reason:
#   * strtol: "3" -> level 3, "-5" -> -5, " 7" -> 7, "+4" -> 4 (leading space and sign are strtol's), "7x" is NOT a number (end != EOS): false, the
#     level untouched; "4294967297" -> level 1 (`(int)` of the `long`), "99999999999" -> 1215752191 (the same cast);
#   * a name: "MSG_VMI" (code 10) sets the bit of the code (GD->debug_topics, a BitSet of the codes), "^MSG_VMI" inverts the flag, a trailing "*" makes the
#     name a prefix, a name without it must match to the NUL; a code <= DBG_LEVEL9 sets the level and never a bit, whatever the flag;
#   * the table has 187 rows and 185 codes (185 and 183 at the pin; upstream 25ebf765d added MSG_GC_GEN_VERIFY 130 and MSG_GC_STRESS 131): MSG_GMP_ALLOC and MSG_QLF_IMPORT are both 92, MSG_GMP_OVERFLOW and MSG_QLF_INCLUDE both 93 (pl-debug.h:83-84
#     and :123-124), so "*" sets 175 distinct bits and the name of 92 is the first row's, MSG_QLF_IMPORT;
#   * the messages are `Sdprintf`'s texts as the local data collects them (`_qlf_Sdprintf!`); PL_halt(1) with `gd.halt_exit = false` records the raw
#     status 1 in `gd.halt_exited` and returns (DIVERGES (a) of PL_halt, src/pl-fli.jl).
# UNVERIFIED on the kernel: gate decides (nothing of this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the topics ride the term layer only through the term references and PL_error: src/pl-debug.jl, src/pl-error.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"""
A database, its local data and a foreign frame. The halting rows need the BOOTED database (`PL_global_data{T}()`, as test_halt_swipl.jl's
`_hdb()`: `PL_cleanup` looks up `\$run_at_halt`); every halt there is recorded in `gd.halt_exited`, never carried out.
"""
function _m1_engine(::Type{T}; booted::Bool=false) where {T}
    gd = booted ? LK.PL_global_data{T}() : LK.setupProlog(T)
    gd.halt_exit = false
    ld = LK.PL_local_data{T}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"Put `v` into the term reference `t`: an atom named `v`, a string, an integer, or (any other `how`) leave the fresh variable."
function _m1_put!(::Type{T}, ld, t::Int, how::Symbol, v) where {T}
    if how === :atom
        LK.PL_put_atom(ld, t, lk_sym(T, Symbol(v)))
    elseif how === :string
        LK.PL_put_string_chars(ld, t, Vector{UInt8}(v))
    elseif how === :int
        LK.PL_put_integer(ld, t, v)
    end
    return t
end

"A term as `name(arg,...)` text: symbols by name, ground values by `string`."
function _m1_show(x)::String
    k = kind(x)
    k === SYM && return String(lk_name(x))
    k === GND && return string(lk_value(x))
    k === EXPR || return "?"
    args = String[_m1_show(child(x, i)) for i in 2:nchildren(x)]
    return String(lk_name(child(x, 1))) * "(" * join(args, ",") * ")"
end

"The formal of the pending `error(Formal, _)` as text, `nothing` where no exception is pending."
function _m1_error(ld)::Union{Nothing, String}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    return _m1_show(child(lk_answer(ld, ex), 2))
end

"`prolog_debug`/`prolog_nodebug` (`flag`) on a topic of the kind `how` holding `v`: `(result, formal text or nothing)`; the exception is cleared."
function _m1_pd(::Type{T}, ld, how::Symbol, v; flag::Bool=true) where {T}
    LK.PL_clear_exception(ld)
    t = LK.PL_new_term_ref(ld)
    _m1_put!(T, ld, t, how, v)
    ok = LK.prolog_debug(ld, t, flag)                           # on the database of `ld`
    err = _m1_error(ld)
    LK.PL_clear_exception(ld)
    return (ok, err)
end

"The codes whose bit is set in the database `gd`, as a sorted vector."
_m1_codes(gd)::Vector{Int} = Int[c for c in gd.debug_topics]                   # a BitSet iterates in order

"The names of the topics `get_next_debug_topic(spec, ...)` walks, in the table's order."
function _m1_walk(spec::String)::Vector{String}
    names = String[]
    dt = LK.get_next_debug_topic(spec, nothing)
    while dt !== nothing
        push!(names, LK._DEBUG_TOPICS[dt][2])
        dt = LK.get_next_debug_topic(spec, dt)
    end
    return names
end

"The collected `Sdprintf` texts of `ld` from the message number `from` on (each of kind `:error`)."
function _m1_msgs(ld, from::Int)::Vector{String}
    new = ld.messages[(from + 1):end]
    @test all(m -> m[1] === :error, new)
    return String[String(lk_name(m[2])) for m in new]
end

@testset "MISC1: the table of the topics (pl-debug.c debug_topics, pl-debug.h)" begin
    tbl = LK._DEBUG_TOPICS
    names = String[n for (_, n) in tbl]
    codes = Int[c for (c, _) in tbl]
    @test length(tbl) == 187 && length(names) == length(codes) == 187        # both sides of every count below non-empty
    @test length(unique(names)) == 187                                      # a name is one row
    @test length(unique(codes)) == 185                                      # two codes are shared (pl-debug.h:83-84, :123-124)
    @test sort(unique(c for c in codes if count(==(c), codes) > 1)) == [92, 93]
    @test [n for (c, n) in tbl if c == 92] == ["MSG_QLF_IMPORT", "MSG_GMP_ALLOC"]
    @test [n for (c, n) in tbl if c == 93] == ["MSG_QLF_INCLUDE", "MSG_GMP_OVERFLOW"]
    @test [n for (c, n) in tbl if c <= 9] == ["DBG_LEVEL$i" for i in 0:9]    # the levels are rows 1..10, in order
    @test [c for (c, _) in tbl if c <= 9] == collect(0:9)
    @test LK.debug_high_code() == 1003 == maximum(codes)
    @test tbl[end] == (1003, "CHK_ATOM_GARBAGE_COLLECTED")
    @test (1000, "CHK_SECURE") in tbl && (10, "MSG_VMI") in tbl && (40, "MSG_CUT") in tbl
    @test LK.MAX_TOPIC_LEN == 32 && LK.DBG_LEVEL9 == 9
    @test maximum(ncodeunits(n) for n in names) < LK.MAX_TOPIC_LEN           # every name fits the topic buffer
end

@testset "MISC1: get_next_debug_topic walks the table by name, up to case; a trailing * is a prefix" begin
    # table order (pl-debug.h): MSG_THREAD 15, MSG_THROW 16, MSG_THREAD_LOCAL 240, MSG_THREAD_WAIT 350, MSG_THREAD_SIGNAL 351
    @test _m1_walk("MSG_THREAD*") ==
        ["MSG_THREAD", "MSG_THREAD_LOCAL", "MSG_THREAD_WAIT", "MSG_THREAD_SIGNAL"]
    @test _m1_walk("msg_thread*") == _m1_walk("MSG_THREAD*")                # strncasecmp
    @test _m1_walk("msg_thread") == ["MSG_THREAD"]                          # no `*`: the NUL is compared too
    @test _m1_walk("MSG_VMI") == ["MSG_VMI"]
    @test _m1_walk("msg_vmi*") == ["MSG_VMI"]                               # nothing else starts so
    @test _m1_walk("MSG_QLF_*") == [
        n for (_, n) in LK._DEBUG_TOPICS if startswith(n, "MSG_QLF_")
    ]
    @test length(_m1_walk("MSG_QLF_*")) == 15
    @test length(_m1_walk("*")) == 187                                      # an empty prefix: every row
    @test length(_m1_walk("MSG_*")) ==
        count(p -> startswith(p[2], "MSG_"), LK._DEBUG_TOPICS) == 170
    @test _m1_walk("MSG_GC_S*") ==
        ["MSG_GC_STATS", "MSG_GC_SCHEDULE", "MSG_GC_SWEEP", "MSG_GC_STRESS"]     # upstream 25ebf765d
    @test [t for t in LK._DEBUG_TOPICS if 129 <= t[1] <= 139] ==
        [(130, "MSG_GC_GEN_VERIFY"), (131, "MSG_GC_STRESS"), (129, "MSG_AGC_CONSIDER")]   # the table's order is not the codes'
    @test _m1_walk("nosuch") == String[]
    @test _m1_walk("") == String[]                                          # one byte (the NUL) against a name's first byte
    @test _m1_walk("MSG_VM") == String[]                                    # a prefix needs its `*`
    @test LK.get_next_debug_topic("MSG_VMI", nothing) == 11                 # the index into the table (1-based)
    @test LK.get_next_debug_topic("MSG_VMI", 11) === nothing                # a walk ends past the last match
    @test LK.get_next_debug_topic("DBG_LEVEL3", nothing) == 4
end

@testset "MISC1: prolog_debug_topic — numbers (strtol) and the level" begin
    @testset "$(repr(spec))" for (spec, level) in (
        ("3", 3), ("-5", -5), (" 7", 7), ("+4", 4), ("0", 0), ("4294967297", 1),
        ("99999999999", 1215752191)
    )
        st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, spec, true)
        @test st.debug_level == level
        @test isempty(st.debug_topics)                                      # a number sets no bit
    end
    let st = LK.PL_global_data{_M1}()
        LK.prolog_debug_topic(st, "2", true)
        @test !LK.prolog_debug_topic(st, "7x", true)                        # end != EOS: not a number, and no topic
        @test st.debug_level == 2                                           # untouched
        @test isempty(_m1_codes(st))
        @test !LK.prolog_debug_topic(st, "", true)
        @test !LK.prolog_debug_topic(st, "-", true)                         # a sign alone reads no digit: not a number, and no topic "-"
        @test !LK.prolog_debug_topic(st, "+", true)
        @test !LK.prolog_debug_topic(st, "nosuch", false)
        @test st.debug_level == 2 && isempty(_m1_codes(st))
        @test LK.prolog_debug_topic(st, "5", false)                         # a number ignores the flag
        @test st.debug_level == 5
    end
end

@testset "MISC1: prolog_debug_topic — names, ^, *, the flag" begin
    let st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, "MSG_VMI", true)
        @test _m1_codes(st) == [10] && 10 in st.debug_topics                # the set holds the code itself
        @test st.debug_level == 0                                           # a message topic is no level
        @test LK.prolog_debug_topic(st, "MSG_CUT", true)
        @test _m1_codes(st) == [10, 40]
        @test LK.prolog_debug_topic(st, "msg_vmi", false)                   # case folded; the flag clears
        @test _m1_codes(st) == [40]
        @test LK.prolog_debug_topic(st, "^MSG_VMI", true)                   # `^` inverts the flag: true becomes false, the bit stays clear
        @test _m1_codes(st) == [40]
        @test LK.prolog_debug_topic(st, "^MSG_VMI", false)                  # false becomes true: the bit is set
        @test _m1_codes(st) == [10, 40]
        @test LK.prolog_debug_topic(st, "^MSG_CUT", true)
        @test _m1_codes(st) == [10]
        @test !LK.prolog_debug_topic(st, "^nosuch", true)
        @test _m1_codes(st) == [10]
    end
    let st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, "MSG_QLF_*", true)
        @test _m1_codes(st) == vcat(26:38, [92, 93])                        # exactly the 15 MSG_QLF_ codes
        @test LK.prolog_debug_topic(st, "MSG_QLF_*", false)
        @test isempty(_m1_codes(st))
    end
    let st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, "MSG_THREAD*", true)
        @test _m1_codes(st) == [15, 240, 350, 351]
        @test st.debug_level == 0
    end
    let st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, "msg_thread", true)                 # no `*`: MSG_THREAD alone
        @test _m1_codes(st) == [15]
    end
    let st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, "*", true)
        @test st.debug_level == 9                                           # the last of the levels the walk met
        codes = _m1_codes(st)
        @test length(codes) == 175 && minimum(codes) == 10 && maximum(codes) == 1003
        @test !any(c -> c <= 9, codes)                                      # a level code sets the level, never a bit
        @test 92 in codes && 93 in codes && !(25 in codes)                  # 25 is no code of the table
        @test LK.prolog_debug_topic(st, "*", false)
        @test isempty(_m1_codes(st)) && st.debug_level == 9
    end
    let st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, "DBG_*", true)
        @test st.debug_level == 9 && isempty(_m1_codes(st))
        @test LK.prolog_debug_topic(st, "DBG_LEVEL4", false)                # the flag is ignored for a level code
        @test st.debug_level == 4 && isempty(_m1_codes(st))
        @test LK.prolog_debug_topic(st, "^DBG_LEVEL6", true)
        @test st.debug_level == 6
    end
    let st = LK.PL_global_data{_M1}()
        @test LK.prolog_debug_topic(st, "CHK_SECURE", true)
        @test _m1_codes(st) == [1000]
        @test LK.prolog_debug_topic(st, "CHK_ATOM_GARBAGE_COLLECTED", true)
        @test _m1_codes(st) == [1000, 1003]                                 # the last element of the vector
    end
end

@testset "MISC1: PL_prolog_debug, PL_prolog_nodebug (the C API) and cleanupDebug" begin
    let st = LK.PL_global_data{_M1}()
        @test LK.PL_prolog_debug(st, "MSG_VMI")
        @test _m1_codes(st) == [10]
        @test LK.PL_prolog_debug(st, "MSG_CUT")
        @test LK.PL_prolog_nodebug(st, "MSG_VMI")
        @test _m1_codes(st) == [40]
        @test !LK.PL_prolog_nodebug(st, "nosuch") && !LK.PL_prolog_debug(st, "nosuch")
        @test _m1_codes(st) == [40]
        @test LK.PL_prolog_nodebug(st, "5") && st.debug_level == 5          # a number: the level, `nodebug` or not
        @test LK.PL_prolog_debug(st, "6") && st.debug_level == 6
        LK.cleanupDebug(st)
        @test isempty(st.debug_topics)                                      # the vector is freed
        @test st.debug_level == 6                                           # the level is no allocation
        @test LK.cleanupDebug(st) === nothing && isempty(st.debug_topics)     # twice: nothing to free
        @test LK.PL_prolog_debug(st, "MSG_CUT")                             # a new vector, empty but for the topic
        @test _m1_codes(st) == [40]
    end
    let st = LK.PL_global_data{_M1}()
        LK.cleanupDebug(st)                                                 # never set: nothing happens
        @test isempty(st.debug_topics) && st.debug_level == 0
    end
end

@testset "MISC1: prolog_debug_topic_name — the name of a code, the one-entry cache, the unknown code" begin
    gd, ld = _m1_engine(_M1)
    @test gd.debug_last_code == typemax(UInt32) && gd.debug_last_name === nothing
    n0 = length(ld.messages)
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(10)) == "MSG_VMI"
    @test gd.debug_last_code == 10 && gd.debug_last_name == "MSG_VMI"                   # cached
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(10)) == "MSG_VMI"
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(0)) == "DBG_LEVEL0"
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(1003)) == "CHK_ATOM_GARBAGE_COLLECTED"
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(92)) == "MSG_QLF_IMPORT"  # the first of the two rows with the code
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(93)) == "MSG_QLF_INCLUDE"
    @test length(ld.messages) == n0                                         # known codes say nothing
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(999)) === nothing
    @test _m1_msgs(ld, n0) == ["ERROR: Unknown debug code: 999\n"]
    @test gd.debug_last_code == 999 && gd.debug_last_name === nothing
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(999)) === nothing       # cached: no second message
    @test length(ld.messages) == n0 + 1
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(10)) == "MSG_VMI"       # the cache holds one code: 10 again looks it up
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(999)) === nothing       # and 999 is told again
    @test length(ld.messages) == n0 + 2
    @test LK.prolog_debug_topic_name(gd, ld, UInt32(4294967290)) === nothing
    @test _m1_msgs(ld, n0 + 2) == ["ERROR: Unknown debug code: -6\n"]      # C prints the unsigned with %d
    # the initial cache is (unsigned)-1 with a NULL name: that code is answered NULL with no message
    let gd2 = LK.PL_global_data{_M1}(), n = length(ld.messages)
        @test LK.prolog_debug_topic_name(gd2, ld, typemax(UInt32)) === nothing
        @test length(ld.messages) == n
    end
end

@testset "MISC1: prolog_debug_from_string — comma lists, the quiet flag, unknown and long topics" begin
    # flag >= 0: an unknown topic is reported and the process halts with status 1 (`PL_halt(1)`); flag < 0 is "quiet": the flag is ~flag, no message,
    # no halt, an unknown topic answers false at once
    let (gd, ld) = _m1_engine(_M1; booted=true)
        n0 = length(ld.messages)
        # asked quietly first, and the rest only after it: when the comma stays in the list, the quiet form answers false, but the loud one
        # goes round for ever, as the halt returns in this engine
        LK.prolog_debug_from_string(gd, ld, "MSG_VMI,MSG_CUT", -2) ||
            error("the comma between two topics is not taken off the list")
        LK.prolog_debug_from_string(gd, ld, "MSG_VMI,MSG_CUT", -1) ||
            error("the comma between two topics is not taken off the list")
        @test isempty(_m1_codes(gd))
        @test LK.prolog_debug_from_string(gd, ld, "MSG_VMI,MSG_CUT", 1)
        @test _m1_codes(gd) == [10, 40]
        @test LK.prolog_debug_from_string(gd, ld, "MSG_VMI", 0)
        @test _m1_codes(gd) == [40]
        @test LK.prolog_debug_from_string(gd, ld, "MSG_VMI,MSG_THREAD*,5", 1)
        @test _m1_codes(gd) == [10, 15, 40, 240, 350, 351] && gd.debug_level == 5
        @test LK.prolog_debug_from_string(gd, ld, "MSG_VMI,MSG_CUT", -1)  # ~(-1) = 0: clear both
        @test _m1_codes(gd) == [15, 240, 350, 351]
        @test LK.prolog_debug_from_string(gd, ld, "MSG_THREAD*", -2)    # ~(-2) = 1: set
        @test length(ld.messages) == n0 && isempty(gd.halt_exited)
    end
    let (gd, ld) = _m1_engine(_M1; booted=true)
        n0 = length(ld.messages)
        @test !LK.prolog_debug_from_string(gd, ld, "MSG_VMI,nosuch,MSG_CUT", -2)   # quiet: false at the unknown topic
        @test _m1_codes(gd) == [10]                                         # MSG_VMI done (flag 1), MSG_CUT never reached
        @test !LK.prolog_debug_from_string(gd, ld, "nosuch", -1)
        @test !LK.prolog_debug_from_string(gd, ld, "MSG_VMI,nosuch", -1)  # last topic unknown too
        @test _m1_codes(gd) == Int[]                                        # ~(-1) = 0 cleared MSG_VMI before `nosuch` stopped it
        @test length(ld.messages) == n0 && isempty(gd.halt_exited)          # quiet: no message, no halt
    end
    let (gd, ld) = _m1_engine(_M1; booted=true)
        n0 = length(ld.messages)
        LK.prolog_debug_from_string(gd, ld, "nosuch", 1)                # the last topic unknown: message, halt 1 (the seam returns)
        @test _m1_msgs(ld, n0) == ["ERROR: Unknown debug topic: nosuch\n"]
        @test gd.halt_exited == [1]
    end
    let (gd, ld) = _m1_engine(_M1; booted=true)
        n0 = length(ld.messages)
        LK.prolog_debug_from_string(gd, ld, "MSG_VMI,nosuch,MSG_CUT", 1)  # a topic before a comma: message with THAT topic, halt 1
        @test _m1_msgs(ld, n0)[1] == "ERROR: Unknown debug topic: nosuch\n"
        @test !isempty(gd.halt_exited) && gd.halt_exited[1] == 1
        @test 10 in _m1_codes(gd)                                           # MSG_VMI was switched before
    end
    # a topic of MAX_TOPIC_LEN (32) bytes or more between commas is "Invalid", skipped, the rest still applied (DIVERGES in pl-debug.jl)
    let (gd, ld) = _m1_engine(_M1; booted=true)
        n0 = length(ld.messages)
        long = "x"^32
        @test LK.prolog_debug_from_string(gd, ld, long * ",MSG_VMI", 1)
        @test _m1_msgs(ld, n0) == ["ERROR: Invalid debug topic: $long,MSG_VMI\n"]
        @test _m1_codes(gd) == [10] && isempty(gd.halt_exited)
    end
    let (gd, ld) = _m1_engine(_M1; booted=true)
        n0 = length(ld.messages)
        @test LK.prolog_debug_from_string(gd, ld, "x"^32 * ",MSG_VMI", -2)  # quiet: skipped without a word
        @test length(ld.messages) == n0 && _m1_codes(gd) == [10]
        LK.cleanupDebug(gd)                                                 # an empty set again
        @test !LK.prolog_debug_from_string(gd, ld, "x"^31 * ",MSG_VMI", -2)  # 31 bytes is a topic, unknown: quiet false
        @test _m1_codes(gd) == Int[]
        @test length(ld.messages) == n0 && isempty(gd.halt_exited)
    end
end

@testset "MISC1: prolog_debug/1, prolog_nodebug/1 — the worker, against swipl 10.1.20" begin
    gd, ld = _m1_engine(_M1)
    pd(how, v; kw...) = _m1_pd(_M1, ld, how, v; kw...)
    @test pd(:atom, "foo") == (false, "domain_error(debug_topic,foo)")
    @test isempty(_m1_codes(gd)) && gd.debug_level == 0
    @test pd(:atom, "msg_vmi") == (true, nothing)
    @test _m1_codes(gd) == [10]
    @test pd(:atom, "msg_vmi"; flag=false) == (true, nothing)               # prolog_nodebug(msg_vmi)
    @test isempty(_m1_codes(gd))
    @test pd(:atom, "MSG_*") == (true, nothing)
    @test _m1_codes(gd) ==
        sort(unique(c for (c, n) in LK._DEBUG_TOPICS if startswith(n, "MSG_")))
    @test pd(:string, "CHK_SECURE") == (true, nothing)                      # a string is a topic too
    @test 1000 in _m1_codes(gd)
    @test pd(:atom, "^MSG_VMI") == (true, nothing)                          # flag true, inverted: cleared
    @test !(10 in _m1_codes(gd))
    @test pd(:atom, "msg_vmi*") == (true, nothing) && 10 in _m1_codes(gd)
    @test pd(:atom, "*") == (true, nothing) && gd.debug_level == 9
    @test pd(:atom, " 7") == (true, nothing) && gd.debug_level == 7
    @test pd(:atom, "-5") == (true, nothing) && gd.debug_level == -5
    @test pd(:atom, "") == (false, "domain_error(debug_topic,)")            # swipl: domain_error(debug_topic, '')
    @test pd(:atom, "7x") == (false, "domain_error(debug_topic,7x)")        # swipl: domain_error(debug_topic, '7x')
    @test gd.debug_level == -5                                              # an error edits nothing
    @test pd(:int, 3) == (false, "type_error(string,3)")                    # an integer is no topic: CVT_ATOM|CVT_STRING only
    @test gd.debug_level == -5
    @test pd(:var, nothing) == (false, "instantiation_error")
    @test pd(:atom, "foo"; flag=false) == (false, "domain_error(debug_topic,foo)")   # prolog_nodebug(foo)
    @test pd(:atom, "3"; flag=false) == (true, nothing) && gd.debug_level == 3
end

@testset "MISC1: cleanupFunctors and maybe_free_functor_tables (pl-funct.c)" begin
    f = LK.initFunctors!(LK.functors_t())
    nbuilt = length(LK._BUILTIN_FUNCTORS)
    @test nbuilt == 340 && f.statistics_functors == nbuilt                  # the `F` lines of ATOMS at af9e2e7e (10.1.20: 336)
    @test f.table.buckets == LK.FUNCTORHASHSIZE
    @test f.array[1] !== nothing && count(b -> b !== nothing, f.array) >= 1
    @test LK.maybe_free_functor_tables(f) === nothing                       # no previous table is kept: nothing to free
    @test f.table.buckets == LK.FUNCTORHASHSIZE && f.array[1] !== nothing   # and nothing was touched
    @test f.highest == nbuilt + 1 && f.statistics_functors == nbuilt
    @test LK.cleanupFunctors(f) === nothing
    @test all(b -> b === nothing, f.array) && length(f.array) == 64         # every block is released
    @test f.table.buckets == 0 && isempty(f.table.table)                    # the table is the empty one
    LK.cleanupFunctors(f)                                                   # twice: the same
    @test all(b -> b === nothing, f.array) && f.table.buckets == 0
    LK.initFunctors!(f)                                                     # a built table can be made again
    @test f.table.buckets == LK.FUNCTORHASHSIZE
    @test f.statistics_functors == nbuilt && f.highest == nbuilt + 1
    a, arity = LK._BUILTIN_FUNCTORS[1]
    word = (UInt64(a) << LK.LMASK_BITS) | LK.TAG_ATOM
    @test LK.isCurrentFunctor(f, word, arity) != 0
    let g = LK.functors_t()                                                 # a table never built: cleanup is a no-op
        LK.cleanupFunctors(g)
        @test g.table.buckets == 0 && all(b -> b === nothing, g.array) && g.highest == 0
        @test LK.maybe_free_functor_tables(g) === nothing
    end
end

@testset "MISC1: PL_check_data and the checkers of a release build (pl-pro.c)" begin
    gd, ld = _m1_engine(_M1)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, 42)
    n0 = length(ld.messages)
    @test LK.PL_check_data(ld, t) === false                                 # HAVE_CHECK_DATA is not defined: false
    @test LK.PL_check_data(ld, LK.PL_new_term_ref(ld)) === false
    @test LK.checkData(ld, t) == 0
    @test LK.checkDataEx(ld, t, 0) == 0
    @test LK.checkDataEx(ld, t, 5) == 0
    let c = LK.chk_data(1, 2, 3)
        @test LK.check_data(ld, t, c) == 0
        @test (c.recursive, c.errors, c.flags) == (1, 2, 3)                 # a release build counts nothing
        @test LK.printk(ld, c, "something is wrong") === nothing
        @test LK.unmark_data(ld, t) === nothing
        @test (c.recursive, c.errors, c.flags) == (1, 2, 3)
    end
    let c = LK.chk_data()
        @test (c.recursive, c.errors, c.flags) == (0, 0, 0)
    end
    @test length(ld.messages) == n0                                         # printk writes nothing
    @test LK.PL_get_integer(ld, t) == 42                                    # the data are as they were
end
