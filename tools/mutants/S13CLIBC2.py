# ORIGINAL: S13CLIBC2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CLIBC2.py — the mutation battery of packages/tipc/tipcutils/tipc-config.jl. Format:
# tools/mutate_drive.py's.
# NOT LISTED: the two exchanges with the kernel behind a loaded TIPC module (no test host has it), their messages for a
# broken reply.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
C = ["test/library/test_s13clibc2_tipc_config.jl"]
TARGETS = C
F = "packages/tipc/tipcutils/tipc-config.jl"


def m(id, old, new):
    return dict(id=id, file=F, targets=C, old=old, new=new)


MUTANTS = [
    m("TC-1 the padding of an item is not counted", "_tipc_align4(SIZEOF_TLV_DESC + datalen)", "SIZEOF_TLV_DESC + datalen"),
    m("TC-2 the type of an item is not in network order", "_tipc_u16!(mem, 2, hton(type))", "_tipc_u16!(mem, 2, type)"),
    m("TC-3 the type of a reply is not looked at", "ntoh(_tipc_u16(mem, tlv + 2)) == exp_type", "true"),
    m("TC-4 a list ends after its first item", "    list.tlv_space -= tlv_space\n", "    list.tlv_space = UInt32(0)\n"),
    m("TC-5 -v prints nothing", "    st.verbose && print(st.out, args...)\n", ""),
    m("TC-6 a question is always answered yes", "c != UInt8('\\n') && c != UInt8('Y') && c != UInt8('y')", "false"),
    m("TC-7 white space before the answer is the answer", "        _tipc_isspace(c) || break\n", "        break\n"),
    m("TC-8 a number that is too large wraps", "    over && return i, typemax(UInt32)\n", ""),
    m("TC-9 a minus sign is not looked at", "(neg ? -value : value)", "value"),
    m("TC-10 text behind the numbers is accepted", "return i > ncodeunits(str) ? values : nothing", "return values"),
    m("TC-11 a cluster above 4095 is accepted", "fits(c, Int32(4095)) && ", ""),
    m("TC-12 the text of the node is always empty", '    return string(" for node ", tipc_config_addr2str(st.dest))\n', '    return ""\n'),
    m("TC-13 the error code is not cut off the message", "            c += 1\n        end\n        tipc_config_fatal(", "        end\n        tipc_config_fatal("),
    m("TC-14 every command goes to the own node", "rep_len = if st.dest == tipc_config_own_node(st)", "rep_len = if true"),
    m("TC-15 the new address is not the destination", "    st.dest = new_addr\n", ""),
    m("TC-16 a name pattern matches nothing", "str === nothing || occursin(str, name)", "str === nothing"),
    m("TC-17 the multicast link is changed too", '    linkName == "multicast-link" && return nothing\n', ""),
    m("TC-18 a type without bounds asks for instance 0 only", "            upbound = ~UInt32(0)\n", ""),
    m("TC-19 a bearer's scope is the own node", "sc = st.dest & 0xfffff000", "sc = st.dest"),
    m("TC-20 one more option is accepted", "const TIPC_CONFIG_MAX_COMMANDS = 8", "const TIPC_CONFIG_MAX_COMMANDS = 9"),
    m("TC-21 the first of several names is taken", "        if length(some) > 1\n", "        if false\n"),
    m("TC-22 an argument is accepted where there is none", "        option.has_arg != 0 && return option.val, _tipc_tail(text, equals)\n", "        return option.val, _tipc_tail(text, equals)\n"),
    m("TC-23 the next element is no argument", "            g.optind += 1\n            return option.val, g.argv[g.optind - 1]\n", "            return option.val, g.argv[g.optind]\n"),
    m("TC-24 the words behind -- are passed over", "    append!(g.nonopts, view(argv, (g.optind):length(argv)))\n", ""),
    m("TC-25 POSIXLY_CORRECT is not looked at", '        haskey(ENV, "POSIXLY_CORRECT") && return -1, nothing    # the first one ends the options\n', ""),
    m("TC-26 the family's number is its name", "== CTRL_ATTR_FAMILY_ID", "== CTRL_ATTR_FAMILY_NAME"),
    m("TC-27 a Netlink error message is an answer", "    _tipc_u16(reply_msg, 4) == NLMSG_ERROR && return -1\n", ""),
    m("TC-28 the attribute's NUL is not counted", "    attrlen = ncodeunits(str) + 1\n", "    attrlen = ncodeunits(str)\n"),
]
