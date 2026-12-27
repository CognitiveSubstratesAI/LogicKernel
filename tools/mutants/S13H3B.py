# ORIGINAL: the mutant list S13H3B left open: the predicates, properties, hook and byte counts of
# packages/http/cgi_stream.jl; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the row of test_s13h3_swipl.pl expected to kill it.
T = "test/library/test_s13h3_swipl.jl"
TARGETS = [T]
F = "packages/http/cgi_stream.jl"


def m(n, what, old, new):
    return dict(id="S13H3B-%d %s" % (n, what), file=F, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m(1, "the buffer grows once and stays too small (KILL t66)", "    while newsize < size\n", "    if newsize < size && ctx.dataallocated == 0\n"),
    m(2, "a stream that is no CGI stream fails (KILL t58, t59)", '    PL_type_error(ld, "cgi_stream", t)\n', ""),
    m(3, "every filtered or plain stream is a CGI stream (KILL t21)",
      "    rc = s.functions == Sfilterfunctions && ref !== nothing && ref[] isa cgi_context{T}\n", "    rc = true\n"),
    m(4, "a property without argument is unknown (KILL t65)",
      'return PL_type_error(ld, "cgi_property", prop)\n    name = na[1]\n    _PL_get_arg(ld, 1, prop, arg)\n    if _sym_is(name, :request)\n        r = ctx.request\n',
      'return PL_existence_error(ld, "cgi_property", prop)\n    name = na[1]\n    _PL_get_arg(ld, 1, prop, arg)\n    if _sym_is(name, :request)\n        r = ctx.request\n'),
    m(5, "the header property gives the request (KILL t15, t62)", "        r = ctx.header\n", "        r = ctx.request\n"),
    m(6, "a new stream keeps the connection (KILL t62)", "conn === nothing ? mk_sym(T, :close) : conn)", "conn === nothing ? mk_sym(T, :none) : conn)"),
    m(7, "the length counts the header (KILL t15, t62)",
      "        return PL_unify_int64(ld, arg, Int64(ctx.datasize - ctx.data_offset))\n", "        return PL_unify_int64(ld, arg, Int64(ctx.datasize))\n"),
    m(8, "the header codes run into the data (KILL t15)", "        len = ctx.data_offset > 0 ? ctx.data_offset : ctx.datasize ", "        len = ctx.datasize "),
    m(9, "a discarded stream is in the header state (KILL t67)", "            mk_sym(T, :discarded)\n", "            mk_sym(T, :header)\n"),
    m(10, "an unknown property fails (KILL t23)",
      '        return PL_unify_atom(ld, arg, state)\n    end\n    return PL_existence_error(ld, "cgi_property", prop)\n',
      "        return PL_unify_atom(ld, arg, state)\n    end\n    return false\n"),
    m(11, "a connection that is no atom fails (KILL t64)", '    new === nothing && return PL_type_error(ld, "atom", t)\n    old = ctx.connection\n',
      "    new === nothing && return false\n    old = ctx.connection\n"),
    m(12, "the connection is not kept (KILL t63)", "        ctx.connection = new\n", ""),
    m(13, "a discarded stream still sends (KILL t24, t67)",
      "    ctx.state = CGI_DISCARDED\n    out = ", "    out = "),
    m(14, "a hook that fails counts as done (KILL t25)",
      "            PL_close_foreign_frame(ld, fid)\n            return false\n        end\n        PL_close_query(ld, qid)\n",
      "            PL_close_foreign_frame(ld, fid)\n            return true\n        end\n        PL_close_query(ld, qid)\n"),
    m(15, "the bytes sent count the header (KILL t69)", "            gd.http_cgi_bytes_sent += ctx.datasize - ctx.data_offset\n", "            gd.http_cgi_bytes_sent += ctx.datasize\n"),
    m(16, "a reply to HEAD has a body (KILL t17)", "    if !_sym_is(ctx.method, :head)\n", "    if true\n"),
    m(17, "the method of the request is not read (KILL t17)", "            a === nothing || return a\n", ""),
    m(18, "a hook that is not callable is taken (KILL t26)", '        PL_type_error(ld, "callable", closure)\n        return FFALSE\n', ""),
    m(19, "an input stream is taken (KILL t60)", '        PL_permission_error(ld, "stream", "write", org)\n        return FFALSE\n', ""),
    m(20, "the request is not kept (KILL t19)", "    ctx.request = request\n", ""),
]
