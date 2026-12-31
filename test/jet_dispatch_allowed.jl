# ORIGINAL: the runtime dispatches the JET gate allows, and their test; no swipl-devel counterpart.
# test/jet_dispatch_allowed.jl: ONE list for the kernel (test/static_analysis_manifest.jl includes this file) and for xpce
# (test/static_analysis_xpce.jl includes it too; audit D-1754 (40)). `LK` is LogicKernel in both.

# THE ONE RUNTIME DISPATCH THE JET GATE ALLOWS (audit D-0433, Shivaji 2026-11-06; R2 TOP1b E; the only loosening approved,
# a new runtime dispatch anywhere else goes through the same question to Shivaji). `S_read` calls `Sread_user` on the
# registered local data of the stream's engine: a `Union{Nothing, AbstractLocalData}`, because an IOSTREAM is not
# parametrised by the term type (the engine's `T` is known only at the entry). Upstream does exactly this at run time,
# with the callee unknown at compile time: pl-file.c:5987-5997 `Sread_user(void *handle, ...)` calls
# `(*wio->wrapped_functions->read)(wio->wrapped_handle, buf, size)`, an INDIRECT CALL PER BUFFER FILL, same as upstream.
# The entry names the function that holds the call (`caller`), the function called and its argument types (the `Tuple`
# JET reports for the call), not a module. `nonconcrete_fields` stays empty and `field_type_ok` is unchanged. The family
# below (`JET_DISPATCH_FAMILY`) pins the number of reports of `S_read` at 1 and of its neighbours at 0, so a SECOND
# dispatch in any of them, an identical call included, fails test/static_analysis_body.jl.
"Runtime dispatches the JET gate lets through: the call (`callee`, `argtypes`) in the function `caller`, and why."
const JET_DISPATCH_ALLOWED = [
    (
        caller=LK.S_read,
        callee=LK.Sread_user,
        argtypes=Tuple{
            Union{Nothing, LK.AbstractLocalData}, LK.IOSTREAM, LK.wrappedIO, Vector{UInt8},
            Int, Int
        },
        reason="pl-file.c:5987-5997 Sread_user: an indirect call per buffer fill, same as upstream (audit D-0433)"
    ),
    # STREAMX (pending Shivaji's word, Q2): the filter streams' callbacks are the open set's indirect call, upstream's
    # `(*s->functions->read)(s->handle, ...)` of pl-stream.c (S_read/S_write/S_close and the control calls); each barrier
    # function holds exactly one such call.
    (
        caller=LK.Sread_filter,
        callee=LK.Sfilter_read,
        argtypes=Tuple{LK.AbstractSfilter, Vector{UInt8}, Int, Int},
        reason="pl-stream.c S__fillbuf: (*s->functions->read)(s->handle, ...), an indirect call per buffer fill of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Swrite_filter,
        callee=LK.Sfilter_write,
        argtypes=Tuple{LK.AbstractSfilter, Vector{UInt8}, Int, Int},
        reason="pl-stream.c S__flushbuf: (*s->functions->write)(s->handle, ...), an indirect call per buffer flush of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Sclose_filter,
        callee=LK.Sfilter_close,
        argtypes=Tuple{LK.AbstractSfilter},
        reason="pl-stream.c S__close: (*s->functions->close)(s->handle), one indirect call per close of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.S_control_wrapped,
        callee=LK.Sfilter_control,
        argtypes=Tuple{LK.AbstractSfilter, Int, Any},
        reason="pl-stream.c Ssetenc, Sflush, S__seterror, Ssize: (*s->functions->control)(s->handle, op, arg), an indirect call per control action of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Sseek_filter,
        callee=LK.Sfilter_seek64,
        argtypes=Tuple{LK.AbstractSfilter, Int64, Int},
        reason="pl-stream.c Sseek64, Stell64: (*s->functions->seek64)(s->handle, pos, whence), one indirect call per seek of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Sseek_slots_filter,
        callee=LK.Sfilter_seek_slots,
        argtypes=Tuple{LK.AbstractSfilter},
        reason="pl-stream.c Sseek64, Stell64: the tests of s->functions->seek and ->seek64, a load from the set, same as upstream (STREAMX)"
    )
]

"""
Whether the JET report `r` is a runtime dispatch that `allowed` (`JET_DISPATCH_ALLOWED`, audit D-0433) names: the call
of `callee` on exactly `argtypes`, in the function `caller` (the last frame of the report's stack). Any other report,
an optimization failure or another dispatch, is not allowed.
"""
function _sa_dispatch_allowed(r, allowed=JET_DISPATCH_ALLOWED)::Bool
    nameof(typeof(r)) === :RuntimeDispatchReport || return false
    isempty(r.vst) && return false
    m = r.vst[end].linfo.def
    m isa Method || return false
    tt = r.sig.tt
    tt === nothing && return false
    for a in allowed
        m.name === nameof(a.caller) && m.module === parentmodule(a.caller) || continue
        tt == Tuple{typeof(a.callee), a.argtypes.parameters...} && return true
    end
    return false
end
