# UPSTREAM: swipl-devel src/os/pl-apple.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2022, SWI-Prolog Solutions b.v.
#
# S13PLAT7: the predicate of a macOS build (src/CMakeLists.txt:59-60 at af9e2e7e compiles pl-apple.c `if(APPLE)`), which `apple_set_locale` of
# boot/toplevel.pl calls. The logic stands over a record `w` of callables, as src/pl-nt.jl's does, so a test on any system runs it;
# `APPLE_CF`, behind `Sys.isapple()`, has the CoreFoundation calls: `CFIndex` is a `long`, `CFStringEncoding` a UInt32 and `Boolean` an
# unsigned char (<CoreFoundation/CFBase.h>, <CFString.h>). NOT RUN on macOS.

"`kCFStringEncodingUTF8` of <CoreFoundation/CFString.h>."
const kCFStringEncodingUTF8 = 0x08000100

# PORT: pl-apple.c cStringFromCFString
# DIVERGES: `w` is an argument and the buffer a vector: `malloc`'s NULL has no twin; `w.get_cstring(string, buffer, encoding)` is
# `CFStringGetCString` with the buffer's size.
"The text of the CFString `string` in `encoding`, NUL-ended, or `nothing` when it has none (pl-apple.c)."
function cStringFromCFString(
    w::NamedTuple, string::Ptr{Cvoid}, encoding::UInt32
)::Union{Nothing, Vector{UInt8}}
    size = Int(w.maximum_size(w.length(string), encoding)) + 1
    buffer = zeros(UInt8, size)
    return w.get_cstring(string, buffer, encoding) ? buffer : nothing
end

# PORT: pl-apple.c apple_current_locale_identifier
# DIVERGES: `ld` and `w` are arguments.
"`apple_current_locale_identifier(-Identifier)`: the name of the user's locale, as `en_NL` (pl-apple.c)."
function apple_current_locale_identifier(
    ld::PL_local_data{T}, w::NamedTuple, A1::term_t
)::Bool where {T}
    rc = false
    currentLocale = w.copy_current()
    if currentLocale != C_NULL
        identifier = w.get_identifier(currentLocale)
        if identifier != C_NULL
            buffer = cStringFromCFString(w, identifier, kCFStringEncodingUTF8)
            rc = if buffer !== nothing
                PL_unify_chars(ld, A1, PL_ATOM | Int(REP_UTF8), -1, buffer)
            else
                PL_resource_error(ld, "memory")
            end
        end
        w.release(currentLocale)
    end
    return rc
end

if Sys.isapple()
    const _APPLE_CF_LIB = "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation"

    _cf_copy_current()::Ptr{Cvoid} = @ccall _APPLE_CF_LIB.CFLocaleCopyCurrent()::Ptr{Cvoid}
    _cf_get_identifier(l::Ptr{Cvoid})::Ptr{Cvoid} =
        @ccall _APPLE_CF_LIB.CFLocaleGetIdentifier(l::Ptr{Cvoid})::Ptr{Cvoid}
    _cf_length(s::Ptr{Cvoid})::Clong =
        @ccall _APPLE_CF_LIB.CFStringGetLength(s::Ptr{Cvoid})::Clong
    _cf_maximum_size(n::Integer, encoding::UInt32)::Clong =
        @ccall _APPLE_CF_LIB.CFStringGetMaximumSizeForEncoding(
            n::Clong, encoding::UInt32
        )::Clong
    _cf_get_cstring(s::Ptr{Cvoid}, buffer::Vector{UInt8}, encoding::UInt32)::Bool =
        (@ccall _APPLE_CF_LIB.CFStringGetCString(
            s::Ptr{Cvoid}, buffer::Ptr{UInt8}, length(buffer)::Clong, encoding::UInt32
        )::Cuchar) != 0
    _cf_release(o::Ptr{Cvoid})::Nothing =
        @ccall _APPLE_CF_LIB.CFRelease(o::Ptr{Cvoid})::Cvoid

    "The CoreFoundation calls `apple_current_locale_identifier` makes."
    const APPLE_CF = (
        copy_current=_cf_copy_current,
        get_identifier=_cf_get_identifier,
        length=_cf_length,
        maximum_size=_cf_maximum_size,
        get_cstring=_cf_get_cstring,
        release=_cf_release
    )

    "`apple_current_locale_identifier(-Identifier)` on the CoreFoundation of this system (pl-apple.c)."
    function pl_apple_current_locale_identifier1_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        return apple_current_locale_identifier(ld, APPLE_CF, PL__t0) ? FTRUE : FFALSE
    end

    # PORT: pl-apple.c BeginPredDefs as PL_predicates_from_apple
    "The predicate of pl-apple.c (`BeginPredDefs(apple)`)."
    const PL_predicates_from_apple = (
        PL_extension(
            "apple_current_locale_identifier", 1, pl_apple_current_locale_identifier1_va,
            PL_FA_VARARGS
        ),
    )
end
