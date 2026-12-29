# UPSTREAM: swipl-devel packages/tipc/tipcutils/tipc-config.c @ 55403caaa318
# CLASS: code
# COPYRIGHT: Copyright (c) 2004-2006, Ericsson AB
# COPYRIGHT: Copyright (c) 2005-2006, Wind River Systems
# COPYRIGHT: All rights reserved.
# COPYRIGHT:
# COPYRIGHT: Redistribution and use in source and binary forms, with or without
# COPYRIGHT: modification, are permitted provided that the following conditions are met:
# COPYRIGHT:
# COPYRIGHT: 1. Redistributions of source code must retain the above copyright
# COPYRIGHT:    notice, this list of conditions and the following disclaimer.
# COPYRIGHT: 2. Redistributions in binary form must reproduce the above copyright
# COPYRIGHT:    notice, this list of conditions and the following disclaimer in the
# COPYRIGHT:    documentation and/or other materials provided with the distribution.
# COPYRIGHT: 3. Neither the names of the copyright holders nor the names of its
# COPYRIGHT:    contributors may be used to endorse or promote products derived from
# COPYRIGHT:    this software without specific prior written permission.
# COPYRIGHT:
# COPYRIGHT: THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
# COPYRIGHT: AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
# COPYRIGHT: IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
# COPYRIGHT: ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE
# COPYRIGHT: LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
# COPYRIGHT: CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
# COPYRIGHT: SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
# COPYRIGHT: INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
# COPYRIGHT: CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
# COPYRIGHT: ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
# COPYRIGHT: POSSIBILITY OF SUCH DAMAGE.
# COPYRIGHT:
#
# S13CLIBC2: the TIPC configuration tool, a command line program over the kernel's TIPC configuration service (Netlink
# for the own node, a TIPC socket for another one). packages/tipc/CMakeLists.txt does not build it. The code upstream
# keeps under `#if 0` is not here: port statistics (`show_port_stats`, `reset_port_stats`), `media_addr_string2`, `get_peer_address`, link
# blocking (`link_block`, `link_unblock`), the zone master (`zone_master_node`, `get_zone_master`, `start_zone_master`, `kill_zone_master`,
# `zone_master_main`).
#
# DIVERGES (named once here, cited by the functions):
#   (1) the program is a function: `argv` (with the program name first) and the standard streams are arguments;
#       `exit(n)` throws `tipc_config_exit`, whose status `tipc_config_main` returns; a descriptor that upstream
#       leaves to the end of the process is closed by the function that made it;
#   (2) the static variables are the fields of `tipc_config_t`; static text buffers are Julia strings, so names and
#       arguments have no fixed size where they are only printed;
#   (3) `VERSION` is the argument `version`: no build file of the package defines the macro;
#   (4) the node that is configured is a type parameter: `tipc_config_kernel` makes the system calls;
#   (5) bytes that upstream sends without having set them are zero.

# ── <linux/tipc_config.h>, <linux/genetlink.h> ────────────────────────────────────────────────────

const TIPC_CMD_NOOP = 0x0000
const TIPC_CMD_GET_NODES = 0x0001
const TIPC_CMD_GET_MEDIA_NAMES = 0x0002
const TIPC_CMD_GET_BEARER_NAMES = 0x0003
const TIPC_CMD_GET_LINKS = 0x0004
const TIPC_CMD_SHOW_NAME_TABLE = 0x0005
const TIPC_CMD_SHOW_PORTS = 0x0006
const TIPC_CMD_SHOW_LINK_STATS = 0x000b
const TIPC_CMD_GET_REMOTE_MNG = 0x4003
const TIPC_CMD_GET_MAX_PORTS = 0x4004
const TIPC_CMD_GET_MAX_PUBL = 0x4005
const TIPC_CMD_GET_MAX_SUBSCR = 0x4006
const TIPC_CMD_GET_MAX_ZONES = 0x4007
const TIPC_CMD_GET_MAX_CLUSTERS = 0x4008
const TIPC_CMD_GET_MAX_NODES = 0x4009
const TIPC_CMD_GET_MAX_SLAVES = 0x400a
const TIPC_CMD_GET_NETID = 0x400b
const TIPC_CMD_ENABLE_BEARER = 0x4101
const TIPC_CMD_DISABLE_BEARER = 0x4102
const TIPC_CMD_SET_LINK_TOL = 0x4107
const TIPC_CMD_SET_LINK_PRI = 0x4108
const TIPC_CMD_SET_LINK_WINDOW = 0x4109
const TIPC_CMD_SET_LOG_SIZE = 0x410a
const TIPC_CMD_DUMP_LOG = 0x410b
const TIPC_CMD_RESET_LINK_STATS = 0x410c
const TIPC_CMD_SET_NODE_ADDR = 0x8001
const TIPC_CMD_SET_REMOTE_MNG = 0x8003
const TIPC_CMD_SET_MAX_PORTS = 0x8004
const TIPC_CMD_SET_MAX_PUBL = 0x8005
const TIPC_CMD_SET_MAX_SUBSCR = 0x8006
const TIPC_CMD_SET_MAX_ZONES = 0x8007
const TIPC_CMD_SET_MAX_CLUSTERS = 0x8008
const TIPC_CMD_SET_MAX_NODES = 0x8009
const TIPC_CMD_SET_MAX_SLAVES = 0x800a
const TIPC_CMD_SET_NETID = 0x800b

const TIPC_TLV_UNSIGNED = 0x0002
const TIPC_TLV_ULTRA_STRING = 0x0005
const TIPC_TLV_ERROR_STRING = 0x0010
const TIPC_TLV_NET_ADDR = 0x0011
const TIPC_TLV_MEDIA_NAME = 0x0012
const TIPC_TLV_BEARER_NAME = 0x0013
const TIPC_TLV_LINK_NAME = 0x0014
const TIPC_TLV_NODE_INFO = 0x0015
const TIPC_TLV_LINK_INFO = 0x0016
const TIPC_TLV_BEARER_CONFIG = 0x0017
const TIPC_TLV_LINK_CONFIG = 0x0018
const TIPC_TLV_NAME_TBL_QUERY = 0x0019

const TIPC_MEDIA_LINK_PRI = UInt32(32)                          # TIPC_MAX_LINK_PRI + 1
const TIPC_NTQ_ALLTYPES = 0x80000000
const TIPC_MAX_BEARER_NAME = 32
const TIPC_MAX_LINK_NAME = 68
const TIPC_CRITICAL_IMPORTANCE = Cint(3)
const TIPC_CFG_SRV = UInt32(0)
const TIPC_GENL_NAME = "TIPC"
const TIPC_GENL_CMD = 0x01
const SIZEOF_TIPC_GENLMSGHDR = 8                                # dest (4), cmd (2), reserved (2)
const SIZEOF_TLV_DESC = 4                                       # tlv_len (2), tlv_type (2)
const SIZEOF_TIPC_CFG_MSG_HDR = 16                              # tcm_len (4), type (2), flags (2), reserved
const TCM_F_REQUEST = 0x0001

const AF_NETLINK = Cint(16)
const NETLINK_GENERIC = Cint(16)
const SO_RCVBUF = Cint(8)
const POLLOUT = Cint(4)
const NLMSG_HDRLEN = 16                                         # len (4), type (2), flags (2), seq (4), pid (4)
const GENL_HDRLEN = 4                                           # cmd (1), version (1), reserved (2)
const NLM_F_REQUEST = 0x0001
const NLMSG_ERROR = 0x0002
const GENL_ID_CTRL = 0x0010
const CTRL_CMD_GETFAMILY = 0x03
const CTRL_ATTR_FAMILY_ID = 0x0001
const CTRL_ATTR_FAMILY_NAME = 0x0002
const GENL_NAMSIZ = 16
const NLA_HDRLEN = 4                                            # nla_len (2), nla_type (2)
const SIZEOF_SOCKADDR_NL = 12                                   # family (2), pad (2), pid (4), groups (4)

# ORIGINAL (S13CLIBC2): a `__u16` at the 0-based byte offset `off` of a C structure held in bytes (little endian).
_tipc_u16(mem::Vector{UInt8}, off::Int)::UInt16 =
    UInt16(mem[off + 1]) | (UInt16(mem[off + 2]) << 8)

# ORIGINAL (S13CLIBC2): store a `__u16` (little endian) at the 0-based byte offset `off`.
function _tipc_u16!(mem::Vector{UInt8}, off::Int, v::UInt16)::Nothing
    mem[off + 1] = v % UInt8
    mem[off + 2] = (v >> 8) % UInt8
    return nothing
end

# ORIGINAL (S13CLIBC2): the C string at the 0-based byte offset `off`: up to its NUL, at most `max` bytes.
function _tipc_cstring(mem::Vector{UInt8}, off::Int, max::Int=length(mem) - off)::String
    n = 0
    while n < max && mem[off + n + 1] != 0x00
        n += 1
    end
    return String(mem[(off + 1):(off + n)])
end

# ORIGINAL (S13CLIBC2): copy at most `max` bytes of `str` to the 0-based byte offset `off`.
function _tipc_put_string!(mem::Vector{UInt8}, off::Int, str::String, max::Int)::Nothing
    n = min(ncodeunits(str), max)
    copyto!(mem, off + 1, codeunits(str), 1, n)
    return nothing
end

# ORIGINAL (S13CLIBC2): `TLV_ALIGN` and `TCM_ALIGN` of <linux/tipc_config.h>, `NLA_ALIGN` of <linux/netlink.h>: up to a
# multiple of 4.
_tipc_align4(n::Int)::Int = (n + 3) & ~3

# ORIGINAL (S13CLIBC2): `TLV_SPACE` of <linux/tipc_config.h>.
"The room of a TLV item with `datalen` bytes of data, its descriptor and its padding included."
TLV_SPACE(datalen::Int)::Int = _tipc_align4(SIZEOF_TLV_DESC + datalen)

# ORIGINAL (S13CLIBC2): `TLV_CHECK` with `TLV_OK` of <linux/tipc_config.h>; both take the room as a `__u16`.
"Is there an item of type `exp_type` at the offset `tlv` of `mem`, of which `space` bytes are left?"
function TLV_CHECK(mem::Vector{UInt8}, tlv::Int, space::UInt32, exp_type::UInt16)::Bool
    space16 = Int(space % UInt16)
    return space16 >= TLV_SPACE(0) &&
           Int(ntoh(_tipc_u16(mem, tlv))) <= space16 &&
           ntoh(_tipc_u16(mem, tlv + 2)) == exp_type
end

# ORIGINAL (S13CLIBC2): `TLV_SET` of <linux/tipc_config.h>.
"Write an item of type `type` with `data` to the start of `mem`; the room it takes."
function TLV_SET(mem::Vector{UInt8}, type::UInt16, data::Vector{UInt8})::Int
    len = length(data)
    tlv_len = SIZEOF_TLV_DESC + len
    _tipc_u16!(mem, 2, hton(type))
    _tipc_u16!(mem, 0, hton(tlv_len % UInt16))
    copyto!(mem, tlv_len - len + 1, data, 1, len)
    for i in (tlv_len + 1):TLV_SPACE(len)
        mem[i] = 0x00
    end
    return TLV_SPACE(len)
end

# ORIGINAL (S13CLIBC2): `struct tlv_list_desc` of <linux/tipc_config.h>; `tlv_ptr` is the item's offset in `mem`.
mutable struct tlv_list_desc
    const mem::Vector{UInt8}
    tlv_ptr::Int
    tlv_space::UInt32                   # the bytes from the current item to the end of the list
end

# ORIGINAL (S13CLIBC2): `TLV_LIST_INIT`, `TLV_LIST_EMPTY`, `TLV_LIST_CHECK`, `TLV_LIST_DATA`, `TLV_LIST_STEP` of
# <linux/tipc_config.h>.
TLV_LIST_INIT(data::Vector{UInt8}, space::UInt32)::tlv_list_desc =
    tlv_list_desc(data, 0, space)
TLV_LIST_EMPTY(list::tlv_list_desc)::Bool = list.tlv_space == 0
TLV_LIST_CHECK(list::tlv_list_desc, exp_type::UInt16)::Bool =
    TLV_CHECK(list.mem, list.tlv_ptr, list.tlv_space, exp_type)
TLV_LIST_DATA(list::tlv_list_desc)::Int = list.tlv_ptr + SIZEOF_TLV_DESC
function TLV_LIST_STEP(list::tlv_list_desc)::Nothing
    tlv_space = _tipc_align4(Int(ntoh(_tipc_u16(list.mem, list.tlv_ptr)))) % UInt16
    list.tlv_ptr += tlv_space
    list.tlv_space -= tlv_space
    return nothing
end

# ── the program's state ───────────────────────────────────────────────────────────────────────────

# PORT: tipc-config.c MAX_COMMANDS as TIPC_CONFIG_MAX_COMMANDS
const TIPC_CONFIG_MAX_COMMANDS = 8

# PORT: tipc-config.c MAX_TLVS_SPACE
const MAX_TLVS_SPACE = 33000                                    # must be a multiple of 4 bytes

# ORIGINAL (S13CLIBC2): `exit(status)`, (1).
struct tipc_config_exit <: Exception
    status::Int
end

# ORIGINAL (S13CLIBC2): the node of a real run, (4).
struct tipc_config_kernel end

# ORIGINAL (S13CLIBC2): the static variables `verbose`, `interactive`, `dest`, `tlv_area`, `tlv_list_area` and the
# streams, (1) and (2).
mutable struct tipc_config_t{I <: IO, O <: IO, E <: IO, N}
    const inp::I
    const out::O
    const err::E
    const net::N
    verbose::Bool
    interactive::Bool
    dest::UInt32
    const tlv_area::Vector{UInt8}
    const tlv_list_area::Vector{UInt8}
end

tipc_config_t(in_::IO, out::IO, err::IO, net) = tipc_config_t(
    in_, out, err, net, false, false, UInt32(0),
    zeros(UInt8, MAX_TLVS_SPACE), zeros(UInt8, MAX_TLVS_SPACE)
)

# PORT: tipc-config.c cprintf as tipc_config_cprintf
"Print when `-v` was given (tipc-config.c `cprintf`)."
function tipc_config_cprintf(st::tipc_config_t, args::Union{String, UInt32}...)::Nothing
    st.verbose && print(st.out, args...)
    return nothing
end

# PORT: tipc-config.c fatal as tipc_config_fatal
# DIVERGES: (1).
"Print the message and end the program with status 1 (tipc-config.c `fatal`)."
function tipc_config_fatal(st::tipc_config_t, args::Union{String, UInt32}...)::Union{}
    print(st.out, args...)
    throw(tipc_config_exit(1))
end

# PORT: tipc-config.c confirm as tipc_config_confirm
# DIVERGES: (1). At the end of the input the answer is no.
"With `-i`, print the question and go on only when the answer is `y` or `Y` (tipc-config.c `confirm`)."
function tipc_config_confirm(st::tipc_config_t, args::Union{String, UInt32}...)::Nothing
    st.interactive || return nothing
    print(st.out, args...)
    flush(st.out)
    c = 0x00
    while !eof(st.inp)                                           # scanf(" %c", &c)
        c = read(st.inp, UInt8)
        _tipc_isspace(c) || break
        c = 0x00
    end
    if c != UInt8('\n') && c != UInt8('Y') && c != UInt8('y')
        print(st.out, "Exiting...\n")
        throw(tipc_config_exit(0))
    end
    return nothing
end

# PORT: tipc-config.c err_string as tipc_config_err_string
const tipc_config_err_string = (
    "incorrect message format",
    "must be network administrator to perform operation",
    "must be zone master to perform operation",
    "remote management not enabled on destination node",
    "operation not supported",
    "invalid argument"
)

# ── utility routines used in executing command options ────────────────────────────────────────────

# ORIGINAL (S13CLIBC2): `isspace` of the C locale, which the program never leaves.
_tipc_isspace(c::UInt8)::Bool = c == 0x20 || 0x09 <= c <= 0x0d

# ORIGINAL (S13CLIBC2): the `%u` conversion of `sscanf` at the 1-based index `i` of `str`: the index after it (0: no
# number) and the value. White space and a sign may come first; the digits are read as an `unsigned long`, the largest
# one when they are too many, and its low 32 bits are the value.
function _tipc_scan_u(str::String, i::Int)::Tuple{Int, UInt32}
    n = ncodeunits(str)
    while i <= n && _tipc_isspace(codeunit(str, i))
        i += 1
    end
    neg = false
    if i <= n && (codeunit(str, i) == UInt8('-') || codeunit(str, i) == UInt8('+'))
        neg = codeunit(str, i) == UInt8('-')
        i += 1
    end
    start = i
    value = UInt64(0)
    over = false
    while i <= n && UInt8('0') <= codeunit(str, i) <= UInt8('9')
        digit = UInt64(codeunit(str, i) - UInt8('0'))
        value, o1 = Base.Checked.mul_with_overflow(value, UInt64(10))
        value, o2 = Base.Checked.add_with_overflow(value, digit)
        over |= o1 | o2
        i += 1
    end
    i == start && return 0, UInt32(0)
    over && return i, typemax(UInt32)
    return i, (neg ? -value : value) % UInt32
end

# ORIGINAL (S13CLIBC2): the test `sscanf(str, "%u<sep>%u...%c", ..., &dummy) == n`: `n` numbers with `sep` between them
# and nothing after the last one; `nothing` otherwise.
function _tipc_scan_numbers(str::String, n::Int, sep::Char)::Union{Nothing, Vector{UInt32}}
    values = UInt32[]
    i = 1
    for k in 1:n
        if k > 1
            i <= ncodeunits(str) && codeunit(str, i) == UInt8(sep) || return nothing
            i += 1
        end
        i, value = _tipc_scan_u(str, i)
        i == 0 && return nothing
        push!(values, value)
    end
    return i > ncodeunits(str) ? values : nothing
end

# PORT: tipc-config.c delimit as tipc_config_delimit
"`val`, moved into `min`..`max` (tipc-config.c)."
function tipc_config_delimit(val::Int32, min::Int32, max::Int32)::Int32
    val > max && return max
    val < min && return min
    return val
end

# PORT: tipc-config.c own_node as tipc_config_own_node
# DIVERGES: (1), (4).
"The network address of the node the program runs on (tipc-config.c)."
function tipc_config_own_node(
    st::tipc_config_t{I, O, E, tipc_config_kernel}
)::UInt32 where {I, O, E}
    addr = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
    sz = Ref{Cuint}(SIZEOF_SOCKADDR_TIPC)
    sd = @ccall socket(AF_TIPC::Cint, SOCK_RDM::Cint, 0::Cint)::Cint
    sd < 0 && tipc_config_fatal(st, "TIPC module not installed\n")
    rc = @ccall getsockname(sd::Cint, addr::Ptr{UInt8}, sz::Ref{Cuint})::Cint
    @ccall close(sd::Cint)::Cint
    rc < 0 && tipc_config_fatal(st, "failed to get TIPC socket address\n")
    return _tipc_u32(addr, 8)                                   # addr.addr.id.node
end

# PORT: tipc-config.c addr2str as tipc_config_addr2str
# DIVERGES: (2).
"The text `<Z.C.N>` of a network address (tipc-config.c)."
function tipc_config_addr2str(addr::UInt32)::String
    zone = addr >> 24                                           # tipc_zone(addr)
    cluster = (addr >> 12) & 0x00000fff                         # tipc_cluster(addr)
    node = addr & 0x00000fff                                    # tipc_node(addr)
    return string("<", zone, ".", cluster, ".", node, ">")
end

# PORT: tipc-config.c for_dest as tipc_config_for_dest
# DIVERGES: (2).
"The text ` for node <Z.C.N>` when the commands go to another node (tipc-config.c)."
function tipc_config_for_dest(st::tipc_config_t)::String
    st.dest == tipc_config_own_node(st) && return ""
    return string(" for node ", tipc_config_addr2str(st.dest))
end

# PORT: tipc-config.c get_arg as tipc_config_get_arg
# DIVERGES: the rest is the second result, `nothing` where upstream stores NULL.
"The text of `args` before its first comma, and the text after it (tipc-config.c)."
function tipc_config_get_arg(args::String)::Tuple{String, Union{Nothing, String}}
    comma = findfirst(==(UInt8(',')), codeunits(args))
    comma === nothing && return args, nothing
    return _tipc_head(args, comma), _tipc_tail(args, comma)
end

# ORIGINAL (S13CLIBC2): the texts before and after the byte `i` of `str` (`*s++ = 0`).
_tipc_head(str::String, i::Int)::String = String(codeunits(str)[1:(i - 1)])
_tipc_tail(str::String, i::Int)::String = String(codeunits(str)[(i + 1):end])

# PORT: tipc-config.c str2addr as tipc_config_str2addr
"The network address `Z.C.N` written in `str`; the program ends when it is none (tipc-config.c)."
function tipc_config_str2addr(st::tipc_config_t, str::String)::UInt32
    zcn = _tipc_scan_numbers(str, 3, '.')
    zcn === nothing &&
        tipc_config_fatal(st, "invalid network address, use syntax: Z.C.N\n")
    z, c, n = zcn[1], zcn[2], zcn[3]
    fits =
        (v::UInt32, max::Int32) ->
            v == tipc_config_delimit(v % Int32, Int32(0), max) % UInt32
    (fits(z, Int32(255)) && fits(c, Int32(4095)) && fits(n, Int32(4095))) ||
        tipc_config_fatal(st, "network address field value(s) too large\n")
    return (z << 24) | (c << 12) | n                            # tipc_addr(z, c, n)
end

# ── messages over Netlink sockets ─────────────────────────────────────────────────────────────────

# PORT: tipc-config.c nla_ok
"Is there a whole attribute at the offset `nla` of `mem`, of which `remaining` bytes are left? (tipc-config.c)"
function nla_ok(mem::Vector{UInt8}, nla::Int, remaining::Int)::Bool
    return remaining >= NLA_HDRLEN && NLA_HDRLEN <= Int(_tipc_u16(mem, nla)) <= remaining
end

# PORT: tipc-config.c nla_next
# DIVERGES: the bytes that remain are the second result.
"The offset of the attribute after `nla`, and the bytes that remain there (tipc-config.c)."
function nla_next(mem::Vector{UInt8}, nla::Int, remaining::Int)::Tuple{Int, Int}
    totlen = _tipc_align4(Int(_tipc_u16(mem, nla)))
    return nla + totlen, remaining - totlen
end

# PORT: tipc-config.c nla_put_string
"Write the attribute `type` with the text `str` to the start of `nla`; the room it takes (tipc-config.c)."
function nla_put_string(nla::Vector{UInt8}, type::UInt16, str::String)::Int
    attrlen = ncodeunits(str) + 1
    _tipc_u16!(nla, 0, (NLA_HDRLEN + attrlen) % UInt16)
    _tipc_u16!(nla, 2, type)
    _tipc_put_string!(nla, NLA_HDRLEN, str, attrlen - 1)
    nla[NLA_HDRLEN + attrlen] = 0x00
    return NLA_HDRLEN + _tipc_align4(attrlen)
end

# PORT: tipc-config.c nla_get_u16
"The `__u16` an attribute holds (tipc-config.c, with its `nla_data`)."
nla_get_u16(mem::Vector{UInt8}, nla::Int)::UInt16 = _tipc_u16(mem, nla + NLA_HDRLEN)

# PORT: tipc-config.c write_uninterrupted as tipc_config_write_uninterrupted
"Write all of `buf` to the descriptor `sk`: 0, or -1 (tipc-config.c)."
function tipc_config_write_uninterrupted(sk::Cint, buf::Vector{UInt8})::Int
    at = 1
    len = length(buf)
    while true
        c = GC.@preserve buf Int(
            @ccall gc_safe = true write(
                sk::Cint, pointer(buf, at)::Ptr{UInt8}, len::Csize_t
            )::Cssize_t
        )
        c < len || return 0
        if c == -1
            Libc.errno() == Libc.EINTR && continue
            return -1
        end
        at += c
        len -= c
    end
end

# ORIGINAL (S13CLIBC2): the `poll` calls of tipc-config.c: is there input on `fd` within 3 seconds? Every event but
# POLLOUT is asked for.
function _tipc_config_poll(fd::Cint)::Bool
    pfd = Cint[fd, 0xffff & ~POLLOUT]                           # struct pollfd: fd; events, revents
    n = @ccall gc_safe = true poll(pfd::Ptr{Cint}, 1::Culong, 3000::Cint)::Cint
    revents = (pfd[2] >> 16) & 0xffff
    return n == 1 && (revents & POLLIN) != 0
end

# ORIGINAL (S13CLIBC2): `recv(fd, mem, sizeof(mem), 0)`.
function _tipc_config_recv(fd::Cint, mem::Vector{UInt8})::Int
    return Int(
        @ccall gc_safe = true recv(
            fd::Cint, mem::Ptr{UInt8}, length(mem)::Csize_t, 0::Cint
        )::Cssize_t
    )
end

# ORIGINAL (S13CLIBC2): `setsockopt(fd, level, name, &value, sizeof(int))`.
function _tipc_config_setsockopt(fd::Cint, level::Cint, name::Cint, value::Cint)::Cint
    return @ccall setsockopt(
        fd::Cint, level::Cint, name::Cint, value::Ref{Cint}, sizeof(Cint)::Cuint
    )::Cint
end

# PORT: tipc-config.c genetlink_call
# DIVERGES: (1), (5). `header` and `reply` are vectors with the sizes upstream passes; the first `request_len` bytes of
# `request` are sent.
"""
Send a generic Netlink request to `family_id` and read its reply: the reply's header replaces `header`, its data go to
`reply` (tipc-config.c). The length of the data, -1 when the answer is an error message.
"""
function genetlink_call(
    st::tipc_config_t, family_id::UInt16, cmd::UInt8, header::Vector{UInt8},
    request::Vector{UInt8}, request_len::Int, reply::Vector{UInt8}
)::Int
    header_len = length(header)
    reply_len = length(reply)
    payload = NLMSG_HDRLEN + GENL_HDRLEN

    # Prepare request/reply messages
    request_msg = zeros(UInt8, payload + header_len + request_len)
    _tipc_u32!(request_msg, 0, length(request_msg) % UInt32)    # nlmsg_len
    _tipc_u16!(request_msg, 4, family_id)                       # nlmsg_type
    _tipc_u16!(request_msg, 6, NLM_F_REQUEST)                   # nlmsg_flags
    _tipc_u32!(request_msg, 8, UInt32(0))                       # nlmsg_seq
    _tipc_u32!(request_msg, 12, Libc.getpid() % UInt32)         # nlmsg_pid
    request_msg[17] = cmd
    request_msg[18] = 0x00                                      # version
    copyto!(request_msg, payload + 1, header, 1, header_len)
    copyto!(request_msg, payload + header_len + 1, request, 1, request_len)
    reply_msg = zeros(UInt8, payload + header_len + reply_len)

    # Create socket
    sk = @ccall socket(AF_NETLINK::Cint, SOCK_DGRAM::Cint, NETLINK_GENERIC::Cint)::Cint
    sk == -1 && tipc_config_fatal(st, "error creating Netlink socket\n")
    len = 0
    try
        local_ = zeros(UInt8, SIZEOF_SOCKADDR_NL)
        _tipc_u16!(local_, 0, AF_NETLINK % UInt16)
        bufsize = Cint(32 * 1024)                               # 32k
        rc = @ccall bind(
            sk::Cint, local_::Ptr{UInt8}, SIZEOF_SOCKADDR_NL::Cuint
        )::Cint
        if rc == -1 ||
            _tipc_config_setsockopt(sk, SOL_SOCKET, SO_SNDBUF, bufsize) == -1 ||
            _tipc_config_setsockopt(sk, SOL_SOCKET, SO_RCVBUF, bufsize) == -1
            tipc_config_fatal(st, "error creating Netlink socket\n")
        end

        # Send request
        tipc_config_write_uninterrupted(sk, request_msg) < 0 &&
            tipc_config_fatal(st, "error sending message via Netlink\n")

        # Wait for reply
        _tipc_config_poll(sk) ||
            tipc_config_fatal(st, "no reply detected from Netlink\n")

        # Read reply
        len = _tipc_config_recv(sk, reply_msg)
        len < 0 && tipc_config_fatal(st, "error receiving reply message via Netlink\n")
    finally
        @ccall close(sk::Cint)::Cint
    end

    # Validate response
    nlmsg_len = Int(_tipc_u32(reply_msg, 0))                    # NLMSG_OK
    (len >= NLMSG_HDRLEN && NLMSG_HDRLEN <= nlmsg_len <= len) ||
        tipc_config_fatal(st, "invalid reply message received via Netlink\n")

    _tipc_u16(reply_msg, 4) == NLMSG_ERROR && return -1

    if _tipc_u16(request_msg, 4) != _tipc_u16(reply_msg, 4) ||
        _tipc_u32(request_msg, 8) != _tipc_u32(reply_msg, 8)
        tipc_config_fatal(st, "unexpected message received via Netlink\n")
    end

    # Copy reply header (the C compares `len` as a size_t)
    len -= payload
    len % UInt < header_len % UInt &&
        tipc_config_fatal(st, "too small reply message received via Netlink\n")
    copyto!(header, 1, reply_msg, payload + 1, header_len)

    # Copy reply payload
    len -= header_len
    len % UInt > reply_len % UInt &&
        tipc_config_fatal(st, "reply message too large to copy\n")
    copyto!(reply, 1, reply_msg, payload + header_len + 1, len)
    return len
end

# PORT: tipc-config.c get_genl_family_id
"The number of the generic Netlink family `name`, -1 when there is none (tipc-config.c)."
function get_genl_family_id(st::tipc_config_t, name::String)::Int
    # The reply buffer is larger than necessary in case future versions of Netlink return additional protocol family
    # attributes
    request = zeros(UInt8, NLA_HDRLEN + GENL_NAMSIZ)            # NLA_SIZE(struct nlattr_family_name)
    request_len = nla_put_string(request, CTRL_ATTR_FAMILY_NAME, name)
    reply = zeros(UInt8, 256)

    # Call control service
    len = genetlink_call(
        st, GENL_ID_CTRL, CTRL_CMD_GETFAMILY, UInt8[], request, request_len, reply
    )
    len == -1 && return -1

    # Parse reply
    nla = 0
    rem = len
    while nla_ok(reply, nla, rem)                               # nla_for_each_attr
        if _tipc_u16(reply, nla + 2) == CTRL_ATTR_FAMILY_ID
            return Int(nla_get_u16(reply, nla))
        end
        nla, rem = nla_next(reply, nla, rem)
    end

    rem > 0 && tipc_config_fatal(
        st, rem % UInt32, " bytes leftover after parsing Netlink attributes\n"
    )
    return -1
end

# PORT: tipc-config.c do_command_netlink as tipc_config_do_command_netlink
# DIVERGES: (4), (5).
"Send a command to the own node through Netlink; the length of the reply, -1 for an error (tipc-config.c)."
function tipc_config_do_command_netlink(
    st::tipc_config_t{I, O, E, tipc_config_kernel}, cmd::UInt16, req_tlv::Vector{UInt8},
    req_tlv_space::Int, rep_tlv::Vector{UInt8}
)::Int where {I, O, E}
    # Request header
    header = zeros(UInt8, SIZEOF_TIPC_GENLMSGHDR)
    _tipc_u32!(header, 0, st.dest)
    _tipc_u16!(header, 4, cmd)

    # Get TIPC family id
    family_id = get_genl_family_id(st, TIPC_GENL_NAME)
    family_id == -1 && tipc_config_fatal(
        st, "no Netlink service registered for ", TIPC_GENL_NAME, "\n"
    )

    # Call control service
    return genetlink_call(
        st, family_id % UInt16, TIPC_GENL_CMD, header, req_tlv, req_tlv_space, rep_tlv
    )
end

# ── messages over TIPC sockets ────────────────────────────────────────────────────────────────────

# PORT: tipc-config.c do_command_tipc as tipc_config_do_command_tipc
# DIVERGES: (1), (4), (5).
"Send a command to the node `dest` through a TIPC socket; the length of the reply (tipc-config.c)."
function tipc_config_do_command_tipc(
    st::tipc_config_t{I, O, E, tipc_config_kernel}, cmd::UInt16, req_tlv::Vector{UInt8},
    req_tlv_space::Int, rep_tlv::Vector{UInt8}
)::Int where {I, O, E}
    tsd = @ccall socket(AF_TIPC::Cint, SOCK_RDM::Cint, 0::Cint)::Cint
    tsd < 0 && tipc_config_fatal(st, "TIPC module not installed\n")
    try
        # TCM_SET(&req.hdr, cmd, TCM_F_REQUEST, req_tlv, req_tlv_space)
        req = zeros(UInt8, _tipc_align4(SIZEOF_TIPC_CFG_MSG_HDR + req_tlv_space))
        _tipc_u32!(req, 0, hton((SIZEOF_TIPC_CFG_MSG_HDR + req_tlv_space) % UInt32))
        _tipc_u16!(req, 4, hton(cmd))
        _tipc_u16!(req, 6, hton(TCM_F_REQUEST))
        copyto!(req, SIZEOF_TIPC_CFG_MSG_HDR + 1, req_tlv, 1, req_tlv_space)

        _tipc_config_setsockopt(tsd, SOL_TIPC, TIPC_IMPORTANCE, TIPC_CRITICAL_IMPORTANCE)

        tipc_dest = zeros(UInt8, SIZEOF_SOCKADDR_TIPC)
        _tipc_u16!(tipc_dest, 0, AF_TIPC % UInt16)
        tipc_dest[3] = TIPC_ADDR_NAME
        _tipc_u32!(tipc_dest, 4, TIPC_CFG_SRV)                  # addr.name.name.type
        _tipc_u32!(tipc_dest, 8, st.dest)                       # addr.name.name.instance
        _tipc_u32!(tipc_dest, 12, UInt32(0))                    # addr.name.domain

        sent = @ccall gc_safe = true sendto(
            tsd::Cint, req::Ptr{UInt8}, length(req)::Csize_t, 0::Cint,
            tipc_dest::Ptr{UInt8}, SIZEOF_SOCKADDR_TIPC::Cuint
        )::Cssize_t
        sent < 0 && tipc_config_fatal(
            st, "unable to send command to node ", tipc_config_addr2str(st.dest), "\n"
        )

        # Wait for response message
        _tipc_config_poll(tsd) || tipc_config_fatal(st, "no reply detected from TIPC\n")
        ans = zeros(UInt8, SIZEOF_TIPC_CFG_MSG_HDR + MAX_TLVS_SPACE)
        msg_space = _tipc_config_recv(tsd, ans)
        msg_space < 0 &&
            tipc_config_fatal(st, "error receiving reply message via TIPC\n")

        # Validate response message
        tcm_len = ntoh(_tipc_u32(ans, 0))
        (msg_space < SIZEOF_TIPC_CFG_MSG_HDR || tcm_len > msg_space) &&
            tipc_config_fatal(st, "invalid reply message received via TIPC\n")
        (ntoh(_tipc_u16(ans, 4)) != cmd || _tipc_u16(ans, 6) != 0x0000) &&
            tipc_config_fatal(st, "unexpected message received via TIPC\n")

        # (the C compares the length as a __u32)
        space = tcm_len - SIZEOF_TIPC_CFG_MSG_HDR % UInt32
        space > length(rep_tlv) &&
            tipc_config_fatal(st, "reply message too large to copy\n")
        copyto!(rep_tlv, 1, ans, SIZEOF_TIPC_CFG_MSG_HDR + 1, Int(space))
        return Int(space)
    finally
        @ccall close(tsd::Cint)::Cint
    end
end

# ── the commands requested by the user ────────────────────────────────────────────────────────────

# PORT: tipc-config.c do_command as tipc_config_do_command
"""
Send the command `cmd` with the first `req_tlv_space` bytes of `req_tlv`; the reply's items go to `rep_tlv` and their
length is the result. An error reply is printed and ends the program (tipc-config.c).
"""
function tipc_config_do_command(
    st::tipc_config_t, cmd::UInt16, req_tlv::Vector{UInt8}, req_tlv_space::Int,
    rep_tlv::Vector{UInt8}
)::UInt32
    rep_len = if st.dest == tipc_config_own_node(st)
        tipc_config_do_command_netlink(st, cmd, req_tlv, req_tlv_space, rep_tlv)
    else
        tipc_config_do_command_tipc(st, cmd, req_tlv, req_tlv_space, rep_tlv)
    end

    if TLV_CHECK(rep_tlv, 0, rep_len % UInt32, TIPC_TLV_ERROR_STRING)
        c = SIZEOF_TLV_DESC                                     # TLV_DATA(rep_tlv)
        code = rep_tlv[c + 1]
        if (code & 0x80) != 0
            code &= 0x7f
            known = code < length(tipc_config_err_string)
            print(st.out, known ? tipc_config_err_string[code + 1] : "unknown error")
            c += 1
        end
        tipc_config_fatal(st, _tipc_cstring(rep_tlv, c), "\n")
    end

    return rep_len % UInt32
end

# PORT: tipc-config.c do_get_unsigned as tipc_config_do_get_unsigned
"The number the command `cmd` answers with (tipc-config.c)."
function tipc_config_do_get_unsigned(st::tipc_config_t, cmd::UInt16)::UInt32
    tlv_space = tipc_config_do_command(st, cmd, UInt8[], 0, st.tlv_area)
    TLV_CHECK(st.tlv_area, 0, tlv_space, TIPC_TLV_UNSIGNED) ||
        tipc_config_fatal(st, "corrupted reply message\n")
    return ntoh(_tipc_u32(st.tlv_area, SIZEOF_TLV_DESC))
end

# ORIGINAL (S13CLIBC2): `TLV_SET(tlv_area, type, &net, sizeof(net))` of a number in network order.
function _tipc_config_set_u32(st::tipc_config_t, type::UInt16, v::UInt32)::Int
    net = zeros(UInt8, 4)
    _tipc_u32!(net, 0, hton(v))
    return TLV_SET(st.tlv_area, type, net)
end

# PORT: tipc-config.c do_set_unsigned as tipc_config_do_set_unsigned
"Send the number in `args` with the command `cmd` (tipc-config.c)."
function tipc_config_do_set_unsigned(
    st::tipc_config_t, args::String, cmd::UInt16, attr_name::String, attr_warn::String
)::Nothing
    scanned = _tipc_scan_numbers(args, 1, ',')
    scanned === nothing &&
        tipc_config_fatal(st, "invalid numeric argument for ", attr_name, "\n")
    attr_val = scanned[1]

    tipc_config_confirm(
        st, "set ", attr_name, " to ", attr_val, tipc_config_for_dest(st), "?", attr_warn,
        " [Y/n]\n"
    )

    tlv_space = _tipc_config_set_u32(st, TIPC_TLV_UNSIGNED, attr_val)
    tipc_config_do_command(st, cmd, st.tlv_area, tlv_space, st.tlv_area)

    tipc_config_cprintf(
        st, attr_name, tipc_config_for_dest(st), " now set to ", attr_val, "\n"
    )
    return nothing
end

# PORT: tipc-config.c set_node_addr as tipc_config_set_node_addr
"`-addr[=<addr>]` (tipc-config.c)."
function tipc_config_set_node_addr(st::tipc_config_t, args::String)::Nothing
    if isempty(args)
        tipc_config_do_command(st, TIPC_CMD_NOOP, UInt8[], 0, st.tlv_area)
        print(st.out, "node address: ", tipc_config_addr2str(st.dest), "\n")
        return nothing
    end

    new_addr = tipc_config_str2addr(st, args)

    tipc_config_confirm(
        st, "change node address", tipc_config_for_dest(st), " to ",
        tipc_config_addr2str(new_addr), "? (this will delete all links) [Y/n]\n"
    )

    tlv_space = _tipc_config_set_u32(st, TIPC_TLV_NET_ADDR, new_addr)
    tipc_config_do_command(st, TIPC_CMD_SET_NODE_ADDR, st.tlv_area, tlv_space, st.tlv_area)

    tipc_config_cprintf(
        st, "node address", tipc_config_for_dest(st), " now set to ",
        tipc_config_addr2str(new_addr), "\n"
    )
    st.dest = new_addr
    return nothing
end

# PORT: tipc-config.c set_remote_mng as tipc_config_set_remote_mng
"`-mng[=enable|disable]` (tipc-config.c)."
function tipc_config_set_remote_mng(st::tipc_config_t, args::String)::Nothing
    if isempty(args)
        value = tipc_config_do_get_unsigned(st, TIPC_CMD_GET_REMOTE_MNG)
        print(
            st.out, "remote management", tipc_config_for_dest(st), ": ",
            value != 0 ? "enabled" : "disabled", "\n"
        )
        return nothing
    end

    attr_val = if args == "enable"
        UInt32(1)
    elseif args == "disable"
        UInt32(0)
    else
        tipc_config_fatal(st, "invalid argument for remote management\n")
    end

    tipc_config_confirm(
        st, attr_val != 0 ? "enable" : "disable", " remote management",
        tipc_config_for_dest(st), "? [Y/n]\n"
    )

    tlv_space = _tipc_config_set_u32(st, TIPC_TLV_UNSIGNED, attr_val)
    tipc_config_do_command(st, TIPC_CMD_SET_REMOTE_MNG, st.tlv_area, tlv_space, st.tlv_area)

    tipc_config_cprintf(
        st, "remote management", tipc_config_for_dest(st), " ",
        attr_val != 0 ? "enabled" : "disabled", "\n"
    )
    return nothing
end

# ORIGINAL (S13CLIBC2): `printf("<what>%s: %u\n", for_dest(), do_get_unsigned(cmd))`, the form of the functions below.
function _tipc_config_print_unsigned(st::tipc_config_t, what::String, cmd::UInt16)::Nothing
    value = tipc_config_do_get_unsigned(st, cmd)
    print(st.out, what, tipc_config_for_dest(st), ": ", value, "\n")
    return nothing
end

# PORT: tipc-config.c set_max_ports as tipc_config_set_max_ports
"`-max_ports[=<value>]` (tipc-config.c)."
function tipc_config_set_max_ports(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "maximum allowed ports", TIPC_CMD_GET_MAX_PORTS
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_MAX_PORTS, "max ports", " (this will restart TIPC)"
    )
end

# PORT: tipc-config.c set_max_publ as tipc_config_set_max_publ
"`-max_publ[=<value>]` (tipc-config.c)."
function tipc_config_set_max_publ(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "maximum allowed publications", TIPC_CMD_GET_MAX_PUBL
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_MAX_PUBL, "max publications", ""
    )
end

# PORT: tipc-config.c set_max_subscr as tipc_config_set_max_subscr
"`-max_subscr[=<value>]` (tipc-config.c)."
function tipc_config_set_max_subscr(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "maximum allowed subscriptions", TIPC_CMD_GET_MAX_SUBSCR
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_MAX_SUBSCR, "max subscriptions", ""
    )
end

# PORT: tipc-config.c set_max_zones as tipc_config_set_max_zones
"`-max_zones[=<value>]` (tipc-config.c)."
function tipc_config_set_max_zones(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "maximum allowed zones", TIPC_CMD_GET_MAX_ZONES
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_MAX_ZONES, "max zones", " (this will reset all links)"
    )
end

# PORT: tipc-config.c set_max_clusters as tipc_config_set_max_clusters
"`-max_clusters[=<value>]` (tipc-config.c)."
function tipc_config_set_max_clusters(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "maximum allowed clusters", TIPC_CMD_GET_MAX_CLUSTERS
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_MAX_CLUSTERS, "max clusters", " (this will reset all links)"
    )
end

# PORT: tipc-config.c set_max_nodes as tipc_config_set_max_nodes
"`-max_nodes[=<value>]` (tipc-config.c)."
function tipc_config_set_max_nodes(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "maximum allowed nodes", TIPC_CMD_GET_MAX_NODES
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_MAX_NODES, "max nodes", " (this will reset all links)"
    )
end

# PORT: tipc-config.c set_max_slaves as tipc_config_set_max_slaves
"`-max_slaves[=<value>]` (tipc-config.c)."
function tipc_config_set_max_slaves(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "maximum allowed secondary nodes", TIPC_CMD_GET_MAX_SLAVES
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_MAX_SLAVES, "max secondary nodes",
        " (this will reset all links)"
    )
end

# PORT: tipc-config.c set_netid as tipc_config_set_netid
"`-netid[=<value>]` (tipc-config.c)."
function tipc_config_set_netid(st::tipc_config_t, args::String)::Nothing
    isempty(args) && return _tipc_config_print_unsigned(
        st, "current network id", TIPC_CMD_GET_NETID
    )
    return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_NETID, "network identity", " (this will reset all links)"
    )
end

# ORIGINAL (S13CLIBC2): the texts ` within domain ` and `<Z.C.N>` of `get_nodes` and `get_linkset`, empty for no domain.
_tipc_config_within(domain::UInt32)::String =
    domain != 0 ? string(" within domain ", tipc_config_addr2str(domain)) : ""

# PORT: tipc-config.c get_nodes as tipc_config_get_nodes
"`-n[=<addr>]` (tipc-config.c)."
function tipc_config_get_nodes(st::tipc_config_t, args::String)::Nothing
    domain = isempty(args) ? UInt32(0) : tipc_config_str2addr(st, args)
    tlv_space = tipc_config_do_command(
        st, TIPC_CMD_GET_NODES, st.tlv_area,
        _tipc_config_set_u32(st, TIPC_TLV_NET_ADDR, domain), st.tlv_area
    )

    print(
        st.out, "Nodes known", tipc_config_for_dest(st), _tipc_config_within(domain), ":\n"
    )

    if tlv_space == 0
        print(st.out, "None\n")
        return nothing
    end

    tlv_list = TLV_LIST_INIT(st.tlv_area, tlv_space)
    while !TLV_LIST_EMPTY(tlv_list)
        TLV_LIST_CHECK(tlv_list, TIPC_TLV_NODE_INFO) ||
            tipc_config_fatal(st, "corrupted reply message\n")
        node_info = TLV_LIST_DATA(tlv_list)                     # struct tipc_node_info: addr, up
        print(
            st.out, tipc_config_addr2str(ntoh(_tipc_u32(st.tlv_area, node_info))), ": ",
            _tipc_u32(st.tlv_area, node_info + 4) != 0 ? "up" : "down", "\n"
        )
        TLV_LIST_STEP(tlv_list)
    end
    return nothing
end

# PORT: tipc-config.c do_these_links as tipc_config_do_these_links
# DIVERGES: `funcToRun` gets the state first; `str` is `nothing` where upstream passes NULL.
"""
Run `funcToRun(st, name, up, vname, cmd, val)` for every link of the network domain `domain` (0: every one) whose name
has `str` in it (tipc-config.c).
"""
function tipc_config_do_these_links(
    funcToRun::F, st::tipc_config_t, domain::UInt32, str::Union{Nothing, String},
    vname::String, cmd::UInt16, val::UInt32
)::Nothing where {F}
    numLinks = 0
    area = st.tlv_list_area
    domain_net = zeros(UInt8, 4)
    _tipc_u32!(domain_net, 0, hton(domain))
    request = TLV_SET(area, TIPC_TLV_NET_ADDR, domain_net)
    tlv_space = tipc_config_do_command(st, TIPC_CMD_GET_LINKS, area, request, area)

    tlv_list = TLV_LIST_INIT(area, tlv_space)
    while !TLV_LIST_EMPTY(tlv_list)
        TLV_LIST_CHECK(tlv_list, TIPC_TLV_LINK_INFO) ||
            tipc_config_fatal(st, "corrupted reply message in do_these_links\n")
        info = TLV_LIST_DATA(tlv_list)                          # struct tipc_link_info: dest, up, str
        name = _tipc_cstring(area, info + 8)
        if str === nothing || occursin(str, name)
            funcToRun(st, name, _tipc_u32(area, info + 4), vname, cmd, val)
            numLinks += 1
        end
        TLV_LIST_STEP(tlv_list)
    end

    if numLinks == 0
        if str === nothing
            print(st.out, "No links found\n")
        else
            print(st.out, "No links found matching pattern '", str, "'\n")
        end
    end
    return nothing
end

# PORT: tipc-config.c get_link as tipc_config_get_link
"Print a link's name and state (tipc-config.c)."
function tipc_config_get_link(
    st::tipc_config_t, linkName::String, up::UInt32, ::String, ::UInt16, ::UInt32
)::Nothing
    print(st.out, linkName, ": ", ntoh(up) != 0 ? "up" : "down", "\n")
    return nothing
end

# PORT: tipc-config.c get_linkset as tipc_config_get_linkset
"`-l[=<addr>|<pattern>]` (tipc-config.c)."
function tipc_config_get_linkset(st::tipc_config_t, args::String)::Nothing
    strp = nothing                                              # list all links by default
    domain = UInt32(0)
    if !isempty(args)
        if startswith(args, "?")
            strp = _tipc_tail(args, 1)                          # list links matching pattern
        else
            domain = tipc_config_str2addr(st, args)             # list links in domain
        end
    end

    print(st.out, "Links", tipc_config_for_dest(st), _tipc_config_within(domain), ":\n")

    return tipc_config_do_these_links(
        tipc_config_get_link, st, domain, strp, "", 0x0000, UInt32(0)
    )
end

# ORIGINAL (S13CLIBC2): `TLV_SET(tlv_area, type, name, size)` of a name in a field of `size` bytes.
function _tipc_config_set_name(
    st::tipc_config_t, type::UInt16, name::String, size::Int
)::Int
    data = zeros(UInt8, size)
    _tipc_put_string!(data, 0, name, size)
    return TLV_SET(st.tlv_area, type, data)
end

# PORT: tipc-config.c show_link_stats as tipc_config_show_link_stats
"Print the statistics of a link (tipc-config.c)."
function tipc_config_show_link_stats(st::tipc_config_t, linkName::String)::Nothing
    request = _tipc_config_set_name(st, TIPC_TLV_LINK_NAME, linkName, TIPC_MAX_LINK_NAME)
    tlv_space = tipc_config_do_command(
        st, TIPC_CMD_SHOW_LINK_STATS, st.tlv_area, request, st.tlv_area
    )
    TLV_CHECK(st.tlv_area, 0, tlv_space, TIPC_TLV_ULTRA_STRING) ||
        tipc_config_fatal(st, "corrupted reply message in show_link_stats\n")
    print(st.out, _tipc_cstring(st.tlv_area, SIZEOF_TLV_DESC), "\n")
    return nothing
end
tipc_config_show_link_stats(
    st::tipc_config_t, linkName::String, ::UInt32, ::String, ::UInt16, ::UInt32
)::Nothing = tipc_config_show_link_stats(st, linkName)

# PORT: tipc-config.c show_linkset_stats as tipc_config_show_linkset_stats
"`-ls[=<linkname>|<pattern>]` (tipc-config.c)."
function tipc_config_show_linkset_stats(st::tipc_config_t, args::String)::Nothing
    st.dest != tipc_config_own_node(st) &&
        print(st.out, "Link statistics", tipc_config_for_dest(st), "\n")

    if isempty(args)                                            # show for all links
        tipc_config_do_these_links(
            tipc_config_show_link_stats, st, UInt32(0), nothing, "", 0x0000, UInt32(0)
        )
    elseif startswith(args, "?")                                # show for all links matching pattern
        tipc_config_do_these_links(
            tipc_config_show_link_stats, st, UInt32(0), _tipc_tail(args, 1), "", 0x0000,
            UInt32(0)
        )
    else                                                        # show for specified link
        tipc_config_show_link_stats(st, args)
    end
    return nothing
end

# PORT: tipc-config.c reset_link_stats as tipc_config_reset_link_stats
"Reset the statistics of a link (tipc-config.c)."
function tipc_config_reset_link_stats(st::tipc_config_t, linkName::String)::Nothing
    request = _tipc_config_set_name(st, TIPC_TLV_LINK_NAME, linkName, TIPC_MAX_LINK_NAME)
    tipc_config_do_command(
        st, TIPC_CMD_RESET_LINK_STATS, st.tlv_area, request, st.tlv_area
    )
    tipc_config_cprintf(st, "Link ", linkName, " statistics reset\n")
    return nothing
end
tipc_config_reset_link_stats(
    st::tipc_config_t, linkName::String, ::UInt32, ::String, ::UInt16, ::UInt32
)::Nothing = tipc_config_reset_link_stats(st, linkName)

# PORT: tipc-config.c reset_linkset_stats as tipc_config_reset_linkset_stats
"`-lsr=<linkname>|<pattern>` (tipc-config.c)."
function tipc_config_reset_linkset_stats(st::tipc_config_t, args::String)::Nothing
    startswith(args, "?") || return tipc_config_reset_link_stats(st, args)
    return tipc_config_do_these_links(
        tipc_config_reset_link_stats, st, UInt32(0), _tipc_tail(args, 1), "", 0x0000,
        UInt32(0)
    )
end

# PORT: tipc-config.c show_name_table as tipc_config_show_name_table
"`-nt[=[<depth>,]<type>[,<low>[,<up>]]]` (tipc-config.c)."
function tipc_config_show_name_table(st::tipc_config_t, args::String)::Nothing
    # process (optional) depth argument
    depth = if startswith(args, "a")
        UInt32(4)
    elseif startswith(args, "p")
        UInt32(3)
    elseif startswith(args, "n")
        UInt32(2)
    elseif startswith(args, "t")
        UInt32(1)
    else
        UInt32(0)
    end

    if depth > 0
        _, rest = tipc_config_get_arg(args)                     # args += strcspn(args, ","), over the comma
        args = rest === nothing ? "" : rest
    else
        depth = UInt32(4)
    end

    # process (optional) type arguments
    type = lowbound = upbound = UInt32(0)
    if isempty(args)
        depth |= TIPC_NTQ_ALLTYPES
    else
        three = _tipc_scan_numbers(args, 3, ',')
        two = _tipc_scan_numbers(args, 2, ',')
        one = _tipc_scan_numbers(args, 1, ',')
        if three !== nothing
            type, lowbound, upbound = three[1], three[2], three[3]
        elseif two !== nothing
            type, lowbound = two[1], two[2]
            upbound = lowbound
        elseif one !== nothing
            type = one[1]
            upbound = ~UInt32(0)
        else
            tipc_config_fatal(st, tipc_config_usage)
        end
    end

    # issue query & process response
    query_info = zeros(UInt8, 16)                               # struct tipc_name_table_query
    _tipc_u32!(query_info, 0, hton(depth))
    _tipc_u32!(query_info, 4, hton(type))
    _tipc_u32!(query_info, 8, hton(lowbound))
    _tipc_u32!(query_info, 12, hton(upbound))

    request = TLV_SET(st.tlv_area, TIPC_TLV_NAME_TBL_QUERY, query_info)
    tlv_space = tipc_config_do_command(
        st, TIPC_CMD_SHOW_NAME_TABLE, st.tlv_area, request, st.tlv_area
    )
    TLV_CHECK(st.tlv_area, 0, tlv_space, TIPC_TLV_ULTRA_STRING) ||
        tipc_config_fatal(st, "corrupted reply message\n")
    print(st.out, _tipc_cstring(st.tlv_area, SIZEOF_TLV_DESC))
    return nothing
end

# PORT: tipc-config.c get_media as tipc_config_get_media
"`-m` (tipc-config.c)."
function tipc_config_get_media(st::tipc_config_t, ::String)::Nothing
    tlv_space = tipc_config_do_command(
        st, TIPC_CMD_GET_MEDIA_NAMES, UInt8[], 0, st.tlv_area
    )

    print(st.out, "Media", tipc_config_for_dest(st), ":\n")
    if tlv_space == 0
        print(st.out, "No registered media\n")
        return nothing
    end

    tlv_list = TLV_LIST_INIT(st.tlv_area, tlv_space)
    while !TLV_LIST_EMPTY(tlv_list)
        TLV_LIST_CHECK(tlv_list, TIPC_TLV_MEDIA_NAME) ||
            tipc_config_fatal(st, "corrupted reply message\n")
        print(st.out, _tipc_cstring(st.tlv_area, TLV_LIST_DATA(tlv_list)), "\n")
        TLV_LIST_STEP(tlv_list)
    end
    return nothing
end

# PORT: tipc-config.c do_these_bearers as tipc_config_do_these_bearers
# DIVERGES: as `tipc_config_do_these_links`.
"Run `funcToRun(st, name)` for every bearer whose name has `str` in it, all when it is `nothing` (tipc-config.c)."
function tipc_config_do_these_bearers(
    funcToRun::F, st::tipc_config_t, str::Union{Nothing, String}
)::Nothing where {F}
    numBearers = 0
    area = st.tlv_list_area
    tlv_space = tipc_config_do_command(st, TIPC_CMD_GET_BEARER_NAMES, UInt8[], 0, area)

    tlv_list = TLV_LIST_INIT(area, tlv_space)
    while !TLV_LIST_EMPTY(tlv_list)
        TLV_LIST_CHECK(tlv_list, TIPC_TLV_BEARER_NAME) ||
            tipc_config_fatal(st, "corrupted reply message\n")
        bname = _tipc_cstring(area, TLV_LIST_DATA(tlv_list))
        if str === nothing || occursin(str, bname)
            funcToRun(st, bname)
            numBearers += 1
        end
        TLV_LIST_STEP(tlv_list)
    end

    if numBearers == 0
        if str === nothing
            print(st.out, "No active bearers\n")
        else
            print(st.out, "No bearers found matching pattern '", str, "'\n")
        end
    end
    return nothing
end

# PORT: tipc-config.c get_bearer as tipc_config_get_bearer
"Print a bearer's name (tipc-config.c)."
function tipc_config_get_bearer(st::tipc_config_t, bname::String)::Nothing
    print(st.out, bname, "\n")
    return nothing
end

# PORT: tipc-config.c get_bearerset as tipc_config_get_bearerset
"`-b[=<pattern>]` (tipc-config.c)."
function tipc_config_get_bearerset(st::tipc_config_t, args::String)::Nothing
    print(st.out, "Bearers", tipc_config_for_dest(st), ":\n")

    if isempty(args)                                            # list all bearers
        tipc_config_do_these_bearers(tipc_config_get_bearer, st, nothing)
    elseif startswith(args, "?")                                # list matching ones
        tipc_config_do_these_bearers(tipc_config_get_bearer, st, _tipc_tail(args, 1))
    else
        tipc_config_fatal(st, "Invalid argument '", args, "' \n")
    end
    return nothing
end

# PORT: tipc-config.c show_ports as tipc_config_show_ports
"`-p` (tipc-config.c)."
function tipc_config_show_ports(st::tipc_config_t, ::String)::Nothing
    tlv_space = tipc_config_do_command(st, TIPC_CMD_SHOW_PORTS, UInt8[], 0, st.tlv_area)
    TLV_CHECK(st.tlv_area, 0, tlv_space, TIPC_TLV_ULTRA_STRING) ||
        tipc_config_fatal(st, "corrupted reply message\n")
    print(
        st.out, "Ports", tipc_config_for_dest(st), ":\n",
        _tipc_cstring(st.tlv_area, SIZEOF_TLV_DESC)
    )
    return nothing
end

# PORT: tipc-config.c set_log_size as tipc_config_set_log_size
"`-log[=<size>]` (tipc-config.c)."
function tipc_config_set_log_size(st::tipc_config_t, args::String)::Nothing
    isempty(args) || return tipc_config_do_set_unsigned(
        st, args, TIPC_CMD_SET_LOG_SIZE, "log size",
        " (this will discard current log contents)"
    )
    tlv_space = tipc_config_do_command(st, TIPC_CMD_DUMP_LOG, UInt8[], 0, st.tlv_area)
    TLV_CHECK(st.tlv_area, 0, tlv_space, TIPC_TLV_ULTRA_STRING) ||
        tipc_config_fatal(st, "corrupted reply message\n")
    print(
        st.out, "Log dump", tipc_config_for_dest(st), ":\n",
        _tipc_cstring(st.tlv_area, SIZEOF_TLV_DESC)
    )
    return nothing
end

# PORT: tipc-config.c set_link_value as tipc_config_set_link_value
"Send the value `val` of the property `vname` of a link with the command `cmd` (tipc-config.c)."
function tipc_config_set_link_value(
    st::tipc_config_t, linkName::String, ::UInt32, vname::String, cmd::UInt16, val::UInt32
)::Nothing
    linkName == "multicast-link" && return nothing

    req_tlv = zeros(UInt8, 4 + TIPC_MAX_LINK_NAME)              # struct tipc_link_config: value, name
    _tipc_u32!(req_tlv, 0, hton(val))
    _tipc_put_string!(req_tlv, 4, linkName, TIPC_MAX_LINK_NAME - 1)
    name = _tipc_cstring(req_tlv, 4)

    tipc_config_confirm(
        st, "Change ", vname, " of link <", name, ">", tipc_config_for_dest(st), " to ",
        val, "? [Y/n]\n"
    )

    request = TLV_SET(st.tlv_area, TIPC_TLV_LINK_CONFIG, req_tlv)
    tipc_config_do_command(st, cmd, st.tlv_area, request, st.tlv_area)

    tipc_config_cprintf(
        st, "Link <", name, ">", tipc_config_for_dest(st), " changed ", vname, " to ", val,
        "\n"
    )
    return nothing
end

# PORT: tipc-config.c set_linkset_value as tipc_config_set_linkset_value
"`<linkname>|<pattern>/<value>`: set the property `vname` of these links (tipc-config.c)."
function tipc_config_set_linkset_value(
    st::tipc_config_t, args::String, vname::String, cmd::UInt16
)::Nothing
    s = findfirst(==(UInt8('/')), codeunits(args))
    s === nothing && tipc_config_fatal(
        st, "Syntax: tipcConfig -l", string(vname[1]), "=<link-name>|<pattern>/<",
        vname,
        ">\n"
    )
    scanned = _tipc_scan_numbers(_tipc_tail(args, s), 1, ',')
    scanned === nothing &&
        tipc_config_fatal(st, "non-numeric link ", vname, " specified\n")
    val = scanned[1]
    links = _tipc_head(args, s)

    startswith(links, "?") ||
        return tipc_config_set_link_value(st, links, UInt32(0), vname, cmd, val)
    return tipc_config_do_these_links(
        tipc_config_set_link_value, st, UInt32(0), _tipc_tail(links, 1), vname, cmd, val
    )
end

# PORT: tipc-config.c set_linkset_tolerance as tipc_config_set_linkset_tolerance
"`-lt=<linkname>|<pattern>/<value>` (tipc-config.c)."
tipc_config_set_linkset_tolerance(st::tipc_config_t, args::String)::Nothing =
    tipc_config_set_linkset_value(st, args, "tolerance", TIPC_CMD_SET_LINK_TOL)

# PORT: tipc-config.c set_linkset_priority as tipc_config_set_linkset_priority
"`-lp=<linkname>|<pattern>/<value>` (tipc-config.c)."
tipc_config_set_linkset_priority(st::tipc_config_t, args::String)::Nothing =
    tipc_config_set_linkset_value(st, args, "priority", TIPC_CMD_SET_LINK_PRI)

# PORT: tipc-config.c set_linkset_window as tipc_config_set_linkset_window
"`-lw=<linkname>|<pattern>/<value>` (tipc-config.c)."
tipc_config_set_linkset_window(st::tipc_config_t, args::String)::Nothing =
    tipc_config_set_linkset_value(st, args, "window", TIPC_CMD_SET_LINK_WINDOW)

# PORT: tipc-config.c enable_bearer as tipc_config_enable_bearer
"`-be=<bname>[/<scope>[/<priority>]]`, more of them with commas between (tipc-config.c)."
function tipc_config_enable_bearer(st::tipc_config_t, args::String)::Nothing
    rest::Union{Nothing, String} = args
    while rest !== nothing
        sc = st.dest & 0xfffff000                               # defaults to cluster scope
        pri = TIPC_MEDIA_LINK_PRI                               # defaults to media priority

        a, rest = tipc_config_get_arg(rest)
        slash = findfirst(==(UInt8('/')), codeunits(a))
        if slash !== nothing
            sc_str = _tipc_tail(a, slash)
            a = _tipc_head(a, slash)
            slash = findfirst(==(UInt8('/')), codeunits(sc_str))
            if slash !== nothing
                pri_str = _tipc_tail(sc_str, slash)
                sc_str = _tipc_head(sc_str, slash)
                if !isempty(pri_str)
                    scanned = _tipc_scan_numbers(pri_str, 1, ',')
                    scanned === nothing && tipc_config_fatal(
                        st, "non-numeric bearer priority specified\n"
                    )
                    pri = scanned[1]
                end
            end
            isempty(sc_str) || (sc = tipc_config_str2addr(st, sc_str))
        end

        if pri == TIPC_MEDIA_LINK_PRI
            tipc_config_confirm(
                st, "Enable bearer <", a, ">", tipc_config_for_dest(st),
                " with detection scope ", tipc_config_addr2str(sc),
                " and default media priority? [Y/n]"
            )
        else
            tipc_config_confirm(
                st, "Enable bearer <", a, ">", tipc_config_for_dest(st),
                " with detection scope ", tipc_config_addr2str(sc), " and priority ", pri,
                "? [Y/n]"
            )
        end

        req_tlv = zeros(UInt8, 8 + TIPC_MAX_BEARER_NAME)        # struct tipc_bearer_config
        _tipc_u32!(req_tlv, 0, hton(pri))
        _tipc_u32!(req_tlv, 4, hton(sc))
        _tipc_put_string!(req_tlv, 8, a, TIPC_MAX_BEARER_NAME - 1)

        request = TLV_SET(st.tlv_area, TIPC_TLV_BEARER_CONFIG, req_tlv)
        tipc_config_do_command(
            st, TIPC_CMD_ENABLE_BEARER, st.tlv_area, request, st.tlv_area
        )

        tipc_config_cprintf(
            st, "Bearer <", a, "> enabled", tipc_config_for_dest(st), "\n"
        )
    end
    return nothing
end

# PORT: tipc-config.c disable_bearer as tipc_config_disable_bearer
"Disable the bearer `bname` (tipc-config.c)."
function tipc_config_disable_bearer(st::tipc_config_t, bname::String)::Nothing
    bearer_name = zeros(UInt8, TIPC_MAX_BEARER_NAME)
    _tipc_put_string!(bearer_name, 0, bname, TIPC_MAX_BEARER_NAME - 1)
    name = _tipc_cstring(bearer_name, 0)

    tipc_config_confirm(
        st, "Disable bearer <", name, ">", tipc_config_for_dest(st), " ? [Y/n]"
    )

    request = TLV_SET(st.tlv_area, TIPC_TLV_BEARER_NAME, bearer_name)
    tipc_config_do_command(st, TIPC_CMD_DISABLE_BEARER, st.tlv_area, request, st.tlv_area)

    tipc_config_cprintf(
        st, "Bearer <", name, "> disabled", tipc_config_for_dest(st), "\n"
    )
    return nothing
end

# PORT: tipc-config.c disable_bearerset as tipc_config_disable_bearerset
"`-bd=<bname>|<pattern>`, more names with commas between (tipc-config.c)."
function tipc_config_disable_bearerset(st::tipc_config_t, args::String)::Nothing
    startswith(args, "?") && return tipc_config_do_these_bearers(
        tipc_config_disable_bearer, st, _tipc_tail(args, 1)     # name pattern
    )
    rest::Union{Nothing, String} = args
    while rest !== nothing                                      # list of names
        name, rest = tipc_config_get_arg(rest)
        tipc_config_disable_bearer(st, name)
    end
    return nothing
end

# ── the command line ──────────────────────────────────────────────────────────────────────────────

# PORT: tipc-config.c command as tipc_config_command
# DIVERGES: (2). `fcn` is the index in the table of `tipc_config_cmd_array`.
struct tipc_config_command
    fcn::Int
    args::String
end

# PORT: tipc-config.c usage as tipc_config_usage
const tipc_config_usage = string(
    "Usage: \n",
    "       tipc-config option [option ...]\n",
    "  \n",
    "  valid options:\n",
    "  -v                                         Verbose output\n",
    "  -i                                         Interactive set operations\n",
    "  -dest  =<addr>                             Command destination node\n",
    "  -addr [=<addr>]                            Get/set node address\n",
    "  -netid[=<value>]                           Get/set network id\n",
    "  -mng  [=enable|disable]                    Get/set remote management\n",
    "  -nt   [=[<depth>,]<type>[,<low>[,<up>]]]   Get name table\n",
    "        where <depth> = types|names|ports|all\n",
    "  -p                                         Get port info\n",
    "  -m                                         Get media\n",
    "  -b    [=<pattern>]                         Get bearers\n",
    "  -be    =<bname>[/<scope>[/<priority>]]]    Enable bearer\n",
    "  -bd    =<bname>|<pattern>                  Disable bearer\n",
    "  -n    [=<addr>]                            Get nodes in domain\n",
    "  -l    [=<addr>|<pattern>]                  Get links for domain\n",
    "  -ls   [=<linkname>|<pattern>]              Get link statistics\n",
    "  -lsr   =<linkname>|<pattern>               Reset link statistics\n",
    "  -lp    =<linkname>|<pattern>/<value>       Set link priority\n",
    "  -lt    =<linkname>|<pattern>/<value>       Set link tolerance\n",
    "  -lw    =<linkname>|<pattern>/<value>       Set link window\n",
    "  -max_ports | -max_publ | -max_subscr |     Get/set max number of ports,\n",
    "  -max_zones | -max_clusters | -max_nodes |  publications, etc.\n",
    "  -max_slaves [=<value>]                     \n",
    "  -log  [=<size>]                            Dump/resize log\n",
    "  -V                                         Program version\n",
    "  -help                                      This usage list\n"
)

# PORT: tipc-config.c OPT_BASE as TIPC_CONFIG_OPT_BASE
const TIPC_CONFIG_OPT_BASE = Int('@')

# ORIGINAL (S13CLIBC2): `struct option` of <getopt.h> without its unused field `flag`; `has_arg` is 0 when an argument
# is not allowed, 1 when it is required, 2 when it is optional.
struct tipc_config_option
    name::String
    has_arg::Int
    val::Int
end

# PORT: tipc-config.c options as tipc_config_options
const tipc_config_options = [
    tipc_config_option("help", 0, Int('0')),
    tipc_config_option("v", 0, Int('1')),
    tipc_config_option("i", 0, Int('2')),
    tipc_config_option("dest", 1, Int('3')),
    tipc_config_option("V", 0, Int('4')),
    tipc_config_option("addr", 2, TIPC_CONFIG_OPT_BASE + 0),
    tipc_config_option("netid", 2, TIPC_CONFIG_OPT_BASE + 1),
    tipc_config_option("mng", 2, TIPC_CONFIG_OPT_BASE + 2),
    tipc_config_option("nt", 2, TIPC_CONFIG_OPT_BASE + 3),
    tipc_config_option("p", 0, TIPC_CONFIG_OPT_BASE + 4),
    tipc_config_option("m", 0, TIPC_CONFIG_OPT_BASE + 7),
    tipc_config_option("b", 2, TIPC_CONFIG_OPT_BASE + 8),
    tipc_config_option("be", 1, TIPC_CONFIG_OPT_BASE + 9),
    tipc_config_option("bd", 1, TIPC_CONFIG_OPT_BASE + 10),
    tipc_config_option("n", 2, TIPC_CONFIG_OPT_BASE + 11),
    tipc_config_option("l", 2, TIPC_CONFIG_OPT_BASE + 13),
    tipc_config_option("ls", 2, TIPC_CONFIG_OPT_BASE + 14),
    tipc_config_option("lsr", 1, TIPC_CONFIG_OPT_BASE + 15),
    tipc_config_option("lp", 1, TIPC_CONFIG_OPT_BASE + 20),
    tipc_config_option("lw", 1, TIPC_CONFIG_OPT_BASE + 21),
    tipc_config_option("lt", 1, TIPC_CONFIG_OPT_BASE + 22),
    tipc_config_option("max_ports", 2, TIPC_CONFIG_OPT_BASE + 25),
    tipc_config_option("max_subscr", 2, TIPC_CONFIG_OPT_BASE + 26),
    tipc_config_option("max_publ", 2, TIPC_CONFIG_OPT_BASE + 27),
    tipc_config_option("max_zones", 2, TIPC_CONFIG_OPT_BASE + 28),
    tipc_config_option("max_clusters", 2, TIPC_CONFIG_OPT_BASE + 29),
    tipc_config_option("max_nodes", 2, TIPC_CONFIG_OPT_BASE + 30),
    tipc_config_option("max_slaves", 2, TIPC_CONFIG_OPT_BASE + 31),
    tipc_config_option("log", 2, TIPC_CONFIG_OPT_BASE + 32)
]

# PORT: tipc-config.c cmd_array as tipc_config_cmd_array
# DIVERGES: the table of function pointers is a function of the index; false where the table holds NULL.
"Run entry `i` (from 0) of the program's command table on `args` (tipc-config.c)."
function tipc_config_cmd_array(st::tipc_config_t, i::Int, args::String)::Bool
    if i == 0
        tipc_config_set_node_addr(st, args)
    elseif i == 1
        tipc_config_set_netid(st, args)
    elseif i == 2
        tipc_config_set_remote_mng(st, args)
    elseif i == 3
        tipc_config_show_name_table(st, args)
    elseif i == 4
        tipc_config_show_ports(st, args)
    elseif i == 7
        tipc_config_get_media(st, args)
    elseif i == 8
        tipc_config_get_bearerset(st, args)
    elseif i == 9
        tipc_config_enable_bearer(st, args)
    elseif i == 10
        tipc_config_disable_bearerset(st, args)
    elseif i == 11
        tipc_config_get_nodes(st, args)
    elseif i == 13
        tipc_config_get_linkset(st, args)
    elseif i == 14
        tipc_config_show_linkset_stats(st, args)
    elseif i == 15
        tipc_config_reset_linkset_stats(st, args)
    elseif i == 20
        tipc_config_set_linkset_priority(st, args)
    elseif i == 21
        tipc_config_set_linkset_window(st, args)
    elseif i == 22
        tipc_config_set_linkset_tolerance(st, args)
    elseif i == 25
        tipc_config_set_max_ports(st, args)
    elseif i == 26
        tipc_config_set_max_subscr(st, args)
    elseif i == 27
        tipc_config_set_max_publ(st, args)
    elseif i == 28
        tipc_config_set_max_zones(st, args)
    elseif i == 29
        tipc_config_set_max_clusters(st, args)
    elseif i == 30
        tipc_config_set_max_nodes(st, args)
    elseif i == 31
        tipc_config_set_max_slaves(st, args)
    elseif i == 32
        tipc_config_set_log_size(st, args)
    else
        return false
    end
    return true
end

# ORIGINAL (S13CLIBC2): the state of `getopt_long_only`: the next element of `argv` and the elements passed over that are
# no options (upstream's C library moves these behind the options).
mutable struct tipc_config_getopt
    const argv::Vector{String}
    optind::Int                         # 1-based; upstream's `optind` is 0-based
    const nonopts::Vector{String}
end

# ORIGINAL (S13CLIBC2): `getopt_long_only(argc, argv, "", longopts, NULL)` of the C library, written from its manual page
# for an empty short option string: `-name` and `--name` are the same, a name may be cut short when that names one
# option only, `=` starts an argument, `--` ends the options.
"""
The next option of `g.argv`: its `val` and its argument (`nothing`: none); `'?'` after a message on `err` for an
option that is not in `longopts` or has a wrong argument; -1 when there is none left.
"""
function tipc_config_getopt_long_only(
    g::tipc_config_getopt, longopts::Vector{tipc_config_option}, err::IO
)::Tuple{Int, Union{Nothing, String}}
    argc = length(g.argv)
    while g.optind <= argc
        element = g.argv[g.optind]
        startswith(element, "-") && element != "-" && break
        haskey(ENV, "POSIXLY_CORRECT") && return -1, nothing    # the first one ends the options
        push!(g.nonopts, element)
        g.optind += 1
    end
    g.optind > argc && return -1, nothing
    element = g.argv[g.optind]
    g.optind += 1
    element == "--" && return -1, nothing

    prefix = startswith(element, "--") ? "--" : "-"
    text = _tipc_tail(element, ncodeunits(prefix))
    equals = findfirst(==(UInt8('=')), codeunits(text))
    name = equals === nothing ? text : _tipc_head(text, equals)

    found = findfirst(o -> o.name == name, longopts)
    if found === nothing
        some = findall(o -> startswith(o.name, name), longopts)
        if length(some) > 1
            print(
                err, g.argv[1], ": option '", prefix, text,
                "' is ambiguous; possibilities:"
            )
            for k in some
                print(err, " '", prefix, longopts[k].name, "'")
            end
            print(err, "\n")
            return Int('?'), nothing
        elseif isempty(some)
            print(err, g.argv[1], ": unrecognized option '", prefix, text, "'\n")
            return Int('?'), nothing
        end
        found = some[1]
    end

    option = longopts[found]
    if equals !== nothing
        option.has_arg != 0 && return option.val, _tipc_tail(text, equals)
        print(
            err, g.argv[1], ": option '", prefix, option.name,
            "' doesn't allow an argument\n"
        )
        return Int('?'), nothing
    elseif option.has_arg == 1
        if g.optind <= argc
            g.optind += 1
            return option.val, g.argv[g.optind - 1]
        end
        print(err, g.argv[1], ": option '", prefix, option.name, "' requires an argument\n")
        return Int('?'), nothing
    end
    return option.val, nothing
end

# ORIGINAL (S13CLIBC2): the body of tipc-config.c `main`, whose `exit` calls `tipc_config_main` catches.
function _tipc_config_run(st::tipc_config_t, argv::Vector{String}, version::String)::Int
    length(argv) == 1 && tipc_config_fatal(st, tipc_config_usage)

    st.dest = tipc_config_own_node(st)

    commands = tipc_config_command[]
    g = tipc_config_getopt(argv, 2, String[])
    while true
        c, optarg = tipc_config_getopt_long_only(g, tipc_config_options, st.err)
        c == -1 && break
        if c >= TIPC_CONFIG_OPT_BASE
            length(commands) >= TIPC_CONFIG_MAX_COMMANDS &&
                tipc_config_fatal(st, "too many options specified\n")
            push!(
                commands,
                tipc_config_command(
                    c - TIPC_CONFIG_OPT_BASE, optarg === nothing ? "" : optarg
                )
            )
        elseif c == Int('0')
            tipc_config_fatal(st, tipc_config_usage)
        elseif c == Int('1')
            st.verbose = true
        elseif c == Int('2')
            st.interactive = true
        elseif c == Int('3')
            st.dest = tipc_config_str2addr(st, optarg::String)
        elseif c == Int('4')
            print(st.out, "TIPC configuration tool version ", version, "\n")
        else
            throw(tipc_config_exit(1))                          # getopt_long_only() printed the message
        end
    end

    append!(g.nonopts, view(argv, (g.optind):length(argv)))
    isempty(g.nonopts) || tipc_config_fatal(
        # detects arguments that don't start with a '-' sign
        st, "unexpected command argument '", g.nonopts[1], "'\n"
    )

    for command in commands
        tipc_config_cmd_array(st, command.fcn, command.args) ||
            tipc_config_fatal(st, "command table error\n")
    end
    return 0
end

# PORT: tipc-config.c main as tipc_config_main
# DIVERGES: (1), (3), (4).
"""
The program: the options of `argv`, then their commands in order, most of which wait until all options are read, in case
a later one bears on them; the exit status (tipc-config.c `main`).
"""
function tipc_config_main(
    argv::Vector{String}, stdin_::IO, stdout_::IO, stderr_::IO;
    version::String="", net::N=tipc_config_kernel()
)::Int where {N}
    st = tipc_config_t(stdin_, stdout_, stderr_, net)
    try
        return _tipc_config_run(st, argv, version)
    catch e
        e isa tipc_config_exit || rethrow()
        return e.status
    end
end
