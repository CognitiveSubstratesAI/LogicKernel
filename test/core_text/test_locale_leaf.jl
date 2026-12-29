# ORIGINAL: the unit test of two small pl-locale.c ports (src/os/pl-locale.jl): `localeconv` (the table of a host with no libc `localeconv`) and
# `my_wcsdup` (the copy `new_locale` makes of a prototype's strings). Expected values are the C text's own at the pin 18168e62
# (src/os/pl-locale.c:59-76: `{ ".", ",", "\003\003" }`; :79-89: a copy of the same characters in new memory).
# test/core_text/test_locale_leaf.jl — NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the locale record is built for each term type: src/os/pl-locale.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A locale record whose numeric strings are `dp`, `ts` and the groups `grouping`, for the term type `T`."
function _ll_proto(::Type{T}, dp::String, ts::String, grouping::Vector{Int}) where {T}
    l = LK.new_locale(T, nothing)
    l.decimal_point = dp
    l.thousands_sep = ts
    l.grouping = grouping
    return l
end

@testset "pl-locale.c localeconv" begin
    dp, ts, g = LK.localeconv()
    @test dp == UInt8[0x2e]                 # "."
    @test ts == UInt8[0x2c]                 # ","
    @test g == UInt8[0x03, 0x03]            # "\003\003"
    # init_locale_strings!() reads it like libc's: the groups end with the NUL
    l = _ll_proto(_LL, "x", "y", Int[0])
    @test LK.init_locale_strings!(l, LK.localeconv())
    @test l.decimal_point == "."
    @test l.thousands_sep == ","
    @test l.grouping == Int[3, 3, 0]
    # a fresh table each time: changing one leaves the next alone
    push!(LK.localeconv()[1], 0x41)
    @test LK.localeconv()[1] == UInt8[0x2e]
end

# fill_locale_from_name's `#else` branch, which Windows runs; any C library has the calls. "C" is the locale each has (C11 7.11.1.1), and
# its strings are ".", "" and "" (C11 7.11.2.1).
@testset "pl-locale.c fill_locale_from_name by setlocale" begin
    before = LK._libc_setlocale(LK.LC_NUMERIC, nothing)[1]
    l = _ll_proto(_LL, "x", "y", Int[7, 0])
    @test LK._fill_locale_setlocale!(l, "C") == (true, 0)
    @test (l.decimal_point, l.thousands_sep) == (".", "")
    r = _ll_proto(_LL, "x", "y", Int[7, 0])
    @test LK.fill_locale_from_name!(r, "C") == (true, 0)
    @test l.grouping == r.grouping != Int[7, 0]
    l.decimal_point = "x"
    @test !LK._fill_locale_setlocale!(l, "no_SUCH.locale")[1]
    @test l.decimal_point == "x"            # a locale that is not there changes nothing
    @test LK._libc_setlocale(LK.LC_NUMERIC, nothing)[1] == before
    @test !islocked(LK.SETLOCALE_LOCK)
    # a process locale other than "C" (built into glibc since 2.35) is put back; a system without it asks nothing here
    if LK._libc_setlocale(LK.LC_NUMERIC, "C.utf8")[1] !== nothing
        try
            @test LK._fill_locale_setlocale!(l, "C") == (true, 0)
            @test LK._libc_setlocale(LK.LC_NUMERIC, nothing)[1] == "C.utf8"
        finally
            LK._libc_setlocale(LK.LC_NUMERIC, before)
        end
    end
end

@testset "pl-locale.c my_wcsdup" begin
    s = "a,bé"
    c = LK.my_wcsdup(s)
    @test c == s
    @test pointer(c) != pointer(s)          # a copy in new memory
    @test LK.my_wcsdup("") == ""
    # new_locale() copies the prototype's strings with it
    proto = _ll_proto(_LL, string('.', '!'), string(',', ','), Int[3, 3, 0])
    l = LK.new_locale(_LL, proto)
    @test l.decimal_point == proto.decimal_point
    @test pointer(l.decimal_point) != pointer(proto.decimal_point)
    @test pointer(l.thousands_sep) != pointer(proto.thousands_sep)
    @test l.grouping == proto.grouping
    @test l.grouping !== proto.grouping
end
