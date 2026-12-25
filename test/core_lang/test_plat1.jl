# ORIGINAL: PLAT1's rows — pl-dde.c of swipl-devel 18168e629eab (the pin) over a fake DDEML (the seam of src/pl-dde.jl). The file is
# compiled upstream only for Windows; swipl on Linux cannot be asked, so every testset names the C lines it follows and the expected
# values are hand-written from them (convention of test_locgap1.jl).
# test/core_lang/test_plat1.jl — on every term type:
#   * dde_error_message (pl-dde.c:69-98) and dde_warning (:100-106): the 12 cases, the default, errn <= 0 reading the instance's last error;
#   * unify_hsz (:108-139): the short string, the string of FASTBUFSIZE-1 characters (queried twice), the failed query, a second query
#     that answers 0; unify_hdata (:141-171): small data, data of FASTBUFSIZE bytes (queried twice), empty data;
#   * get_hsz (:173-195): the NUL-terminated units reach DdeCreateStringHandleW, its failure raises system_error; allocServerHandle and
#     findServerHandle (:197-229): slots in order, the 33rd fails with resource_error(max_dde_handles);
#   * DdeCallback (:231-341) XTYP_CONNECT, XTYP_CONNECT_CONFIRM, XTYP_DISCONNECT, XTYP_EXECUTE over clauses of `win_dde`;
#   * dde_init_constants, dde_initialise and dde_uninitialise (:343-414); the six predicates (:416-672) and the table (:674-682).
# Mutation-tested by tools/mutants/PLAT1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _D = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A scripted DDEML: the strings and data handles it holds, what the next calls answer, and a log of the calls."
mutable struct FakeDde <: LK.dde_api
    log::Vector{String}
    lasterr::Int
    strings::Dict{UInt, String}
    datas::Dict{UInt, Vector{UInt8}}
    next::UInt
    initrc::Int
    initinst::UInt32
    failcreate::Bool
    second_query_zero::Bool
    connect_result::UInt
    transaction_result::UInt
    transactions::Vector{Any}
    accessdata::Union{Nothing, Vector{UInt8}}
    nameservice::UInt
    failn::Int                  # the next `failn` DdeClientTransaction calls answer NULL
    getdata_zero::Bool          # DdeGetData(data, NULL, 0) (the size query) answers 0
    createdata_fail::Bool       # DdeCreateDataHandle answers NULL
    winerror::String            # what WinError() answers
    datacalls::Vector{Any}      # every DdeCreateDataHandle call as (units, cb, hitem, fmt)
end
FakeDde() = FakeDde(
    String[],
    0,
    Dict{UInt, String}(),
    Dict{UInt, Vector{UInt8}}(),
    UInt(100),
    0,
    UInt32(7),
    false,
    false,
    UInt(55),
    UInt(66),
    Any[],
    nothing,
    UInt(1),
    0,
    false,
    false,
    "win error text",
    Any[]
)
LK.DdeGetLastError(a::FakeDde, inst::UInt32) =
    (push!(a.log, "GetLastError $inst"); a.lasterr)
function LK.DdeQueryStringW(a::FakeDde, inst::UInt32, hsz::UInt, cchmax::Int)
    push!(a.log, "Query $hsz $cchmax")
    s = get(a.strings, hsz, "")
    if cchmax == 0
        return (a.second_query_zero ? 0 : length(s), UInt16[])
    end
    u = UInt16.(codeunits(s))
    n = min(length(u), cchmax)
    return (n, u[1:n])
end
function LK.DdeCreateStringHandleW(a::FakeDde, inst::UInt32, units::Vector{UInt16})
    push!(a.log, "CreateString " * join(Int.(units), ","))
    a.failcreate && return UInt(0)
    a.next += 1
    a.strings[a.next] = String(Char.(units[1:(end - 1)]))
    return a.next
end
LK.DdeFreeStringHandle(a::FakeDde, inst::UInt32, hsz::UInt) =
    (push!(a.log, "FreeString $hsz"); nothing)
function LK.DdeGetData(a::FakeDde, data::UInt, cbmax::Int)
    push!(a.log, "GetData $data $cbmax")
    b = get(a.datas, data, UInt8[])
    cbmax == 0 && return (a.getdata_zero ? 0 : length(b), UInt8[])
    n = min(length(b), cbmax)
    return (n, b[1:n])
end
LK.DdeInitializeW(a::FakeDde, flags::UInt32) =
    (push!(a.log, "Initialize $(string(flags; base=16))"); (a.initrc, a.initinst))
LK.DdeUninitialize(a::FakeDde, inst::UInt32) = (push!(a.log, "Uninitialize $inst"); nothing)
LK.DdeNameService(a::FakeDde, inst::UInt32, hsz::UInt, flags::Int) =
    (push!(a.log, "NameService $hsz $flags"); a.nameservice)
LK.DdeConnect(a::FakeDde, inst::UInt32, hs::UInt, ht::UInt) =
    (push!(a.log, "Connect $hs $ht"); a.connect_result)
LK.DdeDisconnect(a::FakeDde, hconv::UInt) = (push!(a.log, "Disconnect $hconv"); nothing)
function LK.DdeClientTransaction(
    a::FakeDde, data, cb::Int, hconv::UInt, hitem::UInt, fmt::Int, xtype::Int, tmo::Int
)
    push!(a.log, "Transaction fmt=$fmt xtype=$(string(xtype; base=16)) tmo=$tmo cb=$cb")
    push!(a.transactions, (data, cb, hconv, hitem, fmt, xtype, tmo))
    if a.failn > 0
        a.failn -= 1
        return UInt(0)
    end
    return a.transaction_result
end
LK.DdeAccessData(a::FakeDde, h::UInt) = a.accessdata
LK.DdeUnaccessData(a::FakeDde, h::UInt) = (push!(a.log, "Unaccess $h"); nothing)
function LK.DdeCreateDataHandle(
    a::FakeDde, inst::UInt32, units::Vector{UInt16}, cb::Int, hitem::UInt, fmt::Int
)
    push!(a.log, "CreateData cb=$cb fmt=$fmt")
    push!(a.datacalls, (copy(units), cb, hitem, fmt))
    a.createdata_fail && return UInt(0)
    a.next += 1
    return a.next
end
LK.DdeFreeDataHandle(a::FakeDde, h::UInt) = (push!(a.log, "FreeData $h"); nothing)
LK.WinError(a::FakeDde) = a.winerror

_dd_state(api=FakeDde()) = LK.dde_state(_D, api)
_dd_ld() = LK.PL_local_data{_D}(LK.PL_global_data{_D}())
_dd_atom(ld, t, s) = LK.PL_put_atom(ld, t, lk_sym(_D, Symbol(s)))
_dd_text(ld, t) = (a=LK.PL_get_atom(ld, t); a === nothing ? nothing : String(lk_name(a)))

"The pending exception's formal as `(name, text of argument 1, text of argument 2)`, and clear the exception (empty text: not an atom)."
function _dd_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 3)
    @test LK._PL_get_arg(ld, 1, ex, f)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    name = String(lk_name(na[1]))
    a1 = a2 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a1 = something(_dd_text(ld, f + 1), "")
    end
    if na[2] >= 2 && LK._PL_get_arg(ld, 2, f, f + 2)
        a2 = something(_dd_text(ld, f + 2), "")
    end
    LK.PL_clear_exception(ld)
    return name, a1, a2
end

"The pending exception's context message, `error(_, context(_, Msg))`'s Msg as text (nothing: not an atom); the exception stays."
function _dd_ctxmsg(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 2, ex, f)
    @test LK._PL_get_arg(ld, 2, f, f + 1)
    return _dd_text(ld, f + 1)
end

@testset "dde_error_message (pl-dde.c:69-98) and dde_warning (:100-106)" begin
    st = _dd_state()
    for (code, text) in (
        (0x4000, "Timeout"), (0x4002, "Timeout"), (0x4005, "Timeout"), (0x400b, "Timeout"),
        (0x4010, "Timeout"),
        (0x4001, "Service busy"), (0x4003, "DDL not initialised"),
        (0x4006, "Invalid parameter"),
        (0x4008, "Memory error"), (0x400a, "No conversation"), (0x4009, "Not processed"),
        (0x400c, "PostMessage() failed"), (0x400d, "Reentrance"), (0x400e, "Server died"),
        (0x5555, "Unknown error")
    )
        @test LK.dde_error_message(st, Int(code)) == text
    end
    # errn <= 0: the last error of the instance (:75-76); 0 is "No error???" (:92)
    st.api.lasterr = 0x4001
    st.dde_instance = UInt32(9)
    @test LK.dde_error_message(st, -1) == "Service busy"
    @test "GetLastError 9" in st.api.log
    st.api.lasterr = 0
    @test LK.dde_error_message(st, 0) == "No error???"
    # errn == 0 asks as well (`errn <= 0`, :73-74): a nonzero last error with errn 0 is that error's text, not "No error???"
    st.api.lasterr = 0x4001
    @test LK.dde_error_message(st, 0) == "Service busy"
    @test count(==("GetLastError 9"), st.api.log) == 3
    # dde_warning: error(dde_error(Cmd, Message), _), returns false (:100-106; pl-error.c:643-652)
    ld = _dd_ld()
    st.api.lasterr = 0x400e
    @test LK.dde_warning(ld, st, "connect") === false
    @test _dd_formal(ld) == ("dde_error", "connect", "Server died")
end

@testset "unify_hsz (pl-dde.c:108-139)" begin
    ld = _dd_ld()
    st = _dd_state()
    st.api.strings[UInt(1)] = "service"
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hsz(ld, st, UInt32(7), t, UInt(1))
    @test _dd_text(ld, t) == "service"
    @test st.api.log == ["Query 1 511"]                   # one query: sizeof(buf)/sizeof(wchar_t)-1 characters
    # a string of FASTBUFSIZE-1 characters or more: asked again for the length, then for the whole (:121-132)
    st = _dd_state()
    st.api.strings[UInt(2)] = "x"^600
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hsz(ld, st, UInt32(7), t, UInt(2))
    @test _dd_text(ld, t) == "x"^600
    @test st.api.log == ["Query 2 511", "Query 2 0", "Query 2 601"]
    # the second query answers 0: the C goes on to unify buf with len 0 (:134-138)
    st = _dd_state()
    st.api.strings[UInt(2)] = "x"^600
    st.api.second_query_zero = true
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hsz(ld, st, UInt32(7), t, UInt(2))
    @test _dd_text(ld, t) == ""
    @test _dd_formal(ld)[1:2] == ("dde_error", "string handle")          # dde_warning("string handle") ran at :136, then the empty atom was unified
    # the first query answers 0: dde_warning("string handle") and false (:115-118)
    st = _dd_state()
    t = LK.PL_new_term_refs(ld, 1)
    @test !LK.unify_hsz(ld, st, UInt32(7), t, UInt(99))
    @test _dd_formal(ld)[1:2] == ("dde_error", "string handle")
end

@testset "unify_hdata (pl-dde.c:141-171)" begin
    ld = _dd_ld()
    st = _dd_state()
    le(s) = reduce(vcat, [UInt8[UInt8(UInt16(c) & 0xff), UInt8(UInt16(c) >> 8)] for c in s]) # UTF-16LE
    st.api.datas[UInt(5)] = vcat(le("hi"), UInt8[0, 0])                  # "hi" and its NUL
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hdata(ld, st, t, UInt(5))
    @test _dd_text(ld, t) == "hi"                                         # len/sizeof(wchar_t)-1 characters
    @test st.api.log == ["GetData 5 512"]
    # exactly sizeof(buf) bytes: the size, then the data (:150-163)
    st = _dd_state()
    st.api.datas[UInt(6)] = vcat(le("y"^255), UInt8[0, 0])               # 512 bytes
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hdata(ld, st, t, UInt(6))
    @test _dd_text(ld, t) == "y"^255
    @test st.api.log == ["GetData 6 512", "GetData 6 0", "GetData 6 512"]
    # no data: dde_warning("data handle") (:144-145)
    st = _dd_state()
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hdata(ld, st, t, UInt(8)) === false
    @test _dd_formal(ld)[1:2] == ("dde_error", "data handle")
    # exactly sizeof(buf) bytes, but the size query answers 0: `len > 0` fails, dde_warning("data handle") and false (:151, :165);
    # no third read; the message is the instance's last error (:100-101)
    st = _dd_state()
    st.api.datas[UInt(6)] = vcat(le("y"^255), UInt8[0, 0])               # 512 bytes
    st.api.getdata_zero = true
    st.api.lasterr = 0x4006
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hdata(ld, st, t, UInt(6)) === false
    @test filter(startswith("GetData"), st.api.log) == ["GetData 6 512", "GetData 6 0"]
    @test _dd_formal(ld) == ("dde_error", "data handle", "Invalid parameter")
    # more than sizeof(buf) bytes: the first read is capped at 512 (== sizeof(buf)), the size query answers 600, the data is read with
    # cbmax = len = 600 (not 512, not 601) and the atom has len/sizeof(wchar_t)-1 = 299 characters (:150-163)
    st = _dd_state()
    st.api.datas[UInt(7)] = vcat(le("z"^299), UInt8[0, 0])               # 600 bytes
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.unify_hdata(ld, st, t, UInt(7))
    @test _dd_text(ld, t) == "z"^299
    @test st.api.log == ["GetData 7 512", "GetData 7 0", "GetData 7 600"]
end

@testset "get_hsz (pl-dde.c:173-195), allocServerHandle and findServerHandle (:197-229)" begin
    ld = _dd_ld()
    st = _dd_state()
    t = LK.PL_new_term_refs(ld, 1)
    _dd_atom(ld, t, "ab")
    h = LK.get_hsz(ld, st, UInt32(7), t)
    @test h !== nothing
    @test st.api.log == ["CreateString 97,98,0"]                          # 0-terminated (the assert of :180)
    # DdeCreateStringHandleW fails: system_error with the Windows message (:189)
    st.api.failcreate = true
    @test LK.get_hsz(ld, st, UInt32(7), t) === nothing
    @test _dd_ctxmsg(ld) == "win error text"                              # the context's message is WinError()
    @test _dd_formal(ld)[1] == "system_error"
    # an empty WinError(): the message is the operation, "DdeCreateStringHandleW" (pl-error.c:698-699 `if ( !msg ) msg = op`)
    st.api.winerror = ""
    @test LK.get_hsz(ld, st, UInt32(7), t) === nothing
    @test _dd_ctxmsg(ld) == "DdeCreateStringHandleW"
    @test _dd_formal(ld)[1] == "system_error"
    st.api.winerror = "win error text"
    # not text: the CVT_EXCEPTION error, nothing (:178)
    t2 = LK.PL_new_term_refs(ld, 1)
    @test LK.get_hsz(ld, st, UInt32(7), t2) === nothing
    @test _dd_formal(ld)[1] == "instantiation_error"
    # slots in order from 0; found by handle; the 33rd (MAX_CONVERSATIONS = 32) fails
    st = _dd_state()
    for i in 0:31
        @test LK.allocServerHandle(ld, st, UInt(1000 + i)) == i
    end
    @test LK.findServerHandle(st, UInt(1005)) == 5
    @test LK.findServerHandle(st, UInt(4)) == -1
    @test LK.allocServerHandle(ld, st, UInt(2000)) == -1
    @test _dd_formal(ld) == ("resource_error", "max_dde_handles", "")
end

# `win_dde:'$dde_connect'(topic, service, 1)` and the like, as facts of the module the callback calls.
function _dd_clause!(ld, name::String, args...)
    gd = LK._query_gd(ld)
    m = LK.lookupModule(gd, lk_sym(_D, :win_dde))
    pr = LK.lookupProcedure(lk_sym(_D, Symbol(name)), length(args), m)
    cl = LK.compileClause(
        gd, ld, mk_expr(_D, _D[lk_sym(_D, Symbol(name)), args...]), nothing, pr, m
    )
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
end

@testset "DdeCallback (pl-dde.c:231-341) and dde_init_constants, dde_uninitialise (:343-385)" begin
    ld = _dd_ld()
    st = _dd_state()
    st.api.strings[UInt(10)] = "topic"
    st.api.strings[UInt(11)] = "service"
    LK.dde_init_constants(ld, st)
    @test st.constants_done
    @test st.FUNCTOR_dde_connect3[2] == 3 && st.FUNCTOR_dde_request4[2] == 4 &&
        st.FUNCTOR_dde_disconnect1[2] == 1
    st.dde_instance = UInt32(7)
    _dd_clause!(
        ld, "\$dde_connect", lk_sym(_D, :topic), lk_sym(_D, :service), lk_gnd(_D, 1)
    )
    # XTYP_CONNECT: hsz2 is the topic, hsz1 the service, argv+2 is 1 for dwData2 != 0 (:238-253)
    @test LK.DdeCallback(
        ld, st, LK.XTYP_CONNECT, 0, UInt(0), UInt(11), UInt(10), UInt(0), UInt(0), UInt(1)
    ) == 1
    @test LK.DdeCallback(
        ld, st, LK.XTYP_CONNECT, 0, UInt(0), UInt(11), UInt(10), UInt(0), UInt(0), UInt(0)
    ) == 0
    # both calls asked for the topic (hsz2 = 10) and then the service (hsz1 = 11), 511 characters at most (:243-244)
    @test st.api.log == ["Query 10 511", "Query 11 511", "Query 10 511", "Query 11 511"]
    # XTYP_CONNECT_CONFIRM: the connection takes slot 0 (:255-269); a disconnect clears it (:271-285)
    _dd_clause!(
        ld, "\$dde_connect_confirm", lk_sym(_D, :topic), lk_sym(_D, :service), lk_gnd(_D, 0)
    )
    _dd_clause!(ld, "\$dde_disconnect", lk_gnd(_D, 0))
    n0 = length(st.api.log)
    @test LK.DdeCallback(
        ld,
        st,
        LK.XTYP_CONNECT_CONFIRM,
        0,
        UInt(321),
        UInt(11),
        UInt(10),
        UInt(0),
        UInt(0),
        UInt(0)
    ) == 0
    @test st.server_handle[1] == 321
    # slot 0 is a valid index (`plhandle >= 0`, :258): the clause's arguments were built, topic (hsz2) first, then the service (hsz1) (:262-264)
    @test st.api.log[(n0 + 1):end] == ["Query 10 511", "Query 11 511"]
    @test LK.DdeCallback(
        ld,
        st,
        LK.XTYP_DISCONNECT,
        0,
        UInt(321),
        UInt(0),
        UInt(0),
        UInt(0),
        UInt(0),
        UInt(0)
    ) == 0
    @test st.server_handle[1] == 0
    # XTYP_EXECUTE: DDE_FACK when win_dde:'$dde_execute'(Handle, Item, Text) succeeds, and the data handle is freed (:287-306)
    st.server_handle[3] = UInt(321)
    st.api.datas[UInt(12)] = UInt8[UInt8('g'), 0, 0, 0]
    _dd_clause!(ld, "\$dde_execute", lk_gnd(_D, 2), lk_sym(_D, :topic), lk_sym(_D, :g))
    @test LK.DdeCallback(
        ld, st, LK.XTYP_EXECUTE, 0, UInt(321), UInt(10), UInt(0), UInt(12), UInt(0), UInt(0)
    ) == LK.DDE_FACK
    @test "FreeData 12" in st.api.log
    # the clause fails for an unknown conversation handle (plhandle -1 is not 2): DDE_FNOTPROCESSED (0), the data handle freed again (:289, :299-302)
    @test LK.DdeCallback(
        ld, st, LK.XTYP_EXECUTE, 0, UInt(999), UInt(10), UInt(0), UInt(12), UInt(0), UInt(0)
    ) == LK.DDE_FNOTPROCESSED
    @test count(==("FreeData 12"), st.api.log) == 2
    # XTYP_REQUEST with CF_UNICODETEXT: win_dde:'$dde_request'(Handle, Topic, Item, Value) gives Value, the data handle is made over the
    # text with (len+1)*sizeof(wchar_t) = 12 bytes in CF_UNICODETEXT and answered (:309-337); the fake hands out 101 first
    st.api.strings[UInt(13)] = "item"
    _dd_clause!(
        ld,
        "\$dde_request",
        lk_gnd(_D, 2),
        lk_sym(_D, :topic),
        lk_sym(_D, :item),
        lk_sym(_D, :hello)
    )
    @test LK.DdeCallback(
        ld,
        st,
        LK.XTYP_REQUEST,
        LK.CF_UNICODETEXT,
        UInt(321),
        UInt(10),
        UInt(13),
        UInt(0),
        UInt(0),
        UInt(0)
    ) == 101
    @test "CreateData cb=12 fmt=13" in st.api.log
    # the data handle is made over "hello" and its NUL, 12 bytes, for the ITEM (hsz2 = 13, not the topic hsz1 = 10), in CF_UNICODETEXT (:324-328)
    @test st.api.datacalls == [(UInt16[0x68, 0x65, 0x6c, 0x6c, 0x6f, 0], 12, UInt(13), 13)]
    # the same with CF_TEXT: NULL and no data handle (:311 `if ( fmt == CF_UNICODETEXT )`)
    @test LK.DdeCallback(
        ld,
        st,
        LK.XTYP_REQUEST,
        LK.CF_TEXT,
        UInt(321),
        UInt(10),
        UInt(13),
        UInt(0),
        UInt(0),
        UInt(0)
    ) == 0
    @test count(startswith("CreateData"), st.api.log) == 1
    # an unknown conversation handle is -1 and the clause fails: NULL (:318, :322)
    @test LK.DdeCallback(
        ld,
        st,
        LK.XTYP_REQUEST,
        LK.CF_UNICODETEXT,
        UInt(999),
        UInt(10),
        UInt(13),
        UInt(0),
        UInt(0),
        UInt(0)
    ) == 0
    @test count(startswith("CreateData"), st.api.log) == 1
    # dde_init_constants a second time leaves everything the same: `static int done` (:343-345)
    m = st.MODULE_dde
    st.FUNCTOR_dde_execute3 = nothing
    LK.dde_init_constants(ld, st)
    @test st.MODULE_dde === m && st.FUNCTOR_dde_execute3 === nothing &&
        st.FUNCTOR_dde_connect3[2] == 3
    # an unknown type answers NULL (:339-340)
    @test LK.DdeCallback(
        ld, st, 0x9999 % Int, 0, UInt(0), UInt(0), UInt(0), UInt(0), UInt(0), UInt(0)
    ) == 0
    # XTYP_CONNECT_CONFIRM whose topic handle (hsz2 = 99) is unknown: the first unify_hsz fails (the last error is asked) and `&&` stops there,
    # the service handle is not queried (:262-263)
    n0 = length(st.api.log)
    @test LK.DdeCallback(
        ld,
        st,
        LK.XTYP_CONNECT_CONFIRM,
        0,
        UInt(500),
        UInt(11),
        UInt(99),
        UInt(0),
        UInt(0),
        UInt(0)
    ) == 0
    @test st.api.log[(n0 + 1):end] == ["Query 99 511", "GetLastError 7"]
    LK.PL_clear_exception(ld)
    # dde_uninitialise: the instance is released, the functors are cleared, the `done` flag stays (:367-385)
    LK.dde_uninitialise(st)
    @test st.dde_instance == 0 && "Uninitialize 7" in st.api.log
    @test st.FUNCTOR_dde_connect3 === nothing && st.FUNCTOR_dde_execute3 === nothing &&
        st.constants_done
    @test st.FUNCTOR_dde_connect_confirm3 === nothing &&
        st.FUNCTOR_dde_disconnect1 === nothing && st.FUNCTOR_dde_request4 === nothing
    # a second call: no instance, so no second DdeUninitialize (:371-375)
    LK.dde_uninitialise(st)
    @test count(startswith("Uninitialize"), st.api.log) == 1
end

# src/pl-dde-win.jl (ORIGINAL): the constants of the state are not made (`dde_init_constants` has not run), so `DdeCallback` throws.
@testset "an exception that ends the callback waits for the thread's next predicate (S13SA1)" begin
    ld = _dd_ld()
    n = LK.MAX_CONVERSATIONS
    st = LK.dde_win32_state(ld, zeros(UInt, n), zeros(UInt, n), ReentrantLock())
    ty, z = UInt32(LK.XTYP_CONNECT), UInt(0)
    @test LK.dde_win32_callback(st.api, ty, UInt32(0), z, z, z, z, z, z) == 0
    call() = LK._dde_call((l, s, t0) -> true, ld, st, 0, s -> nothing)
    e = try
        call()
        nothing
    catch err
        err
    end
    @test e isa LK.dde_callback_error
    @test occursin("the DDE constants are not initialised", sprint(showerror, e))
    @test call() == LK.FTRUE                                # thrown once
end

@testset "dde_initialise (pl-dde.c:387-414)" begin
    ld = _dd_ld()
    st = _dd_state()
    @test LK.dde_initialise(ld, st) == 7
    @test st.dde_instance == 7 && st.thread_exit_registered == 1
    @test st.api.log == ["Initialize 194000"]                             # APPCLASS_STANDARD|CBF_FAIL_ADVISES|CBF_FAIL_POKES|CBF_SKIP_*
    @test LK.dde_initialise(ld, st) == 7 && length(st.api.log) == 1        # the instance exists: no second call
    st = _dd_state()
    st.api.initrc = 0x4003
    st.api.initinst = UInt32(0)
    @test LK.dde_initialise(ld, st) == 0
    @test st.thread_exit_registered == 0
    @test _dd_formal(ld)[1:2] == ("dde_error", "initialise")
end

@testset "the six predicates (pl-dde.c:416-672) and the table (:674-682)" begin
    ld = _dd_ld()
    names = [(n, a) for (n, a, _, _) in LK.PL_predicates_from_dde]
    @test names == [("\$dde_register_service", 2), ("open_dde_conversation", 3),
        ("close_dde_conversation", 1),
        ("dde_request", 4), ("dde_execute", 3), ("dde_poke", 4)]
    # $dde_register_service: on registers with DNS_REGISTER|DNS_FILTERON (5), off unregisters (2) and frees the handle (:416-443)
    st = _dd_state()
    t = LK.PL_new_term_refs(ld, 2)
    _dd_atom(ld, t, "svc")
    _dd_atom(ld, t + 1, "true")
    @test LK.dde_register_service(ld, st, t)
    @test any(startswith("NameService"), st.api.log) && "NameService 101 5" in st.api.log &&
        !any(startswith("FreeString"), st.api.log)
    _dd_atom(ld, t + 1, "false")
    @test LK.dde_register_service(ld, st, t)
    @test "NameService 102 2" in st.api.log && "FreeString 102" in st.api.log
    _dd_atom(ld, t + 1, "maybe")
    @test !LK.dde_register_service(ld, st, t)
    @test _dd_formal(ld)[1:2] == ("type_error", "bool")
    # DdeNameService answers 0: unregistering is false and raises nothing (:432-434); registering frees the handle and raises (:436-440)
    st = _dd_state()
    st.api.nameservice = UInt(0)
    t = LK.PL_new_term_refs(ld, 2)
    _dd_atom(ld, t, "svc")
    _dd_atom(ld, t + 1, "false")
    @test !LK.dde_register_service(ld, st, t)
    @test "FreeString 101" in st.api.log && LK.PL_exception(ld, 0) == 0
    _dd_atom(ld, t + 1, "true")
    @test !LK.dde_register_service(ld, st, t)
    @test "FreeString 102" in st.api.log
    @test _dd_formal(ld)[1:2] == ("dde_error", "register_request")
    # open_dde_conversation: Connect, the slot index unified, both string handles freed (:445-498)
    st = _dd_state()
    t = LK.PL_new_term_refs(ld, 3)
    _dd_atom(ld, t, "svc")
    _dd_atom(ld, t + 1, "top")
    @test LK.open_dde_conversation(ld, st, t)
    @test LK.PL_get_integer(ld, t + 2) == 0 && st.conv_handle[1] == 55
    @test "FreeString 101" in st.api.log && "FreeString 102" in st.api.log
    # a refused connection leaves the slot free and raises dde_error(connect, _) (:481-485)
    st.api.connect_result = UInt(0)
    t = LK.PL_new_term_refs(ld, 3)
    _dd_atom(ld, t, "svc")
    _dd_atom(ld, t + 1, "top")
    @test !LK.open_dde_conversation(ld, st, t)
    @test st.conv_handle[2] == 0 && _dd_formal(ld)[1:2] == ("dde_error", "connect")
    # every slot taken: resource_error(max_dde_handles), no DdeConnect, both string handles freed (:473-476, :487-491)
    st = _dd_state()
    st.conv_handle .= UInt(9)
    t = LK.PL_new_term_refs(ld, 3)
    _dd_atom(ld, t, "svc")
    _dd_atom(ld, t + 1, "top")
    @test !LK.open_dde_conversation(ld, st, t)
    @test _dd_formal(ld) == ("resource_error", "max_dde_handles", "")
    @test !any(startswith("Connect"), st.api.log) && "FreeString 101" in st.api.log &&
        "FreeString 102" in st.api.log
    @test all(==(UInt(9)), st.conv_handle)
    # only slot 0 taken: the first free slot, index 1, answers (:466-471)
    st = _dd_state()
    st.conv_handle[1] = UInt(9)
    t = LK.PL_new_term_refs(ld, 3)
    _dd_atom(ld, t, "svc")
    _dd_atom(ld, t + 1, "top")
    @test LK.open_dde_conversation(ld, st, t)
    @test LK.PL_get_integer(ld, t + 2) == 1 && st.conv_handle[1] == 9 &&
        st.conv_handle[2] == 55
    # close_dde_conversation: bad handle types, unknown handle, then Disconnect and the slot cleared (:500-531)
    h = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_integer(ld, h, 40)
    @test !LK.close_dde_conversation(ld, st, h) &&
        _dd_formal(ld)[1:2] == ("type_error", "dde_handle")
    LK.PL_put_integer(ld, h, 32)                                          # h >= MAX_CONVERSATIONS (:505)
    @test !LK.close_dde_conversation(ld, st, h) &&
        _dd_formal(ld)[1:2] == ("type_error", "dde_handle")
    LK.PL_put_integer(ld, h, -1)                                          # h < 0 (:505)
    @test !LK.close_dde_conversation(ld, st, h) &&
        _dd_formal(ld)[1:2] == ("type_error", "dde_handle")
    LK.PL_put_integer(ld, h, 31)                                          # the last slot, empty (:508)
    @test !LK.close_dde_conversation(ld, st, h) &&
        _dd_formal(ld)[1:2] == ("existence_error", "dde_handle")
    LK.PL_put_integer(ld, h, 5)
    @test !LK.close_dde_conversation(ld, st, h) &&
        _dd_formal(ld)[1:2] == ("existence_error", "dde_handle")
    LK.PL_put_integer(ld, h, 0)
    @test LK.close_dde_conversation(ld, st, h) && st.conv_handle[1] == 0 &&
        "Disconnect 9" in st.api.log && st.conv_handle[2] == 55       # handle 0 is slot 0 (pl-dde.c: conv_handle[chdl])
    # dde_execute and dde_poke: the timeout of 0 becomes TIMEOUT_VERY_LONG, byte counts are (len+1)*2 (:594-672)
    st = _dd_state()
    st.conv_handle[1] = UInt(55)
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "go")
    LK.PL_put_integer(ld, t + 2, 0)
    @test LK.dde_execute(ld, st, t)
    @test "CreateData cb=6 fmt=13" in st.api.log
    @test st.api.transactions[1][2:end] ==
        (-1, UInt(55), UInt(0), 0, LK.XTYP_EXECUTE, 0x7fffffff)
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "item")
    _dd_atom(ld, t + 2, "dat")
    LK.PL_put_integer(ld, t + 3, 25)
    @test LK.dde_poke(ld, st, t)
    @test st.api.transactions[2][1] == UInt16[0x64, 0x61, 0x74, 0] &&
        st.api.transactions[2][2] == 8
    @test st.api.transactions[2][5:7] == (LK.CF_UNICODETEXT, LK.XTYP_POKE, 25)
    # the execute transaction carries the data handle (101, the fake's first); the poke one the connection and the item's handle (102) (:659-662)
    @test st.api.transactions[1][1] == UInt(101)
    @test st.api.transactions[2][3:4] == (UInt(55), UInt(102))
    # a timeout of 0 or less is TIMEOUT_VERY_LONG for the poke as well (:656-657)
    tz = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_integer(ld, tz, 0)
    _dd_atom(ld, tz + 1, "item")
    _dd_atom(ld, tz + 2, "dat")
    LK.PL_put_integer(ld, tz + 3, 0)
    @test LK.dde_poke(ld, st, tz)
    @test st.api.transactions[3][7] == 2147483647
    LK.PL_put_integer(ld, tz + 3, -3)
    @test LK.dde_poke(ld, st, tz)
    @test st.api.transactions[4][7] == 2147483647
    st.api.transaction_result = UInt(0)
    @test !LK.dde_poke(ld, st, t) && _dd_formal(ld)[1:2] == ("dde_error", "poke")          # :665
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "go")
    LK.PL_put_integer(ld, t + 2, 0)
    @test !LK.dde_execute(ld, st, t) && _dd_formal(ld)[1:2] == ("dde_error", "execute")    # :628
    # DdeCreateDataHandle answers NULL: dde_warning("dde_execute/3") and no transaction (:616-620)
    st = _dd_state()
    st.conv_handle[1] = UInt(55)
    st.api.createdata_fail = true
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "go")
    LK.PL_put_integer(ld, t + 2, 0)
    @test !LK.dde_execute(ld, st, t)
    @test _dd_formal(ld) == ("dde_error", "dde_execute/3", "No error???")
    @test isempty(st.api.transactions)
    # dde_request: CF_UNICODETEXT first, then CF_TEXT; the answer is a string (:537-592)
    st = _dd_state()
    st.conv_handle[1] = UInt(55)
    st.api.accessdata = UInt8[UInt8('o'), 0, UInt8('k'), 0, 0, 0]
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "item")
    LK.PL_put_integer(ld, t + 3, 0)
    @test LK.dde_request(ld, st, t)
    txt = LK.PL_get_text(ld, t + 2, UInt32(LK.CVT_STRING))              # the unicode answer "ok" up to its NUL (:581)
    @test txt !== nothing && LK.text_string(txt) == "ok"
    @test st.api.transactions[1][7] == 2147483647                       # a timeout of 0 is TIMEOUT_VERY_LONG (:561-562)
    @test count(startswith("Transaction fmt=13"), st.api.log) == 1 &&
        !any(startswith("Transaction fmt=1 "), st.api.log)
    st.api.transaction_result = UInt(0)
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "item")
    LK.PL_put_integer(ld, t + 3, 0)
    @test !LK.dde_request(ld, st, t) && _dd_formal(ld)[1:2] == ("dde_error", "request")
    @test count(startswith("Transaction fmt=1 "), st.api.log) == 1        # CF_TEXT was tried after CF_UNICODETEXT failed
    # CF_UNICODETEXT refused, CF_TEXT answers: an ANSI string up to its 0 byte (:577-579); a timeout of -5 is TIMEOUT_VERY_LONG (:561-562);
    # the transaction is (NULL, 0, conv_handle[hdl], Hitem, fmt, XTYP_REQUEST, tmo) with the item's handle the fake's first (101)
    st = _dd_state()
    st.conv_handle[1] = UInt(55)
    st.api.failn = 1
    st.api.accessdata = UInt8[UInt8('o'), UInt8('k'), 0, UInt8('x')]
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "item")
    LK.PL_put_integer(ld, t + 3, -5)
    @test LK.dde_request(ld, st, t)
    txt = LK.PL_get_text(ld, t + 2, UInt32(LK.CVT_STRING))
    @test txt !== nothing && LK.text_string(txt) == "ok"
    @test st.api.transactions == [
        (nothing, 0, UInt(55), UInt(101), LK.CF_UNICODETEXT, LK.XTYP_REQUEST, 2147483647),
        (nothing, 0, UInt(55), UInt(101), LK.CF_TEXT, LK.XTYP_REQUEST, 2147483647)
    ]
    @test "Unaccess 66" in st.api.log && "FreeString 101" in st.api.log
    # the transaction succeeds but the data cannot be accessed: dde_error(access_data, _) (:585)
    st = _dd_state()
    st.conv_handle[1] = UInt(55)
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_integer(ld, t, 0)
    _dd_atom(ld, t + 1, "item")
    LK.PL_put_integer(ld, t + 3, 7)
    @test !LK.dde_request(ld, st, t) && _dd_formal(ld)[1:2] == ("dde_error", "access_data")
    @test st.api.transactions[1][7] == 7 && !any(startswith("Unaccess"), st.api.log)
end

@testset "the UTF-16 helpers (src/pl-dde.jl; wchar_t is 16 bits on Windows)" begin
    @test LK._dde_utf16(UInt32[0x61, 0x1f600]) == UInt16[0x61, 0xd83d, 0xde00]
    @test LK._dde_wchars(UInt16[0x61, 0xd83d, 0xde00], 3) == UInt32[0x61, 0x1f600]
    @test LK._dde_wchars(UInt16[0x61, 0xd83d], 2) == UInt32[0x61, 0xd83d]        # a lone surrogate stays
    @test LK._dde_units(UInt8[0x61, 0, 0x62, 0x30], 2) == UInt16[0x61, 0x3062]
    @test LK._dde_unitslen(UInt16[1, 2, 0, 3]) == 2 && LK._dde_unitslen(UInt16[1, 2]) == 2
    # the seam's default refuses every DDEML call by name
    api = LK.dde_refusal_api{_D}()
    refusals = (
        ("DdeGetLastError", () -> LK.DdeGetLastError(api, UInt32(1))),
        ("DdeQueryStringW", () -> LK.DdeQueryStringW(api, UInt32(1), UInt(1), 0)),
        (
            "DdeCreateStringHandleW",
            () -> LK.DdeCreateStringHandleW(api, UInt32(1), UInt16[0])
        ),
        ("DdeFreeStringHandle", () -> LK.DdeFreeStringHandle(api, UInt32(1), UInt(1))),
        ("DdeGetData", () -> LK.DdeGetData(api, UInt(1), 0)),
        ("DdeInitializeW", () -> LK.DdeInitializeW(api, UInt32(0))),
        ("DdeUninitialize", () -> LK.DdeUninitialize(api, UInt32(1))),
        ("DdeNameService", () -> LK.DdeNameService(api, UInt32(1), UInt(1), 1)),
        ("DdeConnect", () -> LK.DdeConnect(api, UInt32(1), UInt(1), UInt(2))),
        ("DdeDisconnect", () -> LK.DdeDisconnect(api, UInt(1))),
        (
            "DdeClientTransaction",
            () -> LK.DdeClientTransaction(api, nothing, 0, UInt(1), UInt(1), 1, 1, 1)
        ),
        ("DdeAccessData", () -> LK.DdeAccessData(api, UInt(1))),
        ("DdeUnaccessData", () -> LK.DdeUnaccessData(api, UInt(1))),
        (
            "DdeCreateDataHandle",
            () -> LK.DdeCreateDataHandle(api, UInt32(1), UInt16[0], 0, UInt(1), 1)
        ),
        ("DdeFreeDataHandle", () -> LK.DdeFreeDataHandle(api, UInt(1))),
        ("WinError", () -> LK.WinError(api))
    )
    for (name, call) in refusals
        e = try
            call()
            nothing
        catch err
            err
        end
        @test e isa LK.NotPortedError
        @test e.what ==
            "the DDEML call `$name` (Windows only, pl-dde.c): no Julia equivalent"
        @test e.step == "PLAT1" && String(lk_name(e.culprit)) == name
    end
end
