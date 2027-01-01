#!/usr/bin/env python3
"""Every stream a function gets must be released on every return path (pl-file.c getStream/releaseStream).

A getStream that is never released leaves the stream's mutex held: another thread then waits for ever. This walks
every function of src/ and packages/, follows the paths through `if`, `&&`, `||`, `?:`, loops and `try`, and reports
each path that returns while a stream is still held. A function listed in WRAPPERS hands the held stream to its
caller (and its name then counts as a get); EXCEPTIONS are the places where the C keeps the stream, each with the C
line. An exception that no longer reports anything fails too.

    python3 tools/check_stream_release.py            check the repository (exit 1 on a finding)
    python3 tools/check_stream_release.py --selftest plant unpaired gets and check that each is reported
"""

import os
import re
import sys

# the calls that give a locked stream
WRAPPERS = (
    "getStream", "tryGetStream", "getInputStream", "getOutputStream", "get_stream_handle",
    "term_stream_handle", "PL_get_stream", "PL_get_stream_handle", "PL_get_stream_from_blob",
    "PL_acquire_stream", "PL_current_input", "PL_current_output",
    "getTextOutputStream", "getBinaryOutputStream", "getTextInputStream", "getBinaryInputStream",
    "getStreamWithPosition", "getRepositionableStream", "name_to_stream", "prop_get_stream",
    # packages: the stream and its context, both for the caller (cgi_stream.c:224, websocket.c:191, ssl4pl.c:4317)
    "get_cgi_stream", "get_ws_stream", "get_ssl_stream",
)
# the calls that release it (`do_close` closes it: S__close removes the locks)
RELEASERS = (
    "releaseStream", "releaseStreamErr", "streamStatus", "PL_release_stream",
    "PL_release_stream_noerror", "Sunlock", "do_close", "closeStream",
    "silent_release_stream",        # packages/http/cgi_stream.jl, as cgi_stream.c
    "PlStream_release",             # packages/cpp/SWI-cpp2.jl: `~PlStream`
)
# (file, function) -> (findings expected, why the C keeps the stream there). The count keeps a new path from
# hiding behind an old row.
EXCEPTIONS = {
    # the C hands the stream on, or closes it later
    ("src/pl-fli.jl", "PL_open_resource"): (1, "pl-fli.c:5408 keeps the stream it returns"),
    ("src/pl-qlf.jl", "pl_open_wic2_va"): (1, "pl-qlf.c:4342 the state keeps the stream"),
    ("src/pl-zip.jl", "pl_zip_open_stream3_va"): (2, "pl-zip.c:623, :629 the zipper keeps the stream"),
    ("src/os/pl-file.jl", "setupOutputRedirect"): (1, "pl-file.c:1746 closeOutputRedirect releases it"),
    ("src/os/pl-file.jl", "getIOStreams"): (4, "pl-file.c:6140 the caller releases (set_system_IO, error == out once)"),
    ("src/os/pl-files.jl", "call_iri_hook"): (1, "pl-file.c:4063 iri_hook open hands the stream on"),
    ("packages/clib/process.jl", "get_stream"): (4, "process.c:504-522 the process keeps the stream"),
    ("packages/clib/unix.jl", "get_stream_no"): (1, "unix.c:239 the caller releases (unix.c:267, :269)"),
    # a return path on which the C has no release either
    ("packages/clib/streaminfo.jl", "pl_stream_info2_va"): (2, "streaminfo.c:123-124 `rc && PL_release_stream`"),
    ("src/os/pl-file.jl", "pl_seen"): (1, "pl-file.c:4537 SIO_NOFEOF returns"),
    ("src/os/pl-file.jl", "pl_told0_va"): (1, "pl-file.c:4638 returns"),
    ("src/os/pl-file.jl", "tab"): (1, "pl-file.c:3868 returns after the expression fails"),
    ("src/os/pl-file.jl", "get_byte2"): (1, "pl-file.c:3641 returns after the type error"),
    ("src/os/pl-file.jl", "get_nonblank"): (1, "pl-file.c:3535 TRY returns"),
    ("src/os/pl-file.jl", "copy_stream_data"): (2, "pl-file.c:6317 returns on a bad length"),
    ("src/os/pl-file.jl", "pl_set_stream2_va"): (2, "pl-file.c set_stream releases only `if lock`"),
    ("src/os/pl-file.jl", "pl_set_stream_position2_va"): (1, "pl-file.c:5638 returns after the seek fails"),
    ("src/pl-write.jl", "put_token"): (3, "pl-write.c:3236 returns"),
    ("src/pl-write.jl", "put_quoted_codes"): (4, "pl-write.c:3296-3303 returns"),
    # packages: the object made from the stream keeps it, also when a later option is refused
    ("packages/archive/archive4pl.jl", "pl_archive_open_stream4_va"): (5, "archive4pl.c:775 ar->data keeps the stream"),
    ("packages/semweb/turtle.jl", "pl_create_turtle_parser3_va"): (13, "turtle.c:3153-3232 the parser keeps the stream"),
    # packages: a return path on which the C has no release either
    ("packages/cpp/test_ffi.jl", "pl_w_atom_ffi2_va"): (2, "test_ffi.c:145, :151 return"),
    ("packages/cpp/test_ffi.jl", "pl_atom_ffi2_va"): (2, "test_ffi.c:162, :168 return"),
    ("packages/http/cgi_stream.jl", "pl_cgi_open4_va"): (1, "cgi_stream.c:781 returns"),
    ("packages/http/websocket.jl", "pl_ws_start_message3_va"): (1, "websocket.c:729 ws_send/1 releases it"),
    ("packages/http/websocket.jl", "pl_ws_read_header3_va"): (1, "websocket.c:863 `PL_unify_atom && PL_release_stream`"),
    ("packages/http/multipart.jl", "pl_multipart_open3_va"): (2, "multipart.c:332, :334 return"),
    ("packages/http/multipart.jl", "pl_multipart_open_next1_va"): (3, "multipart.c:358, :361, :363 return"),
    ("packages/http/stream_range.jl", "pl_stream_range_open3_va"): (1, "stream_range.c:275 returns"),
    ("packages/json/json.jl", "pl_json_read_number3_va"): (1, "json.c:122 returns"),
    ("packages/pcre/pcre4pl.jl", "re_portray_"): (2, "pcre4pl.c:1372 PL_get_stream, then PL_acquire_stream"),
    ("packages/pcre/pcre4pl.jl", "re_portray_match_options_"): (2, "pcre4pl.c:1514 PL_get_stream, then PL_acquire_stream"),
    ("packages/semweb/ntriples.jl", "read_ntuple"): (1, "ntriples.c:824 returns"),
    ("packages/semweb/rdf_db_save.jl", "rdf_save_db"): (5, "rdf_db.c:5534-5546 has no release"),
    ("packages/sgml/sgml2pl.jl", "pl_sgml_parse2_va"): (1, "sgml2pl.c:2254 a second source(S) takes the place of the first"),
    ("packages/xpce/swipl/interface.jl", "XPCE_OUTPUT"): (1, "interface.c:3468 the stream is the result, the callers release it"),
    ("packages/xpce/swipl/interface.jl", "pl_pce_dispatch_event"): (1, "interface.c:3381-3385 has no release"),
    ("packages/yaml/yaml4pl.jl", "pl_yaml_parse_stream2_va"): (1, "yaml4pl.c:732 `rc && PL_release_stream`"),
    ("packages/zlib/zlib4pl.jl", "pl_zopen3_va"): (1, "zlib4pl.c:467 returns"),
}

ACQUIRE = re.compile(r"(?<![\w.])(%s)\(" % "|".join(WRAPPERS))
RELEASE = re.compile(r"(?<![\w.])(%s)\(" % "|".join(RELEASERS))


def strip_source(src):
    """Comments removed, string contents emptied, line breaks kept."""
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith("#=", i):
            j = src.find("=#", i + 2)
            j = n if j < 0 else j + 2
            out.append("\n" * src.count("\n", i, j))
            i = j
        elif c == "#":
            j = src.find("\n", i)
            i = n if j < 0 else j
        elif c == '"':
            q = '"""' if src.startswith('"""', i) else '"'
            j = i + len(q)
            while j < n and not src.startswith(q, j):
                j += 2 if src[j] == "\\" else 1
            out.append('""' + "\n" * src.count("\n", i, j))
            i = j + len(q)
        elif c == "'" and (m := re.compile(r"'(\\.[^']*|[^\\'])'").match(src, i)) and (
            i == 0 or not (src[i - 1].isalnum() or src[i - 1] in "_)]}")
        ):
            out.append("' '")
            i = m.end()
        else:
            out.append(c)
            i += 1
    return "".join(out)


def statements(src):
    """Logical statements `(line, text)`: joined while brackets are open or an operator ends the line."""
    buf, depth, start = "", 0, 0
    for no, line in enumerate(strip_source(src).split("\n"), 1):
        for ch in line + "\n":
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
            if ch in ";\n" and depth <= 0:
                t = buf.strip()
                if ch == "\n" and re.search(r"(&&|\|\||[=+\-*?:,|&])$", t):
                    buf += " "
                    continue
                if t:
                    yield start, t
                buf = ""
            else:
                if not buf.strip():
                    start = no
                buf += " " if ch == "\n" else ch


OPENERS = re.compile(r"^(?:(?:Base\.)?@lock\s+[\w.\[\]]+\s+|(?:\w+\.)?@[\w.]+\s+(?::?\w+\s+)?)*(function|macro|if|for|while|try|let|begin|quote|struct|mutable struct|module)\b")


def parse(stmts):
    """The statements as a tree: ('s', line, text) or (kind, line, [[header, body], ...])."""
    root = []
    stack = [("root", 0, [["", root]])]
    for no, t in stmts:
        body = stack[-1][2][-1][1]
        m = OPENERS.match(t)
        t = re.sub(r"^return\s+(?=(?:@[\w.]+\s+)?(?:if|let|try|function)\b)", "v = ", t)
        assigned = None if m else re.match(
            r"^(?:|.*?[^=<>!]=\s*|.*?(?:&&|\|\||->)\s*)(?:return\s+|(?<==)\s*)?(?:(?:\w+\.)?@[\w.]+\s+(?:\w+\s+)*?)?(?<![\w.:])(if|let|try|function(?=\s*\())\b(?!.*\bend$)(.*)$",
            t, re.S)
        blocked = re.search(r"(?<![\w.:])(begin|quote)$", t)
        if t == "end":
            if len(stack) == 1:
                raise ValueError("line %d: `end` with no block" % no)
            stack.pop()
        elif re.match(r"^(elseif|else|catch|finally)\b", t):
            k, rest = re.match(r"^(\w+)\s*(.*)$", t).groups()
            stack[-1][2].append([k + " " + rest, []])
        elif m or assigned or blocked:
            found = m or assigned or blocked
            k = found.group(1)
            head = t[m.end():].strip() if m else (assigned.group(2).strip() if assigned else "")
            node = (k, no, [[head, []]])
            short = None if m else SHORT.match(t)
            body.append(("function", no, [[short.group(1), [node]]]) if short else node)
            stack.append(node)
            if blocked and k not in ("begin", "quote"):   # `if c && begin`: the block in the head ends first
                inner = ("begin", no, [["", []]])
                node[2][-1][1].append(inner)
                stack.append(inner)
        elif re.search(r"(?<![\w.])do(\s+[\w, ()]*)?$", t):
            body.append(("s", no, t))
            node = ("do", no, [["", []]])
            body.append(node)
            stack.append(node)
        else:
            body.append(("s", no, t))
    return root


def split_top(expr, op):
    """`expr` cut at the operator `op` outside brackets."""
    parts, depth, last, i = [], 0, 0, 0
    while i < len(expr):
        if expr[i] in "([{":
            depth += 1
        elif expr[i] in ")]}":
            depth -= 1
        elif depth == 0 and expr.startswith(op, i):
            parts.append(expr[last:i])
            i += len(op)
            last = i
            continue
        i += 1
    parts.append(expr[last:])
    return [p.strip() for p in parts]


def call_args(expr, open_at):
    """The text between the bracket at `open_at` and its partner, and the index after the partner."""
    depth = 0
    for i in range(open_at, len(expr)):
        if expr[i] in "([{":
            depth += 1
        elif expr[i] in ")]}":
            depth -= 1
            if depth == 0:
                return expr[open_at + 1:i], i + 1
    return expr[open_at + 1:], len(expr)


def drop(state, names):
    """`state` without the streams `names`, each by itself or through a second name (`release = in`)."""
    names = set(names)
    while more := {y for x, y in (a for a in state if isinstance(a, tuple)) if x in names} - names:
        names |= more
    return frozenset(v for v in state if (v[1] if isinstance(v, tuple) else v) not in names)


def outer_parens(e):
    return e.startswith("(") and call_args(e, 0)[1] == len(e)


class Walk:
    def __init__(self, name):
        self.name = name
        self.findings = {}
        self.exits = [[]]       # the returns pending under each enclosing `finally`
        self.loops = []

    def report(self, line, msg):
        self.findings[(line, msg)] = None

    def leaf(self, e, states, line, target):
        """A call or other expression with no control operator: releases, then gets."""
        released = set()
        while m := RELEASE.search(e):
            args, end = call_args(e, m.end() - 1)
            if not ACQUIRE.search(args):
                released |= {a.split("::")[0].strip() for a in split_top(args, ",")}
            e = e[:m.start()] + "released" + e[end:]        # an inline get is consumed here
        states = {drop(s, released) for s in states}
        for m in ACQUIRE.finditer(e):
            args, _ = call_args(e, m.end() - 1)
            if "SH_UNLOCKED" in args:
                continue
            v = target or "the result of " + m.group(1)
            if any(v in s for s in states):
                self.report(line, "%s is got again while held" % v)
            states = {s | {v} for s in states}
        return states

    def ret(self, value, states, line):
        value = value.split("::")[0].strip()
        for s in states:
            held = {v for v in s if isinstance(v, str)}
            if self.name in WRAPPERS:
                held = set()                                # the caller gets the stream
            for v in sorted(held):
                self.exits[-1].append((line, v, value == v))

    def cond(self, e, states, line, target=None):
        """The states where `e` is true and where it is false."""
        e = e.strip()
        if not states:
            return set(), set()
        if m := re.match(r"^return\b(.*)$", e, re.S):
            value = m.group(1).strip()
            if value:
                t, f = self.cond(value, states, line, "<returned>")
                states = t | f
            self.ret(value, states, line)
            return set(), set()
        if re.match(r"^(throw|error|rethrow)\(", e):
            return set(), set()
        if e in ("break", "continue"):
            if self.loops:
                self.loops[-1] |= states
            return set(), set()
        if m := re.match(r"^(?:local\s+|global\s+)?([A-Za-z_]\w*)(?:::[\w{}, ]+?)?\s*=(?![=>])\s*(.*)$", e, re.S):
            name, value = m.group(1), m.group(2).split("::")[0].strip()
            states = {frozenset(a for a in s if not (isinstance(a, tuple) and a[0] == name)) for s in states}
            if value != name and re.fullmatch(r"[A-Za-z_]\w*", value):     # a second name of the stream
                known = lambda s: value in s or any(isinstance(a, tuple) and a[0] == value for a in s)
                states = {s | {(name, value)} if known(s) else s for s in states}
                return states, states
            t, f = self.cond(m.group(2), states, line, name)
            return t | f, t | f
        if m := re.match(r"^([A-Za-z_]\w*)\s*,\s*[A-Za-z_]\w*\s*=\s*([A-Za-z_]\w*)$", e):
            name, value = m.groups()                    # `s, ctx = found`: the first is the stream
            states = {s | {(name, value)} if value in s else s for s in states}
            return states, states
        parts = split_top(e, " ? ")
        if len(parts) > 1:
            head, rest = e.split(" ? ", 1)
            arms = split_top(rest, " : ")
            if len(arms) >= 2:
                t, f = self.cond(head, states, line)
                a = self.cond(arms[0], t, line, target)
                b = self.cond(" : ".join(arms[1:]), f, line, target)
                return a[0] | b[0], a[1] | b[1]
        for op in ("||", "&&"):
            parts = split_top(e, op)
            if len(parts) > 1:
                t, f = self.cond(parts[0], states, line, target)
                for p in parts[1:]:
                    if op == "||":
                        t2, f = self.cond(p, f, line, target)
                        t |= t2
                    else:
                        t, f2 = self.cond(p, t, line, target)
                        f |= f2
                return t, f
        if e.startswith("!") and outer_parens(e[1:]):
            t, f = self.cond(e[1:], states, line, target)
            return f, t
        if outer_parens(e):
            return self.cond(e[1:-1], states, line, target)
        if m := re.match(r"^(.*?)\s*(===|!==)\s*nothing$", e, re.S):
            inner = m.group(1).strip()
            if re.fullmatch(r"[A-Za-z_]\w*", inner):
                gone = {drop(s, {inner}) for s in states}
                after = states
            else:
                after_t, after_f = self.cond(inner, states, line, "<tested>")
                after = after_t | after_f
                gone = {s - {"<tested>"} - {x for x in s if isinstance(x, str) and x.startswith("the result of ")} for x_ in [0] for s in after}
            return (gone, after) if m.group(2) == "===" else (after, gone)
        states = self.leaf(e, states, line, target)
        return states, states

    def block(self, body, states):
        for node in body:
            if not states:
                break
            kind, line = node[0], node[1]
            if kind == "s":
                t, f = self.cond(node[2], states, line)
                states = t | f
            else:
                states = getattr(self, "do_" + kind.replace(" ", "_"), self.plain)(node, states)
        return states

    def plain(self, node, states):
        for _, body in node[2]:
            states = self.block(body, states)
        return states

    def do_function(self, node, states):
        return states               # a nested definition is walked on its own

    def do_if(self, node, states):
        out, rest, has_else = set(), states, False
        for head, body in node[2]:
            if head.startswith("else "):
                has_else = True
                out |= self.block(body, rest)
            else:
                t, rest = self.cond(head.removeprefix("elseif "), rest, node[1])
                out |= self.block(body, t)
        return out if has_else else out | rest

    def do_while(self, node, states, header=True):
        head, body = node[2][0]
        self.loops.append(set())
        seen, leave = states, set()
        for _ in range(3):
            if header and head != "true":
                t, f = self.cond(head, seen, node[1])
                leave |= f
            else:
                t = seen
                leave |= set() if head == "true" else seen
            seen = seen | self.block(body, t)
        return leave | self.loops.pop()

    def do_for(self, node, states):
        return self.do_while(node, states, header=False)

    def do_try(self, node, states):
        final = next((b for h, b in node[2] if h.startswith("finally")), None)
        self.exits.append([])
        out = self.block(node[2][0][1], states)
        for head, body in node[2][1:]:
            if head.startswith("catch"):
                out |= self.block(body, states | out)
        pending = self.exits.pop()
        if final is None:
            self.exits[-1] += pending
        else:
            for line, v, returned in pending:
                left = self.block(final, {frozenset([v])})
                if any(v in s for s in left):
                    self.exits[-1].append((line, v, returned))
            out = self.block(final, out)
        return out

    def run(self, body, line):
        states = self.block(body, {frozenset()})
        self.ret("", states, line)
        for ln, v, returned in self.exits[0]:
            how = "is returned to the caller" if returned else "is still held"
            self.report(ln, "%s %s" % (v, how))
        return sorted(self.findings)


SHORT = re.compile(r"^(?:(?:Base\.)?@[\w.]+\s+(?::\w+\s+)?)*([\w.!]+)(?:\{[^}]*\})?\(", re.S)


def functions(tree):
    """`(name, line, body)` of every function, long and short form."""
    for node in tree:
        if node[0] == "s":
            t = node[2]
            if m := SHORT.match(t):
                _, end = call_args(t, m.end() - 1)
                rest = re.match(r"^(?:::[\w{}, ]+?)?(?:\s+where\s+(?:\{[^}]*\}|\w+))?\s*=(?![=>])\s*(.*)$", t[end:], re.S)
                if rest:
                    yield m.group(1), node[1], [("s", node[1], "return " + rest.group(1))]
        elif node[0] == "function":
            head, body = node[2][0]
            m = re.match(r"^([\w.!]+)", head)
            yield (m.group(1) if m else "?"), node[1], body
            yield from functions(body)
        else:
            for _, body in node[2]:
                yield from functions(body)


def check_source(path, src):
    out = []
    for name, line, body in functions(parse(statements(src))):
        for ln, msg in Walk(name).run(body, line):
            out.append((path, name, ln, msg))
    return out


def check(root):
    found = []
    for top in ("src", "packages"):
        for d, _, files in sorted(os.walk(os.path.join(root, top))):
            for f in sorted(files):
                if f.endswith(".jl"):
                    p = os.path.join(d, f)
                    with open(p, encoding="utf-8") as fh:
                        found += check_source(os.path.relpath(p, root), fh.read())
    return found


PLANTED = {
    "no release": "function f(ld, a)\n    s = getStream(a)\n    s === nothing && return false\n    return true\nend\n",
    "early return": "function f(ld, a)\n    s = getInputStream(ld, a, S_TEXT)\n    s === nothing && return FFALSE\n"
                    "    if a\n        return FFALSE\n    end\n    releaseStream(s)\n    return FTRUE\nend\n",
    "conditional release": "function f(ld, a, rc)\n    s = getStream(a)\n    rc = rc && releaseStream(s)\n    return rc\nend\n",
    "second stream": "function f(ld, a, b)\n    i = getStream(a)\n    i === nothing && return false\n"
                     "    o = getStream(b)\n    o === nothing && return false\n    releaseStream(i)\n"
                     "    releaseStream(o)\n    return true\nend\n",
    "short form": "f(ld, t) = PL_get_stream(ld, t, SIO_INPUT)\n",
    "second name": "function f(ld, a)\n    r = nothing\n    s = getStream(a)\n    s === nothing && return false\n"
                   "    r = s\n    a == 0 && return false\n    releaseStream(r)\n    return true\nend\n",
    "pair": "function f(ld, a)\n    r = get_cgi_stream(ld, a)\n    r === nothing && return false\n    s, c = r\n"
            "    c == 0 && return false\n    releaseStream(s)\n    return true\nend\n",
    "unnamed": "function f(ld, a)\n    getStream(a)\n    return true\nend\n",
}
PAIRED = (
    "function f(ld, a, b)\n    i = getStream(a)\n    i === nothing && return false\n    o = getStream(b)\n"
    "    if o === nothing\n        releaseStream(i)\n        return false\n    end\n"
    "    ok = releaseStream(i)\n    return PL_release_stream(ld, o) && ok\nend\n"
    "function g(ld, a)\n    s = get_stream_handle(ld, a, SH_UNLOCKED)\n    t = a === nothing ? nothing : getStream(a)\n"
    "    try\n        return s === nothing\n    finally\n        t === nothing || releaseStream(t)\n    end\nend\n"
    "function h(ld, a)\n    in_ = nothing\n    r = nothing\n    if a\n        s = getStream(a)\n"
    "        s === nothing && return false\n        in_ = s\n        r = s\n    end\n"
    "    in_ === nothing && return true\n    r === nothing || releaseStream(r)\n    return true\nend\n"
    "function k(ld, a)\n    r = get_cgi_stream(ld, a)\n    r === nothing && return false\n    s, c = r\n"
    "    releaseStream(s)\n    return c\nend\n"
    "function m(ld, a)\n    s = getStream(a)\n    @DEBUG NAME_x if a\n        a = false\n    end\n"
    "    releaseStream(s)\n    return a\nend\n"
    "function n(ld, a)\n    s = getStream(a)\n    if a && begin\n        a\n    end\n        a = false\n    end\n"
    "    releaseStream(s)\n    return a\nend\n"
    "function o(ld, a)\n    s = getStream(a)\n    f = x -> if x\n        a\n    end\n"
    "    v = GC.@preserve a x try\n        a\n    finally\n        a = false\n    end\n"
    "    Base.@inbounds for i in a\n        a = i\n    end\n    releaseStream(s)\n    return a\nend\n"
)


def selftest():
    bad = 0
    for what, src in PLANTED.items():
        if not check_source("planted.jl", src):
            print("selftest: NOT reported:", what)
            bad += 1
    for f in check_source("paired.jl", PAIRED):
        print("selftest: paired code reported:", f)
        bad += 1
    print("selftest: %d planted, %d wrong" % (len(PLANTED), bad))
    return 1 if bad else 0


def main():
    if "--selftest" in sys.argv[1:]:
        return selftest()
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    found = check(root)
    counts = {}
    for path, name, line, msg in found:
        counts[(path, name)] = counts.get((path, name), 0) + 1
    n = 0
    for path, name, line, msg in found:
        want = EXCEPTIONS.get((path, name), (0, ""))[0]
        if counts[(path, name)] != want:
            print("%s:%d: %s: %s" % (path, line, name, msg))
            n += 1
    for key, (want, _) in sorted(EXCEPTIONS.items()):
        if counts.get(key, 0) != want:
            print("%s: %s: the exception expects %d findings, got %d" % (key[0], key[1], want, counts.get(key, 0)))
            n += 1
    used = len(EXCEPTIONS)
    print("stream release check: %d findings, %d exceptions" % (n, used))
    return 1 if n else 0


if __name__ == "__main__":
    sys.exit(main())
