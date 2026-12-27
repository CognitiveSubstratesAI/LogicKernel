# ORIGINAL: a test of packages/tipc/tipcutils/tipc-config.c (no upstream test)
# test/library/test_s13clibc2_tipc_config.jl — the options, commands, requests and messages of the program.
# The rows of CASES are the answers of the C program at the tipc pin, compiled with `VERSION` "X", its two transport
# functions and `own_node` replaced by ones that write the request down and hand out a canned reply. In a request the bytes
# behind the end of a link name are left out of the comparison: the C does not set them.
# NOT RUN when written (edit-only, S13CLIBC2): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: NONE — a program over bytes, streams and sockets; no term is built

const Reply = Union{Nothing, Vector{UInt8}}

"A node that answers each command with a canned reply (`nothing`: an error message) and keeps the requests."
struct CannedNode
    node::UInt32
    replies::Dict{UInt16, Reply}
    requests::Vector{String}
end

const Canned = LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, CannedNode}

function _canned(
    st::Canned, kind::String, cmd::UInt16, req::Vector{UInt8}, n::Int, rep::Vector{UInt8}
)
    data = req[1:n]
    while !isempty(data) && data[end] == 0x00
        pop!(data)
    end
    cmdhex = string(cmd; base=16, pad=4)
    push!(st.net.requests, "$kind $(st.dest) $cmdhex $n $(bytes2hex(data))")
    reply = get(st.net.replies, cmd, UInt8[])
    reply === nothing && return -1
    copyto!(rep, reply)
    return length(reply)
end

LK.tipc_config_own_node(st::Canned) = st.net.node
function LK.tipc_config_do_command_netlink(
    st::Canned, cmd::UInt16, req::Vector{UInt8}, n::Int, rep::Vector{UInt8}
)
    return _canned(st, "netlink", cmd, req, n, rep)
end
function LK.tipc_config_do_command_tipc(
    st::Canned, cmd::UInt16, req::Vector{UInt8}, n::Int, rep::Vector{UInt8}
)
    return _canned(st, "tipc", cmd, req, n, rep)
end

R(replies::Pair...) = Dict{UInt16, Reply}(replies...)

_be(v::Integer, n::Int) = UInt8[(v >> (8 * k)) % UInt8 for k in (n - 1):-1:0]
_name(s::String, n::Int) = vcat(codeunits(s), zeros(UInt8, n - ncodeunits(s)))
function _item(type::Int, data::AbstractVector{UInt8})
    n = 4 + length(data)
    return vcat(_be(n, 2), _be(type, 2), data, zeros(UInt8, mod(-n, 4)))
end
_unsigned(v::Integer) = _item(2, _be(v, 4))
_ultra(s::String) = _item(5, vcat(codeunits(s), 0x00))
_error(code::Vector{UInt8}, s::String) = _item(16, vcat(code, codeunits(s), 0x00))
_node(addr::UInt32, up::Int) = _item(21, vcat(_be(addr, 4), _be(up, 4)))
_media(s::String) = _item(18, _name(s, 16))
_bearer(s::String) = _item(19, _name(s, 32))
_link(dest::UInt32, up::Int, s::String) =
    _item(22, vcat(_be(dest, 4), _be(up, 4), _name(s, 68)))

const LINKS = vcat(
    _link(0x01001002, 1, "1.1.1:eth0-1.1.2:eth0"),
    _link(0x01001003, 0, "1.1.1:eth1-1.1.3:eth0"), _link(0x00000000, 1, "multicast-link")
)
const BEARERS = vcat(_bearer("eth:eth0"), _bearer("eth:eth1"))
const USAGE = LK.tipc_config_usage

# (arguments, replies, standard input, exit status, standard output, standard error, requests)
const CASES = [
    (
        String[],
        R(), "", 1,
        USAGE,
        "",
        String[]
    ),
    (
        ["-help"],
        R(), "", 1,
        USAGE,
        "",
        String[]
    ),
    (
        ["-V"],
        R(), "", 0,
        "TIPC configuration tool version X\n",
        "",
        String[]
    ),
    (
        ["-v", "-V", "-addr"],
        R(), "", 0,
        "TIPC configuration tool version X\nnode address: <1.1.1>\n",
        "",
        ["netlink 16781313 0000 0 "]
    ),
    (
        ["-addr"],
        R(), "", 0,
        "node address: <1.1.1>\n",
        "",
        ["netlink 16781313 0000 0 "]
    ),
    (
        ["-dest=1.1.2", "-addr"],
        R(), "", 0,
        "node address: <1.1.2>\n",
        "",
        ["tipc 16781314 0000 0 "]
    ),
    (
        ["-dest", "1.1.2", "-addr"],
        R(), "", 0,
        "node address: <1.1.2>\n",
        "",
        ["tipc 16781314 0000 0 "]
    ),
    (
        ["-dest=1.1", "-addr"],
        R(), "", 1,
        "invalid network address, use syntax: Z.C.N\n",
        "",
        String[]
    ),
    (
        ["-dest=1.1.5000"],
        R(), "", 1,
        "network address field value(s) too large\n",
        "",
        String[]
    ),
    (
        ["-dest=256.1.1"],
        R(), "", 1,
        "network address field value(s) too large\n",
        "",
        String[]
    ),
    (
        ["-dest=-1.1.1"],
        R(), "", 1,
        "network address field value(s) too large\n",
        "",
        String[]
    ),
    (
        ["-dest= 1.+1. 2", "-addr"],
        R(), "", 0,
        "node address: <1.1.2>\n",
        "",
        ["tipc 16781314 0000 0 "]
    ),
    (
        ["-dest=1.1.1x"],
        R(), "", 1,
        "invalid network address, use syntax: Z.C.N\n",
        "",
        String[]
    ),
    (
        ["-dest=1.99999999999999999999.1"],
        R(), "", 1,
        "network address field value(s) too large\n",
        "",
        String[]
    ),
    (
        ["-v", "-addr=1.1.7"],
        R(), "", 0,
        "node address now set to <1.1.7>\n",
        "",
        ["netlink 16781313 8001 8 0008001101001007"]
    ),
    (
        ["-v", "-i", "-addr=1.1.7"],
        R(), " \n y", 0,
        "change node address to <1.1.7>? (this will delete all links) [Y/n]\nnode address now set to <1.1.7>\n",
        "",
        ["netlink 16781313 8001 8 0008001101001007"]
    ),
    (
        ["-v", "-i", "-addr=1.1.7"],
        R(), "n", 0,
        "change node address to <1.1.7>? (this will delete all links) [Y/n]\nExiting...\n",
        "",
        String[]
    ),
    (
        ["-v", "-i", "-addr=1.1.7"],
        R(), "", 0,
        "change node address to <1.1.7>? (this will delete all links) [Y/n]\nExiting...\n",
        "",
        String[]
    ),
    (
        ["-addr=1.1.7", "-addr", "-max_ports"],
        R(0x4004 => _unsigned(8191)), "", 0,
        "node address: <1.1.7>\nmaximum allowed ports for node <1.1.7>: 8191\n",
        "",
        [
            "netlink 16781313 8001 8 0008001101001007", "tipc 16781319 0000 0 ",
            "tipc 16781319 4004 0 "
        ]
    ),
    (
        ["-mng"],
        R(0x4003 => _unsigned(1)), "", 0,
        "remote management: enabled\n",
        "",
        ["netlink 16781313 4003 0 "]
    ),
    (
        ["-mng"],
        R(0x4003 => _unsigned(0)), "", 0,
        "remote management: disabled\n",
        "",
        ["netlink 16781313 4003 0 "]
    ),
    (
        ["-mng"],
        R(0x4003 => _ultra("x")), "", 1,
        "corrupted reply message\n",
        "",
        ["netlink 16781313 4003 0 "]
    ),
    (
        ["-mng"],
        R(), "", 1,
        "corrupted reply message\n",
        "",
        ["netlink 16781313 4003 0 "]
    ),
    (
        ["-v", "-mng=enable"],
        R(), "", 0,
        "remote management enabled\n",
        "",
        ["netlink 16781313 8003 8 0008000200000001"]
    ),
    (
        ["-v", "-mng=disable", "-dest=1.1.3"],
        R(), "", 0,
        "remote management for node <1.1.3> disabled\n",
        "",
        ["tipc 16781315 8003 8 00080002"]
    ),
    (
        ["-i", "-mng=enable"],
        R(), "Y", 0,
        "enable remote management? [Y/n]\n",
        "",
        ["netlink 16781313 8003 8 0008000200000001"]
    ),
    (
        ["-mng=on"],
        R(), "", 1,
        "invalid argument for remote management\n",
        "",
        String[]
    ),
    (
        [
            "-max_ports", "-max_publ", "-max_subscr", "-max_zones", "-max_clusters",
            "-max_nodes", "-max_slaves", "-netid"
        ],
        R(
            0x4004 => _unsigned(1),
            0x4005 => _unsigned(2),
            0x4006 => _unsigned(3),
            0x4007 => _unsigned(4),
            0x4008 => _unsigned(5),
            0x4009 => _unsigned(6),
            0x400a => _unsigned(7),
            0x400b => _unsigned(4711)
        ), "", 0,
        "maximum allowed ports: 1\nmaximum allowed publications: 2\nmaximum allowed subscriptions: 3\nmaximum allowed zones: 4\nmaximum allowed clusters: 5\nmaximum allowed nodes: 6\nmaximum allowed secondary nodes: 7\ncurrent network id: 4711\n",
        "",
        [
            "netlink 16781313 4004 0 ", "netlink 16781313 4005 0 ",
            "netlink 16781313 4006 0 ", "netlink 16781313 4007 0 ",
            "netlink 16781313 4008 0 ", "netlink 16781313 4009 0 ",
            "netlink 16781313 400a 0 ", "netlink 16781313 400b 0 "
        ]
    ),
    (
        [
            "-v", "-i", "-max_ports=1", "-max_publ=2", "-max_subscr=3", "-max_zones=4",
            "-max_clusters=5", "-max_nodes=6", "-max_slaves=7", "-netid=8"
        ],
        R(), "yyyyyyyy", 0,
        "set max ports to 1? (this will restart TIPC) [Y/n]\nmax ports now set to 1\nset max publications to 2? [Y/n]\nmax publications now set to 2\nset max subscriptions to 3? [Y/n]\nmax subscriptions now set to 3\nset max zones to 4? (this will reset all links) [Y/n]\nmax zones now set to 4\nset max clusters to 5? (this will reset all links) [Y/n]\nmax clusters now set to 5\nset max nodes to 6? (this will reset all links) [Y/n]\nmax nodes now set to 6\nset max secondary nodes to 7? (this will reset all links) [Y/n]\nmax secondary nodes now set to 7\nset network identity to 8? (this will reset all links) [Y/n]\nnetwork identity now set to 8\n",
        "",
        [
            "netlink 16781313 8004 8 0008000200000001",
            "netlink 16781313 8005 8 0008000200000002",
            "netlink 16781313 8006 8 0008000200000003",
            "netlink 16781313 8007 8 0008000200000004",
            "netlink 16781313 8008 8 0008000200000005",
            "netlink 16781313 8009 8 0008000200000006",
            "netlink 16781313 800a 8 0008000200000007",
            "netlink 16781313 800b 8 0008000200000008"
        ]
    ),
    (
        ["-netid=x"],
        R(), "", 1,
        "invalid numeric argument for network identity\n",
        "",
        String[]
    ),
    (
        ["-netid=1 "],
        R(), "", 1,
        "invalid numeric argument for network identity\n",
        "",
        String[]
    ),
    (
        ["-v", "-netid=-1"],
        R(), "", 0,
        "network identity now set to 4294967295\n",
        "",
        ["netlink 16781313 800b 8 00080002ffffffff"]
    ),
    (
        ["-v", "-netid=4294967297"],
        R(), "", 0,
        "network identity now set to 1\n",
        "",
        ["netlink 16781313 800b 8 0008000200000001"]
    ),
    (
        ["-v", "-netid=99999999999999999999"],
        R(), "", 0,
        "network identity now set to 4294967295\n",
        "",
        ["netlink 16781313 800b 8 00080002ffffffff"]
    ),
    (
        ["-dest=1.1.2", "-netid"],
        R(0x400b => _unsigned(4711)), "", 0,
        "current network id for node <1.1.2>: 4711\n",
        "",
        ["tipc 16781314 400b 0 "]
    ),
    (
        ["-v", "-v", "-v", "-p", "-p", "-p", "-p", "-p", "-p", "-p", "-p", "-p"],
        R(0x0006 => _ultra("")), "", 1,
        "too many options specified\n",
        "",
        String[]
    ),
    (
        ["-netid=5"],
        R(0x800b => _error(UInt8[0x81], "")), "", 1,
        "must be network administrator to perform operation\n",
        "",
        ["netlink 16781313 800b 8 0008000200000005"]
    ),
    (
        ["-netid=5"],
        R(0x800b => _error(UInt8[0x85], " (range)")), "", 1,
        "invalid argument (range)\n",
        "",
        ["netlink 16781313 800b 8 0008000200000005"]
    ),
    (
        ["-netid=5"],
        R(0x800b => _error(UInt8[0x86], "!")), "", 1,
        "unknown error!\n",
        "",
        ["netlink 16781313 800b 8 0008000200000005"]
    ),
    (
        ["-netid=5"],
        R(0x800b => _error(UInt8[], "plain text")), "", 1,
        "plain text\n",
        "",
        ["netlink 16781313 800b 8 0008000200000005"]
    ),
    (
        ["-netid=5"],
        R(0x800b => nothing), "", 0,
        "",
        "",
        ["netlink 16781313 800b 8 0008000200000005"]
    ),
    (
        ["-netid"],
        R(0x400b => nothing), "", 1,
        "corrupted reply message\n",
        "",
        ["netlink 16781313 400b 0 "]
    ),
    (
        ["-n"],
        R(), "", 0,
        "Nodes known:\nNone\n",
        "",
        ["netlink 16781313 0001 8 00080011"]
    ),
    (
        ["-n"],
        R(0x0001 => vcat(_node(0x01001002, 1), _node(0x01001003, 0))), "", 0,
        "Nodes known:\n<1.1.2>: up\n<1.1.3>: down\n",
        "",
        ["netlink 16781313 0001 8 00080011"]
    ),
    (
        ["-n=1.1.0", "-dest=1.1.9"],
        R(0x0001 => _node(0x01001002, 1)), "", 0,
        "Nodes known for node <1.1.9> within domain <1.1.0>:\n<1.1.2>: up\n",
        "",
        ["tipc 16781321 0001 8 00080011010010"]
    ),
    (
        ["-n"],
        R(0x0001 => _unsigned(1)), "", 1,
        "Nodes known:\ncorrupted reply message\n",
        "",
        ["netlink 16781313 0001 8 00080011"]
    ),
    (
        ["-n"],
        R(0x0001 => nothing), "", 1,
        "Nodes known:\ncorrupted reply message\n",
        "",
        ["netlink 16781313 0001 8 00080011"]
    ),
    (
        ["-l"],
        R(0x0004 => LINKS), "", 0,
        "Links:\n1.1.1:eth0-1.1.2:eth0: up\n1.1.1:eth1-1.1.3:eth0: down\nmulticast-link: up\n",
        "",
        ["netlink 16781313 0004 8 00080011"]
    ),
    (
        ["-l"],
        R(), "", 0,
        "Links:\nNo links found\n",
        "",
        ["netlink 16781313 0004 8 00080011"]
    ),
    (
        ["-l=1.1.0"],
        R(0x0004 => LINKS), "", 0,
        "Links within domain <1.1.0>:\n1.1.1:eth0-1.1.2:eth0: up\n1.1.1:eth1-1.1.3:eth0: down\nmulticast-link: up\n",
        "",
        ["netlink 16781313 0004 8 00080011010010"]
    ),
    (
        ["-l=?eth1"],
        R(0x0004 => LINKS), "", 0,
        "Links:\n1.1.1:eth1-1.1.3:eth0: down\n",
        "",
        ["netlink 16781313 0004 8 00080011"]
    ),
    (
        ["-l=?nothing"],
        R(0x0004 => LINKS), "", 0,
        "Links:\nNo links found matching pattern 'nothing'\n",
        "",
        ["netlink 16781313 0004 8 00080011"]
    ),
    (
        ["-l"],
        R(0x0004 => BEARERS), "", 1,
        "Links:\ncorrupted reply message in do_these_links\n",
        "",
        ["netlink 16781313 0004 8 00080011"]
    ),
    (
        ["-ls"],
        R(0x0004 => LINKS, 0x000b => _ultra("stats")), "", 0,
        "stats\nstats\nstats\n",
        "",
        [
            "netlink 16781313 0004 8 00080011",
            "netlink 16781313 000b 72 00480014312e312e313a657468302d312e312e323a65746830",
            "netlink 16781313 000b 72 00480014312e312e313a657468312d312e312e333a65746830",
            "netlink 16781313 000b 72 004800146d756c7469636173742d6c696e6b"
        ]
    ),
    (
        ["-ls=?eth1"],
        R(0x0004 => LINKS, 0x000b => _ultra("stats")), "", 0,
        "stats\n",
        "",
        [
            "netlink 16781313 0004 8 00080011",
            "netlink 16781313 000b 72 00480014312e312e313a657468312d312e312e333a65746830"
        ]
    ),
    (
        ["-ls=a-b", "-dest=1.1.4"],
        R(0x000b => _ultra("stats")), "", 0,
        "Link statistics for node <1.1.4>\nstats\n",
        "",
        ["tipc 16781316 000b 72 00480014612d62"]
    ),
    (
        ["-ls=a-b"],
        R(), "", 1,
        "corrupted reply message in show_link_stats\n",
        "",
        ["netlink 16781313 000b 72 00480014612d62"]
    ),
    (
        ["-v", "-lsr=?eth"],
        R(0x0004 => LINKS), "", 0,
        "Link 1.1.1:eth0-1.1.2:eth0 statistics reset\nLink 1.1.1:eth1-1.1.3:eth0 statistics reset\n",
        "",
        [
            "netlink 16781313 0004 8 00080011",
            "netlink 16781313 410c 72 00480014312e312e313a657468302d312e312e323a65746830",
            "netlink 16781313 410c 72 00480014312e312e313a657468312d312e312e333a65746830"
        ]
    ),
    (
        ["-v", "-lsr=multicast-link"],
        R(), "", 0,
        "Link multicast-link statistics reset\n",
        "",
        ["netlink 16781313 410c 72 004800146d756c7469636173742d6c696e6b"]
    ),
    (
        ["-lsr"],
        R(), "", 1,
        "",
        "tipc-config: option '-lsr' requires an argument\n",
        String[]
    ),
    (
        ["-v", "-lp=?eth/12"],
        R(0x0004 => LINKS), "", 0,
        "Link <1.1.1:eth0-1.1.2:eth0> changed priority to 12\nLink <1.1.1:eth1-1.1.3:eth0> changed priority to 12\n",
        "",
        [
            "netlink 16781313 0004 8 00080011",
            "netlink 16781313 4108 76 004c00180000000c312e312e313a657468302d312e312e323a65746830",
            "netlink 16781313 4108 76 004c00180000000c312e312e313a657468312d312e312e333a65746830"
        ]
    ),
    (
        ["-v", "-i", "-lt=a-b/1500"],
        R(), "y", 0,
        "Change tolerance of link <a-b> to 1500? [Y/n]\nLink <a-b> changed tolerance to 1500\n",
        "",
        ["netlink 16781313 4107 76 004c0018000005dc612d62"]
    ),
    (
        ["-lp=a-b"],
        R(), "", 1,
        "Syntax: tipcConfig -lp=<link-name>|<pattern>/<priority>\n",
        "",
        String[]
    ),
    (
        ["-lt=a-b/"],
        R(), "", 1,
        "non-numeric link tolerance specified\n",
        "",
        String[]
    ),
    (
        ["-lw=a-b/x"],
        R(), "", 1,
        "non-numeric link window specified\n",
        "",
        String[]
    ),
    (
        ["-v", "-lp=multicast-link/3"],
        R(), "", 0,
        "",
        "",
        String[]
    ),
    (
        ["-nt"],
        R(0x0005 => _ultra("Type Lower\n")), "", 0,
        "Type Lower\n",
        "",
        ["netlink 16781313 0005 20 0014001980000004"]
    ),
    (
        ["-nt=types"],
        R(0x0005 => _ultra("T\n")), "", 0,
        "T\n",
        "",
        ["netlink 16781313 0005 20 0014001980000001"]
    ),
    (
        ["-nt=names,7"],
        R(0x0005 => _ultra("T\n")), "", 0,
        "T\n",
        "",
        ["netlink 16781313 0005 20 00140019000000020000000700000000ffffffff"]
    ),
    (
        ["-nt=ports,7,8"],
        R(0x0005 => _ultra("T\n")), "", 0,
        "T\n",
        "",
        ["netlink 16781313 0005 20 0014001900000003000000070000000800000008"]
    ),
    (
        ["-nt=7,8,9"],
        R(0x0005 => _ultra("T\n")), "", 0,
        "T\n",
        "",
        ["netlink 16781313 0005 20 0014001900000004000000070000000800000009"]
    ),
    (
        ["-nt=all,x"],
        R(), "", 1,
        USAGE,
        "",
        String[]
    ),
    (
        ["-nt=q"],
        R(), "", 1,
        USAGE,
        "",
        String[]
    ),
    (
        ["-nt=7,8,9,1"],
        R(), "", 1,
        USAGE,
        "",
        String[]
    ),
    (
        ["-nt=1"],
        R(), "", 1,
        "corrupted reply message\n",
        "",
        ["netlink 16781313 0005 20 00140019000000040000000100000000ffffffff"]
    ),
    (
        ["-m"],
        R(0x0002 => vcat(_media("eth"), _media("ib"))), "", 0,
        "Media:\neth\nib\n",
        "",
        ["netlink 16781313 0002 0 "]
    ),
    (
        ["-m"],
        R(), "", 0,
        "Media:\nNo registered media\n",
        "",
        ["netlink 16781313 0002 0 "]
    ),
    (
        ["-m"],
        R(0x0002 => BEARERS), "", 1,
        "Media:\ncorrupted reply message\n",
        "",
        ["netlink 16781313 0002 0 "]
    ),
    (
        ["-b"],
        R(0x0003 => BEARERS), "", 0,
        "Bearers:\neth:eth0\neth:eth1\n",
        "",
        ["netlink 16781313 0003 0 "]
    ),
    (
        ["-b"],
        R(), "", 0,
        "Bearers:\nNo active bearers\n",
        "",
        ["netlink 16781313 0003 0 "]
    ),
    (
        ["-b=?eth1"],
        R(0x0003 => BEARERS), "", 0,
        "Bearers:\neth:eth1\n",
        "",
        ["netlink 16781313 0003 0 "]
    ),
    (
        ["-b=?x"],
        R(0x0003 => BEARERS), "", 0,
        "Bearers:\nNo bearers found matching pattern 'x'\n",
        "",
        ["netlink 16781313 0003 0 "]
    ),
    (
        ["-b=eth0"],
        R(), "", 1,
        "Bearers:\nInvalid argument 'eth0' \n",
        "",
        String[]
    ),
    (
        ["-v", "-be=eth:eth0,eth:eth1/1.1.0,eth:eth2/1.0.0/9,eth:eth3//5,eth:eth4//"],
        R(), "", 0,
        "Bearer <eth:eth0> enabled\nBearer <eth:eth1> enabled\nBearer <eth:eth2> enabled\nBearer <eth:eth3> enabled\nBearer <eth:eth4> enabled\n",
        "",
        [
            "netlink 16781313 4101 44 002c001700000020010010006574683a65746830",
            "netlink 16781313 4101 44 002c001700000020010010006574683a65746831",
            "netlink 16781313 4101 44 002c001700000009010000006574683a65746832",
            "netlink 16781313 4101 44 002c001700000005010010006574683a65746833",
            "netlink 16781313 4101 44 002c001700000020010010006574683a65746834"
        ]
    ),
    (
        ["-i", "-be=eth:eth0,eth:eth1//7"],
        R(), "yy", 0,
        "Enable bearer <eth:eth0> with detection scope <1.1.0> and default media priority? [Y/n]Enable bearer <eth:eth1> with detection scope <1.1.0> and priority 7? [Y/n]",
        "",
        [
            "netlink 16781313 4101 44 002c001700000020010010006574683a65746830",
            "netlink 16781313 4101 44 002c001700000007010010006574683a65746831"
        ]
    ),
    (
        ["-be=eth:eth0//x"],
        R(), "", 1,
        "non-numeric bearer priority specified\n",
        "",
        String[]
    ),
    (
        ["-be=e/1"],
        R(), "", 1,
        "invalid network address, use syntax: Z.C.N\n",
        "",
        String[]
    ),
    (
        ["-v", "-be=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"],
        R(), "", 0,
        "Bearer <bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb> enabled\n",
        "",
        [
            "netlink 16781313 4101 44 002c0017000000200100100062626262626262626262626262626262626262626262626262626262626262"
        ]
    ),
    (
        ["-v", "-bd=eth:eth0,eth:eth1"],
        R(), "", 0,
        "Bearer <eth:eth0> disabled\nBearer <eth:eth1> disabled\n",
        "",
        [
            "netlink 16781313 4102 36 002400136574683a65746830",
            "netlink 16781313 4102 36 002400136574683a65746831"
        ]
    ),
    (
        ["-v", "-i", "-bd=?eth1"],
        R(0x0003 => BEARERS), "y", 0,
        "Disable bearer <eth:eth1> ? [Y/n]Bearer <eth:eth1> disabled\n",
        "",
        ["netlink 16781313 0003 0 ", "netlink 16781313 4102 36 002400136574683a65746831"]
    ),
    (
        ["-v", "-bd=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"],
        R(), "", 0,
        "Bearer <bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb> disabled\n",
        "",
        [
            "netlink 16781313 4102 36 0024001362626262626262626262626262626262626262626262626262626262626262"
        ]
    ),
    (
        ["-p", "-dest=1.1.2"],
        R(0x0006 => _ultra("1: \n")), "", 0,
        "Ports for node <1.1.2>:\n1: \n",
        "",
        ["tipc 16781314 0006 0 "]
    ),
    (
        ["-p"],
        R(), "", 1,
        "corrupted reply message\n",
        "",
        ["netlink 16781313 0006 0 "]
    ),
    (
        ["-log"],
        R(0x410b => _ultra("log\n")), "", 0,
        "Log dump:\nlog\n",
        "",
        ["netlink 16781313 410b 0 "]
    ),
    (
        ["-log"],
        R(), "", 1,
        "corrupted reply message\n",
        "",
        ["netlink 16781313 410b 0 "]
    ),
    (
        ["-v", "-i", "-log=100"],
        R(), "y", 0,
        "set log size to 100? (this will discard current log contents) [Y/n]\nlog size now set to 100\n",
        "",
        ["netlink 16781313 410a 8 0008000200000064"]
    ),
    (
        ["--addr"],
        R(), "", 0,
        "node address: <1.1.1>\n",
        "",
        ["netlink 16781313 0000 0 "]
    ),
    (
        ["-ad"],
        R(), "", 0,
        "node address: <1.1.1>\n",
        "",
        ["netlink 16781313 0000 0 "]
    ),
    (
        ["-max_n"],
        R(0x4009 => _unsigned(6)), "", 0,
        "maximum allowed nodes: 6\n",
        "",
        ["netlink 16781313 4009 0 "]
    ),
    (
        ["-max"],
        R(), "", 1,
        "",
        "tipc-config: option '-max' is ambiguous; possibilities: '-max_ports' '-max_subscr' '-max_publ' '-max_zones' '-max_clusters' '-max_nodes' '-max_slaves'\n",
        String[]
    ),
    (
        ["--max_s=1"],
        R(), "", 1,
        "",
        "tipc-config: option '--max_s=1' is ambiguous; possibilities: '--max_subscr' '--max_slaves'\n",
        String[]
    ),
    (
        ["-x"],
        R(), "", 1,
        "",
        "tipc-config: unrecognized option '-x'\n",
        String[]
    ),
    (
        ["--x=1"],
        R(), "", 1,
        "",
        "tipc-config: unrecognized option '--x=1'\n",
        String[]
    ),
    (
        ["-=1"],
        R(), "", 1,
        "",
        "tipc-config: option '-=1' is ambiguous; possibilities: '-help' '-v' '-i' '-dest' '-V' '-addr' '-netid' '-mng' '-nt' '-p' '-m' '-b' '-be' '-bd' '-n' '-l' '-ls' '-lsr' '-lp' '-lw' '-lt' '-max_ports' '-max_subscr' '-max_publ' '-max_zones' '-max_clusters' '-max_nodes' '-max_slaves' '-log'\n",
        String[]
    ),
    (
        ["-p=1"],
        R(), "", 1,
        "",
        "tipc-config: option '-p' doesn't allow an argument\n",
        String[]
    ),
    (
        ["--help=1"],
        R(), "", 1,
        "",
        "tipc-config: option '--help' doesn't allow an argument\n",
        String[]
    ),
    (
        ["-be"],
        R(), "", 1,
        "",
        "tipc-config: option '-be' requires an argument\n",
        String[]
    ),
    (
        ["--be"],
        R(), "", 1,
        "",
        "tipc-config: option '--be' requires an argument\n",
        String[]
    ),
    (
        ["-dest"],
        R(), "", 1,
        "",
        "tipc-config: option '-dest' requires an argument\n",
        String[]
    ),
    (
        ["foo"],
        R(), "", 1,
        "unexpected command argument 'foo'\n",
        "",
        String[]
    ),
    (
        ["-V", "foo", "-v", "bar"],
        R(), "", 1,
        "TIPC configuration tool version X\nunexpected command argument 'foo'\n",
        "",
        String[]
    ),
    (
        ["-V", "--", "-v"],
        R(), "", 1,
        "TIPC configuration tool version X\nunexpected command argument '-v'\n",
        "",
        String[]
    ),
    (
        ["-V", "-"],
        R(), "", 1,
        "TIPC configuration tool version X\nunexpected command argument '-'\n",
        "",
        String[]
    ),
    (
        ["foo", "--", "x"],
        R(), "", 1,
        "unexpected command argument 'foo'\n",
        "",
        String[]
    ),
    (
        ["-addr", "--"],
        R(), "", 0,
        "node address: <1.1.1>\n",
        "",
        ["netlink 16781313 0000 0 "]
    ),
    (
        ["-addr", "1.1.2"],
        R(), "", 1,
        "unexpected command argument '1.1.2'\n",
        "",
        String[]
    )
]

function _run(args, replies, input)
    net = CannedNode(0x01001001, replies, String[])
    out = IOBuffer()
    err = IOBuffer()
    argv = String["tipc-config"; args]
    status = LK.tipc_config_main(argv, IOBuffer(input), out, err; version="X", net=net)
    return status, String(take!(out)), String(take!(err)), net.requests
end

"The program's state over the kernel's node, and its output."
function _kernel_state()
    out = IOBuffer()
    return LK.tipc_config_t(IOBuffer(), out, IOBuffer(), LK.tipc_config_kernel()), out
end

"The result of `f()`, or the program's exit."
function _exit_or(f)
    try
        return f()
    catch e
        e isa LK.tipc_config_exit || rethrow()
        return e
    end
end

@testset "tipc-config.c" begin
    @testset "usage" begin
        # the length and the sum of the bytes of the C program's text
        @test ncodeunits(USAGE) == 1684
        @test sum(Int, codeunits(USAGE)) == 115314
        @test startswith(USAGE, "Usage: \n       tipc-config option [option ...]\n  \n")
    end

    for (args, replies, input, status, out, err, requests) in CASES
        @testset "tipc-config $(join(args, ' '))" begin
            @test _run(args, replies, input) == (status, out, err, requests)
        end
    end

    @testset "a long link name is cut to its field" begin
        status, out, err, requests = _run(["-v", "-lw=" * "n"^80 * "/50"], R(), "")
        @test (status, err) == (0, "")
        @test out == "Link <" * "n"^67 * "> changed window to 50\n"
        @test requests == ["netlink 16781313 4109 76 004c001800000032" * "6e"^67]
    end

    @testset "POSIXLY_CORRECT" begin
        withenv("POSIXLY_CORRECT" => "1") do
            @test _run(["foo", "-V"], R(), "") ==
                (1, "unexpected command argument 'foo'\n", "", String[])
        end
        withenv("POSIXLY_CORRECT" => nothing) do
            @test _run(["foo", "-V"], R(), "")[2] ==
                "TIPC configuration tool version X\nunexpected command argument 'foo'\n"
        end
    end

    @testset "items" begin
        mem = fill(0xff, 24)
        @test LK.TLV_SPACE(0) == 4 && LK.TLV_SPACE(1) == 8 && LK.TLV_SPACE(4) == 8
        @test LK.TLV_SET(mem, 0x0005, UInt8[1, 2, 3]) == 8
        @test mem[1:9] == UInt8[0, 7, 0, 5, 1, 2, 3, 0, 0xff]
        @test LK.TLV_CHECK(mem, 0, UInt32(7), 0x0005)
        @test !LK.TLV_CHECK(mem, 0, UInt32(6), 0x0005)
        @test !LK.TLV_CHECK(mem, 0, UInt32(7), 0x0006)
        @test !LK.TLV_CHECK(mem, 0, UInt32(0x00010003), 0x0005)     # the room is a __u16
        mem[9:14] = UInt8[0, 6, 0, 5, 9, 9]
        list = LK.TLV_LIST_INIT(mem, UInt32(16))
        @test LK.TLV_LIST_CHECK(list, 0x0005) && LK.TLV_LIST_DATA(list) == 4
        LK.TLV_LIST_STEP(list)
        @test !LK.TLV_LIST_EMPTY(list) && LK.TLV_LIST_DATA(list) == 12
        LK.TLV_LIST_STEP(list)
        @test LK.TLV_LIST_EMPTY(list)
    end

    @testset "attributes" begin
        nla = zeros(UInt8, 20)
        @test LK.nla_put_string(nla, 0x0002, "TIPC") == 12
        @test nla[1:12] == UInt8[9, 0, 2, 0, 0x54, 0x49, 0x50, 0x43, 0, 0, 0, 0]
        @test LK.nla_ok(nla, 0, 20) && LK.nla_ok(nla, 0, 9)
        @test !LK.nla_ok(nla, 0, 8) && !LK.nla_ok(nla, 0, 3) && !LK.nla_ok(nla, 12, 8)
        @test LK.nla_next(nla, 0, 20) == (12, 8)
        @test LK.nla_get_u16(nla, 0) == 0x4954
    end

    @testset "the kernel's Netlink" begin
        st, out = _kernel_state()
        # nlctrl is always family 16 (GENL_ID_CTRL); the C program answers 16 and -1 here
        family = _exit_or(() -> LK.get_genl_family_id(st, "nlctrl"))
        if family isa LK.tipc_config_exit                       # a host that gives no Netlink socket
            @test String(take!(out)) == "error creating Netlink socket\n"
        else
            @test family == 16
            @test LK.get_genl_family_id(st, "nosuchfamily") == -1
            tipc = LK.get_genl_family_id(st, "TIPC")
            r = _exit_or() do
                LK.tipc_config_do_command_netlink(st, 0x0000, UInt8[], 0, st.tlv_area)
            end
            if tipc == -1                                       # a host without the TIPC module
                @test r == LK.tipc_config_exit(1)
                @test String(take!(out)) == "no Netlink service registered for TIPC\n"
            else
                @test r isa Int
            end
        end
    end

    @testset "the kernel's TIPC sockets" begin
        st, out = _kernel_state()
        node = _exit_or(() -> LK.tipc_config_own_node(st))
        argv = ["tipc-config", "-V"]
        if node isa LK.tipc_config_exit                         # a host without the TIPC module
            @test node.status == 1
            @test String(take!(out)) == "TIPC module not installed\n"
            r = _exit_or() do
                LK.tipc_config_do_command_tipc(st, 0x0000, UInt8[], 0, st.tlv_area)
            end
            @test r == LK.tipc_config_exit(1)
            @test String(take!(out)) == "TIPC module not installed\n"
            status = LK.tipc_config_main(argv, IOBuffer(), out, IOBuffer())
            @test (status, String(take!(out))) == (1, "TIPC module not installed\n")
        else
            @test node isa UInt32
            status = LK.tipc_config_main(argv, IOBuffer(), out, IOBuffer())
            @test (status, String(take!(out))) == (0, "TIPC configuration tool version \n")
        end
    end
end
