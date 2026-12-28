# UPSTREAM: swipl-devel packages/table/error.c @ 377d072b7790
# UPSTREAM: swipl-devel packages/table/error.h @ 377d072b7790
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2023, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13TAB: the error reports of the table package: all of error.c and error.h. Every report is a warning
# (`PL_warning`), not an exception.

# PORT: error.h ERR_INSTANTIATION as TABLE_ERR_INSTANTIATION
# DIVERGES: (1) the two identifiers of error.h carry the prefix `TABLE_`: the kernel has one module, and
# `ERR_INSTANTIATION` is already pl-error.c's.
"A badly typed argument (error.h)."
const TABLE_ERR_INSTANTIATION = 1

# PORT: error.h ERR_IO as TABLE_ERR_IO
# DIVERGES: (1).
"A general IO error (error.h)."
const TABLE_ERR_IO = 2

# PORT: error.c error_func
# DIVERGES: the local data is an argument, the text is formatted here; `strerror` is libc's. On Windows the static language of the C is
# not kept: every call asks in English (UK) and then in the neutral language, as `clib_WinError` (packages/clib/win_error.jl) does.
# `argl` is not used (upstream's messages do not print it either).
"Report the error `type` of the predicate `pred` as a warning and answer false (error.c)."
function error_func(ld::PL_local_data, type::Int, pred::String, argi::Int, argl)::Bool
    gd = _query_gd(ld)
    if type == TABLE_ERR_INSTANTIATION
        return PL_warning(gd, ld, "$pred: instantiation error on argument $argi")
    elseif type == TABLE_ERR_IO
        @static if Sys.iswindows()
            msg = win32_format_message_a(argi, LANGID_ENGLISH_UK)
            msg === nothing && (msg = win32_format_message_a(argi, LANGID_NEUTRAL_DEFAULT))
            msg === nothing && return PL_warning(gd, ld, "Unknown Windows error")
            return PL_warning(gd, ld, "$pred: IO error $(_win32_latin1(msg))")
        end
        return PL_warning(gd, ld, "$pred: IO error $(Libc.strerror(argi))")
    end
    return PL_warning(gd, ld, "Table package: unknown error")
end
