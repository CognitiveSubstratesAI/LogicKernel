# ORIGINAL: (S13FATAL1) a test tool with no swipl-devel counterpart: what the kernel reports when it ends the process through
# pl-init.c's fatalError, read behind the halt seam (`gd.halt_exit = false`), so that the test run goes on.
# Include it after term_under_test.jl, with `const LK = LogicKernel` defined.

"A new engine of a new, empty database, for a site that finds its engine through the calling task."
function fatal_engine()
    T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
    return LK.PL_local_data{T}(LK.PL_global_data{T}())
end

"The text `msg` as `%s` writes it: each byte is a character (Svfprintf, text_next_char)."
_as_written(msg)::String = join(Char(b) for b in codeunits(String(msg)))

"""
The message of the fatal error `f()` ends the process with, in the engine `ld`: the text between `[FATAL ERROR: at TIME` and `]`. "" when the process
was not ended; "raised: ..." when `f` raised anything but the `ProcessEnded` of that report. `ld` is the calling task's engine meanwhile: a site that has no
engine in hand reports in the task's, and would end the process through the database of another one, whose seam is on.
"""
function fatal_text(f, ld)::String
    gd = ld.GD
    mine = LK.GLOBAL_LD()
    LK.TLD_set_LD(ld)
    seam, before = gd.halt_exit, length(gd.halt_exited)
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    gd.halt_exit = false
    raised = nothing
    try
        f()
    catch e
        raised = e
        e isa ErrorException && showerror(stderr, e, catch_backtrace())   # an internal error: its place, in the log only
    finally
        LK.TLD_set_LD(mine)
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
        gd.halt_exit = seam
        gd.vfatalError_active = 0                       # the process upstream never returns from
    end
    LK.Sclose(s)
    ended = 134 in gd.halt_exited[(before + 1):end]             # the status of `PL_abort_process`
    if raised !== nothing && !(ended && raised isa LK.ProcessEnded)
        return "raised: " * sprint(showerror, raised)
    end
    ended || return ""
    text = buf[] === nothing ? "" : String(copy(buf[][1:sz[]]))
    m = match(r"^\[FATAL ERROR: at [^\n]+\n\t(.*)\]\n"s, text)
    m === nothing && return "no report: " * text
    said = raised === nothing ? "" : _as_written(raised.msg)
    raised === nothing || endswith(said, "\n\t" * m[1] * "]") || return "raised: " * said
    return String(m[1])
end

"""
`f()` run in the engine `ld` behind the halt seam, for vsysError: the exception it raised (or nothing), whether the process was ended with 134, and what was
written on `user_error`. The halt seam of `ld`'s database STAYS off: vsysError arms a timer that ends the process after 30 seconds (pl-init.c:2247), and
so the timer of one row must not find it on again. The report's context and the clean-up of the database are left out, each as upstream leaves it out inside
itself (pl-init.c:2156, pl-init.c PL_cleanup), so that later rows can use the engine; `whole=true` runs both. `ld` is the calling task's engine meanwhile, as in
`fatal_text`.
"""
function _system_end(f, ld, whole::Bool)
    gd = ld.GD
    if !whole
        gd.printCrashContext_running = true
        gd.halt_cleaning = LK.CLN_PROLOG
    end
    before = length(gd.halt_exited)
    buf = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sz = Ref(0)
    s = LK.Sopenmem(buf, sz, "w")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    gd.halt_exit = false
    mine = LK.GLOBAL_LD()
    LK.TLD_set_LD(ld)
    raised = nothing
    try
        f()
    catch e
        raised = e
        e isa ErrorException && showerror(stderr, e, catch_backtrace())   # an internal error: its place, in the log only
    finally
        LK.TLD_set_LD(mine)
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
        gd.vsysError_active = 0                         # the process upstream never returns from
        if !whole
            gd.printCrashContext_running = false
            gd.halt_cleaning = LK.CLN_NORMAL
        end
    end
    LK.Sclose(s)
    text = buf[] === nothing ? "" : String(copy(buf[][1:sz[]]))
    return raised, 134 in gd.halt_exited[(before + 1):end], text
end

"The first line of vsysError's report `text`, after `ERROR: `; `no report: TEXT` where it is none."
function _system_report(text::String)::String
    m = match(r"^\nERROR: (.*?)\n(?:Time: |Recursive )"s, text)
    return m === nothing ? "no report: " * text : String(m[1])
end

"""
The report of the system error or misuse of the API `f()` ends the process with, in the engine `ld`: "system error: MSG" or "API error: MSG". "" when the
process was not ended; "raised: ..." when `f` raised anything but the `ProcessEnded` of that report. See `_system_end` for the seam and `whole`.
"""
function system_text(f, ld; whole::Bool=false)::String
    raised, ended, text = _system_end(f, ld, whole)
    if raised !== nothing && !(ended && raised isa LK.ProcessEnded)
        return "raised: " * sprint(showerror, raised)
    end
    ended || return ""                                          # the status the process ends with
    said = _system_report(text)
    raised === nothing || _as_written(raised.msg) == "ERROR: " * said ||
        return "raised: " * raised.msg
    return said
end

"""
What the check of a handle `f()` says of a bad one, in the engine `ld`: the text after "API error: ". `nothing` when it returned and reported nothing. Both sides
have to be there: the report on `user_error` with the process end (134), as upstream, and the `ProcessEnded` of the same text that leaves `f`; a text that names
what is missing is the answer otherwise.
"""
function handle_text(f, ld)::Union{Nothing, String}
    raised, ended, text = _system_end(f, ld, false)
    raised === nothing && text == "" && return nothing
    raised isa LK.ProcessEnded ||
        return "no ProcessEnded, but " * string(typeof(raised)) * ": " * text
    ended || return "the process was not ended: " * raised.msg
    said = _system_report(text)
    raised.status == 134 && _as_written(raised.msg) == "ERROR: " * said ||
        return "raised: " * raised.msg * ", reported: " * said
    return if startswith(said, "API error: ")
        String(chopprefix(said, "API error: "))
    else
        "not an API error: " * said
    end
end

"As `system_text(f, ld)`, for a site that has no engine in hand: `f` runs in a task attached to a new engine."
function system_text(f)::String
    old = LK.GLOBAL_LD()                            # before the new engine takes the slot
    ld = fatal_engine()
    try
        return system_text(f, ld)
    finally
        LK.TLD_set_LD(old)
    end
end

"What `f()` raises in a new task, which is attached to no engine: the message of a `ProcessEnded`, else what happened."
function no_engine_text(f)::String
    return fetch(
        @async try
            LK.GLOBAL_LD() === nothing ? (f(); "returned") : "an engine"
        catch e
            e isa LK.ProcessEnded ? e.msg : "raised: " * string(typeof(e))
        end
    )
end

"As `fatal_text(f, ld)`, for a site that has no engine in hand: `f` runs in a task attached to a new engine."
function fatal_text(f)::String
    old = LK.GLOBAL_LD()                            # before the new engine takes the slot
    ld = fatal_engine()
    try
        return fatal_text(f, ld)
    finally
        LK.TLD_set_LD(old)
    end
end
