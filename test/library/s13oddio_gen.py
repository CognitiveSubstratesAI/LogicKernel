# ORIGINAL: the writer of s13oddio_seqs_*.pl (fixed seed; run once, its output is in the tree):
#   python3 -I test/library/s13oddio_gen.py test/library
# Files 1, 2: sequences on streams; 3, 4: on the database; 5, 6, 7: text and number built-ins.
import random, sys, os

R = random.Random(20261230)

def q(s):
    out = []
    for c in s:
        o = ord(c)
        if c == "'":
            out.append("\\'")
        elif c == "\\":
            out.append("\\\\")
        elif 32 <= o < 127:
            out.append(c)
        else:
            out.append("\\x%x\\" % o)
    return "'" + "".join(out) + "'"

def s(t):
    return '"' + q(t)[1:-1].replace("\\'", "'").replace('"', '\\"') + '"'

def lst(xs):
    return "[" + ",".join(map(str, xs)) + "]"

def pick(xs):
    return R.choice(xs)

ENC = ["octet", "ascii", "iso_latin_1", "utf8", "unicode_le", "unicode_be", "utf16", "wchar_t", "text", "bad_enc"]
BYTES = [[], [104, 105, 10], [195, 169, 120], [195], [255, 254, 97, 0], [254, 255, 0, 97], [239, 187, 191, 97, 10],
         [226, 130], [226, 130, 172, 10], [240, 159, 152, 128, 33], [192, 128, 65], [237, 160, 128, 65], [0, 97, 0, 98],
         [97, 0, 98], [13, 10, 98, 13], [128, 191, 65], [244, 144, 128, 128], [216, 0, 0, 97], [61, 216, 0, 222],
         [255, 255, 255, 255, 65], [0, 0, 216, 0]]
TEXTS = ["a. b(X,Y). c.\n", "foo(\"bar\", 'Baz', 0'x, 12.5e3). rest.", "'unterminated", "a :- b, c.\n\n% note\nd.",
         "x y z.", "f(A,B,A).\n", "[1,2|T].\n", "line one\nline two\r\nlast", "{a}. /* open", "p('\\x41\\').\n",
         "1'000. 0x1F. -7.", "end_of_file. after."]

def bytes_of():
    r = R.random()
    if r < 0.45:
        return list(pick(TEXTS).encode("utf-8"))
    if r < 0.9:
        return list(pick(BYTES))
    return list(pick(BYTES)) + list(pick(BYTES)) + list(pick(TEXTS).encode("utf-8"))

def open_opts(mode, i):
    o = []
    if R.random() < 0.3:
        o.append("type(%s)" % pick(["text", "binary", "binary", "text", "foo"]))
    if R.random() < 0.5:
        o.append("encoding(%s)" % pick(ENC))
    if R.random() < 0.2:
        o.append("bom(%s)" % pick(["true", "false", "maybe"]))
    if R.random() < 0.15:
        o.append("buffer(%s)" % pick(["full", "line", "false", "none"]))
    if R.random() < 0.1:
        o.append("buffer_size(%s)" % pick([1, 2, 7, 4096, 0, -1]))
    if R.random() < 0.15 and mode == "read":
        o.append("eof_action(%s)" % pick(["eof_code", "error", "reset", "stop"]))
    if R.random() < 0.1:
        o.append("alias(a_%d)" % i)
    if R.random() < 0.08:
        o.append("lock(%s)" % pick(["none", "read", "write", "shared", "exclusive", "x"]))
    if R.random() < 0.08 and mode != "read":
        o.append("create(%s)" % pick(["[read,write]", "[default]", "[read]", "[all]", "[x]"]))
    if R.random() < 0.08:
        o.append("reposition(%s)" % pick(["true", "false"]))
    return lst(o)

def set_prop(S, i):
    p = pick(["alias(a_%d)" % i, "alias(b_%d)" % i, "buffer(full)", "buffer(line)", "buffer(false)", "buffer_size(3)",
              "buffer_size(0)", "eof_action(reset)", "eof_action(error)", "eof_action(eof_code)", "type(binary)",
              "type(text)", "close_on_abort(false)", "record_position(true)", "record_position(false)",
              "line_position(5)", "encoding(%s)" % pick(ENC), "encoding(%s)" % pick(ENC), "timeout(1)",
              "timeout(infinite)", "representation_errors(prolog)", "representation_errors(xml)",
              "representation_errors(error)", "representation_errors(unicode)", "write_errors(ignore)",
              "newline_mode(dos)", "newline_mode(posix)", "newline_mode(detect)", "file_name('other')",
              "tty(true)", "tty(false)", "encoding(bad)", "nosuch(1)", "foo", "_", "alias(user_error)",
              "locale(default)", "close_on_exec(true)"])
    return "set_stream(%s, %s)" % (S, p)

def common_ops(S, i):
    return pick([
        lambda: "line_count(%s, _)" % S, lambda: "line_position(%s, _)" % S,
        lambda: "character_count(%s, _)" % S, lambda: "byte_count(%s, _)" % S,
        lambda: set_prop(S, i), lambda: set_prop(S, i),
        lambda: "stream_property(%s, position(_))" % S,
        lambda: "stream_property(%s, %s)" % (S, pick(["mode(_)", "encoding(_)", "bom(_)", "type(_)", "end_of_stream(_)", "alias(_)", "reposition(_)", "newline(_)"])),
        lambda: "(stream_property(%s, position(P%d)), set_stream_position(%s, P%d))" % (S, i, S, i),
        lambda: "seek(%s, %d, %s, _)" % (S, pick([0, 1, 2, 5, 100, -1, -3]), pick(["bof", "current", "eof", "foo"])),
    ])()

def read_op(S, i, n):
    f = pick(["get_char", "get_code", "get_byte", "peek_char", "peek_code", "peek_byte"])
    return pick([
        "%s(%s, _)" % (f, S), "%s(%s, _)" % (f, S), "%s(%s, _)" % (f, S),
        "%s(%s, %s)" % (f, S, pick(["a", "0'a", "-1", "end_of_file", "97", "f(x)", "\"a\""])),
        "read_pending_codes(%s, _, _)" % S, "read_pending_chars(%s, _, _)" % S,
        "read_term(%s, _, [%s])" % (S, pick(["", "syntax_errors(fail)", "syntax_errors(quiet)", "variable_names(_)",
                                               "singletons(_), term_position(_)", "end_of_file(done)", "backquoted_string(true)"])),
        "read_term(%s, _, [%s])" % (S, pick(["", "subterm_positions(_)", "character_escapes(false)", "double_quotes(atom)"])),
        "read_string(%s, %s, _)" % (S, pick(["_", "0", "1", "3", "100"])),
        "read_string(%s, \"\\n\", \"\\r\", _, _)" % S,
        "read_line_to_codes(%s, _)" % S, "read_line_to_string(%s, _)" % S,
        "at_end_of_stream(%s)" % S, "skip(%s, %d)" % (S, pick([10, 46, 98, -1])),
        "peek_string(%s, %s, _)" % (S, pick(["0", "2", "50"])),
        "read_stream_to_codes(%s, _)" % S,
        "with_output_to(string(C%d), (current_output(O%d), copy_stream_data(%s, O%d)))" % (n, n, S, n),
        "with_output_to(string(D%d), (current_output(Q%d), copy_stream_data(%s, Q%d, %d)))" % (n, n, S, n, pick([0, 1, 4, 99])),
    ])

def write_op(S):
    return pick([
        "put_char(%s, %s)" % (S, pick(["a", "' '", "'\\n'", "'\\xe9\\'", "'\\x4e2d\\'", "'\\x1f600\\'", "'\\x0\\'", "ab", "97", "_"])),
        "put_code(%s, %s)" % (S, pick(["97", "10", "13", "0", "233", "8364", "128512", "55296", "1114112", "-1", "a"])),
        "put_byte(%s, %s)" % (S, pick(["0", "10", "97", "195", "255", "256", "-1", "a"])),
        "nl(%s)" % S, "tab(%s, %s)" % (S, pick(["0", "3", "-1", "1+1", "a"])),
        "write(%s, %s)" % (S, pick(["hello", "'a b'", "f(x1,y1,x1)", "[1,2]", "\"str\\xe9\\\"", "'\\x2028\\'", "- (1)", "'$VAR'(27)"])),
        "writeq(%s, %s)" % (S, pick(["'a b'", "'\\x100\\'", "'A'", "f('$VAR'(1), 'x\\ny')", "{a,b}", "1.0e22"])),
        "print(%s, %s)" % (S, pick(["'a b'", "f(\"x\")"])),
        "format(%s, %s, %s)" % (S, q(pick(["~w~n", "~a~t~10|~a~n", "~t~a~8+~d~n", "~e ~4f ~g~n", "~t~d~6|~t~s~12+|~n",
                                            "~c~8|x~t~3+~n", "~p ~q", "~i~r", "~D~2D"])),
                                pick(["[abc,def]", "[a,42]", "[1.5,2,3]", "[7,\"hi\"]", "[97]", "[x,y]", "x"])),
        "flush_output(%s)" % S,
        "write_canonical(%s, f(A,B,A,'x y', \"s\", [a|B]))" % S,
    ])

def close_ops(S):
    return pick(["close(%s)" % S, "close(%s)" % S, "close(%s, [force(true)])" % S, "close(%s, [force(false)])" % S,
                 "close(%s, [bad])" % S, "close(%s, [force(x)])" % S])

def body(S, i, mode, n):
    ops = []
    wrong = 0.12
    for k in range(n):
        r = R.random()
        if r < 0.30:
            ops.append(common_ops(S, i))
        elif r < 0.36:
            ops.append(close_ops(S))
        else:
            rd = (mode == "read")
            if R.random() < wrong:
                rd = not rd
            ops.append(read_op(S, i, k) if rd else write_op(S))
    return ops

def seq_file(i):
    f, g = "f%d_1" % i, "f%d_2" % i
    mode = pick(["read", "read", "write", "append", "update"])
    ops = []
    if mode in ("read", "update", "append"):
        ops.append("mk(%s, %s)" % (f, lst(bytes_of())))
    ops.append("open(%s, %s, S, %s)" % (f, mode, open_opts(mode, i)))
    ops += body("S", i, "read" if mode == "read" else "write", R.randint(3, 8))
    if R.random() < 0.5:
        ops.append("close(S)")
    if R.random() < 0.2:
        ops += ["close(S)", body("S", i, "read", 1)[0]]
    if mode != "read" and R.random() < 0.6:
        ops += ["close(S, [force(true)])", "open(%s, read, T, %s)" % (f, open_opts("read", i + 100000))]
        ops += body("T", i, "read", R.randint(1, 4))
    return ops

def seq_memfile(i):
    ops = ["new_memory_file(M)"]
    if R.random() < 0.3:
        ops = ["atom_to_memory_file(%s, M)" % pick(["'abc\\ndef'", "'\\xe9\\\\x4e2d\\'", "''", "\"str\"", "[97,98]", "foo(x)"])]
    else:
        ops.append("open_memory_file(M, write, W%s)" % pick(["", "", ", [encoding(utf8)]", ", [encoding(octet)]", ", [encoding(unicode_le)]", ", [bom(true)]"]))
        ops = [o.replace("write, W)", "write, W)") for o in ops]
        ops += body("W", i, "write", R.randint(2, 5))
        if R.random() < 0.85:
            ops.append("close(W)")
    ops += [pick(["memory_file_to_atom(M, _)", "size_memory_file(M, _)", "size_memory_file(M, _, octet)",
                  "memory_file_to_string(M, _)", "memory_file_to_codes(M, _, utf8)", "memory_file_line_position(M, 2, 1, _)",
                  "utf8_position_memory_file(M, _, _)", "memory_file_substring(M, _, 2, _, _)",
                  "insert_memory_file(M, 1, \"XY\")", "delete_memory_file(M, 1, 2)", "delete_memory_file(M, 0, 100)",
                  "memory_file_to_atom(M, _, octet)"]) for _ in range(R.randint(1, 3))]
    ops.append("open_memory_file(M, %s, S, %s)" % (pick(["read", "read", "append", "update", "insert", "write"]),
               pick(["[]", "[]", "[encoding(utf8)]", "[encoding(octet)]", "[free_on_close(true)]", "[encoding(ascii)]"])))
    ops += body("S", i, "read", R.randint(2, 6))
    if R.random() < 0.7:
        ops += ["close(S, [force(true)])", pick(["memory_file_to_atom(M, _)", "size_memory_file(M, _)", "free_memory_file(M)"])]
    if R.random() < 0.3:
        ops += ["free_memory_file(M)", pick(["free_memory_file(M)", "memory_file_to_atom(M, _)", "open_memory_file(M, read, _)"])]
    return ops

def seq_pipe(i):
    ops = ["pipe(In, Out)"]
    if R.random() < 0.5:
        ops.append(set_prop(pick(["In", "Out"]), i))
    ops += body("Out", i, "write", R.randint(1, 4))
    ops.append("close(Out, [force(true)])")
    ops += body("In", i, "read", R.randint(2, 6))
    if R.random() < 0.4:
        ops += ["close(In)", pick(["close(In)", "get_char(In, _)", "close(Out)"])]
    return ops

def seq_string(i):
    r = R.random()
    if r < 0.55:
        t = pick(TEXTS + ["", "abc", "\xe9\u4e2d\U0001f600\nx", "a\x00b.", "\r\n\r\n"])
        ops = ["open_string(%s, S)" % pick([s(t), q(t), "[97,46,32,98,46]", "[a,'.']", "123"])]
        ops += body("S", i, "read", R.randint(3, 9))
    else:
        inner = body("S", i, "write", R.randint(2, 6))
        inner = [x for x in inner if not x.startswith("close(") and "user_error" not in x and "alias(" not in x and "P%d" % i not in x]
        g = "(" + ", ".join(["current_output(S)"] + ["catch(ignore(%s), error(F%d,_), (functor(F%d,N%d,_), write(S, c(N%d))))" % (x, k, k, k, k) for k, x in enumerate(inner)]) + ")"
        ops = [pick(["with_output_to(string(Str), %s)", "with_output_to(codes(Str), %s)",
                     "with_output_to(atom(Str), %s)", "with_output_to(chars(Str,T), %s)"]) % g,
               body("S", i, "read", 1)[0]]
    return ops

def seq_pair(i):
    f, g = "f%d_1" % i, "f%d_2" % i
    ops = ["mk(%s, %s)" % (f, lst(bytes_of())), "open(%s, read, Rd, %s)" % (f, open_opts("read", i)),
           "open(%s, write, Wr, %s)" % (g, open_opts("write", i + 100000))]
    ops.append(pick(["stream_pair(P, Rd, Wr)", "stream_pair(P, Rd, Wr)", "stream_pair(P, Wr, Rd)", "stream_pair(P, Rd, _)", "stream_pair(P, _, Wr)"]))
    for k in range(R.randint(3, 7)):
        r = R.random()
        if r < 0.35:
            ops.append(read_op("P", i, k))
        elif r < 0.65:
            ops.append(write_op("P"))
        elif r < 0.75:
            ops.append(common_ops("P", i))
        else:
            ops.append(pick(["close(P)", "close(Rd)", "close(Wr)", "stream_pair(P, X, Y)", "close(P, [force(true)])",
                             "is_stream(P)", "stream_property(P, _)", "stream_pair(P2, P, Wr)"]))
    return ops

def seq_std(i):
    f, g = "f%d_1" % i, "f%d_2" % i
    k = pick(["see", "tell", "setin", "setout", "error", "mix"])
    ops = ["mk(%s, %s)" % (f, lst(bytes_of()))]
    pool_see = ["see(%s)" % f, "see(%s)" % f, "seeing(_)", "get_char(_)", "get_code(_)", "peek_char(_)", "read(_)",
                "read_term(_, [])", "seen", "see(nofile_%d)" % i, "get0(_)", "current_input(_)", "at_end_of_stream",
                "see(user_input)", "see(user)", "skip(46)", "seeing(user_input)"]
    pool_tell = ["tell(%s)" % g, "tell(%s)" % g, "append(%s)" % g, "telling(_)", "write(w1)", "nl", "put_char(q)",
                 "told", "tell(user_output)", "current_output(_)", "format('~w-~w',[a,b])", "flush_output",
                 "tell(user)", "line_position(current_output, _)"]
    if k in ("see", "mix"):
        ops += [pool_see[0]] + [pick(pool_see) for _ in range(R.randint(2, 7))]
    if k in ("tell", "mix"):
        ops += [pool_tell[0]] + [pick(pool_tell) for _ in range(R.randint(2, 7))] + ["told"]
    if k == "setin":
        ops += ["open(%s, read, S, %s)" % (f, open_opts("read", i)), "set_input(S)"]
        ops += [pick(pool_see[3:] + ["read_term(current_input, _, [])", "close(S)", "stream_property(S, alias(_))", "current_input(S)", "set_input(S)"]) for _ in range(R.randint(2, 6))]
    if k == "setout":
        ops += ["open(%s, write, S, %s)" % (g, open_opts("write", i)), "set_output(S)"]
        ops += [pick(pool_tell[4:7] + ["current_output(S)", "close(S)", "set_output(S)", "write(x)", "nl", "flush_output"]) for _ in range(R.randint(2, 6))]
    if k == "error":
        ops += ["open(%s, write, W, %s)" % (g, open_opts("write", i)), "set_stream(W, alias(user_error))"]
        ops += [pick(["write(user_error, e1)", "format(user_error, '~a~n', [x])", "nl(user_error)", "stream_property(user_error, _)",
                      "line_position(user_error, _)", "character_count(user_error, _)", "close(user_error)",
                      "set_stream(user_error, encoding(utf8))", "put_char(user_error, '\\xe9\\')", "flush_output(user_error)",
                      "stream_property(W, alias(A))", "close(W)", "set_stream(W, alias(c_%d))" % i]) for _ in range(R.randint(2, 7))]
    return ops

def stream_seq(i):
    kinds = [(seq_file, 40), (seq_memfile, 18), (seq_pipe, 10), (seq_string, 14), (seq_pair, 8), (seq_std, 10)]
    tot = sum(w for _, w in kinds)
    r = R.random() * tot
    for f, w in kinds:
        r -= w
        if r < 0:
            return f(i)[:12]
    return seq_file(i)[:12]

# ---------------------------------------------------------------- the database

def db_seq(i):
    ma, mb, mc = "ma_%d" % i, "mb_%d" % i, "mc_%d" % i
    def mod():
        return pick([ma, ma, ma, mb, mc, "user"])
    def name():
        return pick(["p_%d" % i, "p_%d" % i, "q_%d" % i])
    def head():
        n = name()
        return pick(["%s(%s)" % (n, pick(["_", "1", "a", "X", "f(X,Y)", "\"s\"", "1.0", "[a]"])),
                     "%s(X)" % n, "%s(_,%s)" % (n, pick(["_", "b"])), n])
    def qual(t):
        r = R.random()
        if r < 0.85:
            return "%s:%s" % (mod(), t)
        if r < 0.9:
            return "%s:%s:%s" % (mod(), mod(), t)
        return t
    def clause():
        h = head()
        r = R.random()
        if r < 0.55:
            return qual(h)
        b = pick(["true", "fail", "X = 1", "%s(X)" % name(), "(a,b)", "(a;b)", "\\+ a", "!", "call(G)", "(a->b;c)", "3", "_", "foo:bar(X)", "@(x, system)"])
        if r < 0.9:
            return "(%s :- %s)" % (qual(h), b)
        return "(%s => %s)" % (qual(h), b)
    def pi():
        return pick(["%s/1" % name(), "%s/1" % name(), "%s/2" % name(), "%s/0" % name(), "%s//1" % name(), "(%s/1, %s/2)" % (name(), name()),
                     "[%s/1]" % name(), "foo/a", "3", "_", "atom_length/2", "%s/(-1)" % name()])
    def key():
        return pick(["k_%d" % i, "k_%d" % i, "f_%d(x)" % i, "f_%d(_)" % i, "%d" % (i + 7000), "\"str\"", "1.5", "_", "[]", "[a]",
                     "123456789012345678901234567890", "g_%d(a,b,c)" % i, "'[]'", "'a b_%d'" % i])
    def val():
        return pick(["1", "a", "f(X,Y,X)", "\"s\"", "1.5", "[1,2]", "_", "99999999999999999999", "g(\"x\", 'y z', 1r3)", "f([a|_])"])
    def gkey():
        return pick(["gv_%d" % i, "gv_%d" % i, "gw_%d" % i, "\"gs\"", "f(x)", "_", "3"])
    def one(k, depth=0):
        r = R.random()
        if r < 0.20:
            return pick(["assert", "asserta", "assertz"]) + "(%s)" % clause()
        if r < 0.24:
            return "%s(%s, Ref%d)" % (pick(["assert", "asserta", "assertz"]), clause(), pick([1, 2]))
        if r < 0.30:
            return "retract(%s)" % (clause())
        if r < 0.34:
            return "retractall(%s)" % qual(head())
        if r < 0.36:
            return "erase(Ref%d)" % pick([1, 2, 3])
        if r < 0.39:
            return "abolish(%s:%s)" % (mod(), pi()) if R.random() < 0.8 else "abolish(%s:%s, %s)" % (mod(), name(), pick(["1", "2", "a", "-1"]))
        if r < 0.46:
            return "all(clause(%s, B%d%s))" % (qual(head()), k, pick(["", ", R%d" % k]))
        if r < 0.49:
            return pick(["all(nth_clause(%s, N%d, R%d))" % (qual(head()), k, k), "nth_clause(%s, %d, _)" % (qual(head()), pick([0, 1, 2, 9])),
                         "all(clause(H%d, B%d, Ref%d))" % (k, k, pick([1, 2]))])
        if r < 0.51:
            return "all(clause_property(Ref%d, P%d))" % (pick([1, 2]), k)
        if r < 0.58:
            return pick(["all((predicate_property(%s, P%d), P%d \\= size(_), P%d \\= last_modified_generation(_), P%d \\= number_of_clauses_(_)))" % (qual(head()), k, k, k, k),
                         "all(current_predicate(%s:N%d))" % (mod(), k),
                         "all((predicate_property(%s:H%d, defined), \\+ predicate_property(%s:H%d, imported_from(_))))" % (ma, k, ma, k),
                         "all(predicate_property(%s, imported_from(M%d)))" % (qual(head()), k),
                         "current_predicate(%s)" % qual(pi())])
        if r < 0.68:
            d = pick(["dynamic", "dynamic", "discontiguous", "multifile", "thread_local", "module_transparent", "volatile", "table"])
            a = qual(pi())
            if R.random() < 0.1:
                a = "%s:%s/1 as %s" % (mod(), name(), pick(["incremental", "concurrent", "nonsense", "shared"]))
            return "%s(%s)" % (d, a)
        if r < 0.74:
            return pick(["%s:export(%s)" % (mod(), pi()), "%s:import(%s:%s)" % (mod(), mod(), pi()), "%s:export(%s:%s)" % (mod(), mod(), pi()),
                         "%s:reexport(%s:except([]))" % (mod(), mod()), "@(assertz(%s), %s)" % (head(), mod()), "@(%s:%s, %s)" % (mod(), head(), mod()),
                         "add_import_module(%s, %s)" % (mod(), mod()), "add_import_module(%s, %s, start)" % (mod(), mod()),
                         "delete_import_module(%s, %s)" % (mod(), mod()), "all(import_module(%s, M%d))" % (mod(), k),
                         "all(export_list_%d(X%d))" % (i, k) if False else "module_property(%s, exports(_))" % mod(),
                         "%s:%s" % (mod(), head()), "all(%s:%s)" % (mod(), head()), "all(current_module(%s))" % mod()])
        if r < 0.77:
            return "%s(%s)" % (pick(["assert", "asserta", "retract", "retractall"]),
                               pick(["%s:atom_length(a, b)", "system:atom_length(a, b)", "%s:append(x)", "%s:assert(x)", "system:s_%d_x(1)" % i,
                                     "%s:is(a, b)", "%s:'=..'(a, b)", "%s:call(a)", "%s:(a,b)", "%s:fail", "%s:print_message(a,b)"]).replace("%s", mod()))
        if r < 0.83:
            return pick(["recorda(%s, %s)" % (key(), val()), "recorda(%s, %s, Rec%d)" % (key(), val(), pick([1, 2])),
                         "recordz(%s, %s)" % (key(), val()), "recordz(%s, %s, Rec%d)" % (key(), val(), pick([1, 2])),
                         "all(recorded(%s, V%d))" % (key(), k), "recorded(%s, %s)" % (key(), val()),
                         "all(recorded(%s, V%d, R%d))" % (key(), k, k), "erase(Rec%d)" % pick([1, 2]), "recorded(K%d, V%d, Rec%d)" % (k, k, pick([1, 2]))])
        if r < 0.87:
            return "flag(%s, F%d, %s)" % (key(), k, pick(["F%d" % k, "F%d+1" % k, "a", "1.5", "f(x)", "99999999999999999999", "_", "max(F%d,3)" % k]))
        if r < 0.93:
            return pick(["b_setval(%s, %s)" % (gkey(), val()), "nb_setval(%s, %s)" % (gkey(), val()), "b_getval(%s, G%d)" % (gkey(), k),
                         "nb_getval(%s, G%d)" % (gkey(), k), "(nb_current(gv_%d, G%d))" % (i, k), "nb_delete(%s)" % gkey(),
                         "\\+ (b_setval(gv_%d, tmp), fail)" % i, "\\+ (nb_setval(gv_%d, kept), fail)" % i,
                         "(G%d = f(Z%d), nb_setval(gv_%d, G%d), Z%d = bound)" % (k, k, i, k, k),
                         "(nb_linkval(gv_%d, f(Z%d)), Z%d = l, b_getval(gv_%d, G%d))" % (i, k, k, i, k)])
        if depth < 2 and r < 0.985:
            inner = ", ".join("ignore(catch(%s, E%d_%d, true))" % (one(k * 10 + j, depth + 1), k, j) for j in range(R.randint(1, 3)))
            end = pick(["true", "fail", "throw(oops)"])
            return pick(["transaction((%s, %s))", "snapshot((%s, %s))", "transaction((%s, %s), true, mutex_%d)" .replace("%d", str(i)),
                         "\\+ transaction((%s, %s))"]) % (inner, end)
        h = "%s:p_%d(X%d)" % (ma, i, k)
        return pick(["findall(X%d, (%s, assertz(%s:p_%d(z))), L%d)" % (k, h, ma, i, k),
                     "findall(X%d-B%d, (clause(%s, B%d), retract((%s:p_%d(_) :- true))), L%d)" % (k, k, h, k, ma, i, k),
                     "findall(X%d, (%s, retractall(%s:p_%d(_)), assertz(%s:p_%d(n))), L%d)" % (k, h, ma, i, ma, i, k),
                     "findall(X%d, (retract(%s), assertz(%s:p_%d(n))), L%d)" % (k, h, ma, i, k),
                     "findall(X%d, (%s, ignore(abolish(%s:p_%d/1))), L%d)" % (k, h, ma, i, k),
                     "findall(x, (clause(%s, _, C%d), ignore(erase(C%d))), L%d)" % (h, k, k, k)])
    ops = []
    if R.random() < 0.5:
        ops.append("assertz(%s:p_%d(%s))" % (ma, i, pick(["1", "a", "X"])))
        ops.append("assertz((%s:p_%d(X0) :- X0 = 2), Ref1)" % (ma, i))
    for k in range(R.randint(4, 12 - len(ops))):
        ops.append(one(k + 1))
    return ops

# ---------------------------------------------------------------- text and numbers

CHARS = ["a", "b", "A", "Z", "1", "0", "_", " ", " ", "\n", "\t", "'", "\\", ".", ",", "-", "+", "\xe9", "\xc9", "\xdf", "\u0130", "\u017f",
         "\u03a3", "\u03c2", "\u01c5", "\ufb01", "\u4e2d", "\U0001f600", "\x00", "\x85", "\xa0", "\u2028", "\xff", "\u0301", "\u2160", "\uff21", "\u0660", "\xb5", "\u212a"]
CODES = [0, 9, 10, 13, 31, 32, 33, 36, 39, 40, 43, 44, 48, 57, 58, 65, 90, 91, 95, 96, 97, 122, 123, 124, 126, 127, 128, 133, 159, 160,
         167, 169, 170, 171, 178, 181, 183, 185, 186, 188, 192, 215, 223, 224, 247, 255, 256, 304, 305, 383, 452, 453, 454, 688, 710, 768,
         837, 880, 920, 931, 962, 978, 1013, 1024, 1155, 1632, 1776, 2406, 3664, 4256, 5760, 6158, 7838, 8192, 8203, 8204, 8232, 8233, 8239,
         8255, 8260, 8287, 8450, 8486, 8490, 8544, 8560, 8576, 8704, 9312, 9398, 12288, 12295, 12353, 12445, 19968, 42560, 43264, 55295,
         55296, 57344, 64256, 65279, 65296, 65313, 65343, 65375, 65533, 65535, 65536, 66560, 120120, 120782, 127280, 128512, 131072, 917760, 1114109, 1114111]
CLASSES = ["alnum", "alpha", "csym", "csymf", "ascii", "white", "cntrl", "digit", "digit(W)", "digit(10)", "digit(16)", "digit(W,16)", "space", "end_of_line", "lower", "upper",
           "upper(L)", "lower(U)", "punct", "graph", "quote", "paren(C)", "code(K)", "to_lower(U)", "prolog_var_start", "prolog_atom_start",
           "prolog_identifier_continue", "prolog_symbol", "newline", "period", "decimal_point", "thousands_sep", "xdigit(W)", "print"]

def rstr(lo=0, hi=7):
    if R.random() < 0.35:
        base = pick(["abc", "hello world", "a.b.c", "aaa", "abab", "X_1", "  pad  ", "", "'q'", "/path/to/x.pl", "a,b,,c", "0x1A", "-12.5e3", "f(X, \"y\")"])
        return base
    pool = CHARS if R.random() < 0.5 else CHARS[:14]
    return "".join(pick(pool) for _ in range(R.randint(lo, hi)))

def text(v="_"):
    r = R.random()
    x = rstr()
    if r < 0.4:
        return q(x)
    if r < 0.6:
        return s(x)
    if r < 0.68:
        return "[" + ",".join(str(ord(c)) for c in x) + "]"
    if r < 0.74:
        return "[" + ",".join(q(c) for c in x) + "]"
    return pick(["123", "-7", "1.5", "1.0e10", "99999999999999999999", "1r3", v, "f(a)", "[]", "'[]'", "{}", "[a|_]", "[1,a]", "[-1]", "[1114112]", "\"\"", "''"])

def num():
    return pick(["_", "0", "1", "2", "3", "5", "-1", "100"])

def text_call(i):
    c = R.random()
    if c < 0.14:
        pred = pick(["sub_atom", "sub_string"])
        sub = pick(["_", "_", q(rstr(0, 3)), s(rstr(0, 2)), "a", "1"])
        return "all(%s(%s, B, L, A, %s))" % (pred, text("T"), sub) if R.random() < 0.3 else \
               "all(%s(%s, %s, %s, %s, %s))" % (pred, text("T"), num(), num(), num(), sub)
    if c < 0.20:
        return "%s(%s, %s)" % (pick(["atom_length", "string_length", "upcase_atom", "downcase_atom", "string_upper", "string_lower"]), text("T"), pick(["_", "_", "3", "abc", "a"]))
    if c < 0.36:
        cls = pick(CLASSES)
        code = pick(CODES) if R.random() < 0.8 else R.randint(0, 0x2ffff)
        kind = pick(["char_type", "code_type"])
        if kind == "code_type":
            return "all(code_type(%s, %s))" % (pick([str(code)] * 8 + [q(chr(code)) if code < 0xd800 else "a", "-1", "_" if cls in ("digit(10)", "upper(L)", "space", "paren(C)", "digit(16)") else str(code)]), cls)
        x = "a" if 0xd800 <= code <= 0xdfff else q(chr(code))
        return "all(char_type(%s, %s))" % (pick([x] * 8 + [str(code), "ab"]), cls)
    if c < 0.40:
        return "collation_key(%s, K)" % text("T")
    if c < 0.44:
        return "compare(O, %s, %s)" % (text(), text())
    if c < 0.52:
        return "split_string(%s, %s, %s, L)" % (text("T"), pick(["\"\"", "\",\"", "\" \"", "\"/\"", "\".\"", "\"ab\"", s(rstr(0, 3)), "_"]),
                                                  pick(["\"\"", "\" \"", "\"\\s\\t\\n\"", s(rstr(0, 2)), "\"ab\""]))
    if c < 0.62:
        if R.random() < 0.5:
            items = "[" + ",".join(pick([text(), "a", "1", "_", "f(x)"]) for _ in range(R.randint(0, 4))) + "]"
            return "%s(%s, %sR)" % ("atomic_list_concat", items, pick(["", "", q(rstr(0, 2)) + ", ", "-, "]))
        return "atomic_list_concat(L, %s, %s)" % (pick([q(rstr(0, 2)), "','", "' '", "ab", "''", "_", "1", "\".\""]), text("T"))
    if c < 0.70:
        t = pick([q(rstr()), s(rstr()), "'f(X, Y, X)'", "'a + b * c'", "'foo('", "\"X = 'A b'\"", "'[1,2|T]'", "'\"str\" - 0''a'", "'a. b'", "'{x,y}'", "'- (1)'", "'f(,)'", "'_G1+_'", "'/* c'"])
        return pick(["term_to_atom(T, %s)" % t, "term_string(T, %s)" % t,
                     "term_to_atom(f(X, 'A', %s, \"b c\", Y, X), A)" % text(), "term_string(f('$VAR'(3), %s, - 1, -(1), [a|T]), A)" % text(),
                     "term_string(T, %s, [variable_names(V)])" % t, "atom_to_term(%s, T, B)" % t])
    if c < 0.77:
        t = pick(["12", "-12", " 12", "12 ", "+12", "1.5e10", "1.0Inf", "-1.5NaN", "0x1F", "0'a", "0''", "0o17", "0b102", "1_000", "1 000", "16'FF'", "36'ZZ'", "1r3",
                  "2r4", "12.", ".5", "1e5", "/**/3", "%c\n3", "-  3", "- 3", "abc", "", "3 foo", "0.0e-400", "1.8e308", "123456789012345678901234567890", "\u0663", "\uff11", "1\u200b"])
        return pick(["number_codes(N, %s)" % s(t), "atom_number(%s, N)" % q(t), "number_string(N, %s)" % s(t), "atom_number(A, %s)" % pick(["12", "a", "1.5", "_", "-0.0"]),
                     "number_codes(%s, L)" % pick(["12", "-0.0", "1.0e22", "1.0e-10", "99999999999999999999", "1r3", "_", "a"]), "term_to_atom(N, %s)" % q(t)])
    if c < 0.85:
        f = pick(["~a", "~d", "~2d", "~D", "~:d", "~f", "~3e", "~g", "~s", "~w-~q", "~p", "~c", "~3c", "~r", "~8r", "~16R", "~t~w~10||", "~t~a~t~11+|", "~`-t~8||", "~i~a", "~*c", "~e", "~0f", "~50f", "~z", "~", "~~~n", "~a~t~d~20|", "~+~w~+", "~t~2f~t~9||", "~W", "~@", "~?"])
        args = "[" + ",".join(pick(["a", "1", "-1234567", "3.5", "\"xy\"", "[104,105]", "'A b'", "_", "99999999999999999999", "1r3", "'\\x4e2d\\'", "3", "[quoted(true)]", "write(z)"]) for _ in range(R.randint(0, 3))) + "]"
        return "format_atom_(%s, %s, A)" % (q(f), args)
    if c < 0.94:
        pred = pick(["text_concat", "atom_concat", "string_concat"])
        a, b, d = text("X"), text("Y"), text("Z")
        m = pick([(a, b, "Z"), (a, "Y", d), ("X", b, d), ("X", "Y", d), (a, b, d)])
        return "all(%s(%s, %s, %s))" % ((pred,) + m)
    return pick(["all(string_code(%s, %s, C))" % (num(), text("T")), "char_code(C, %s)" % pick([str(pick(CODES)), "_", "-1", "a"]),
                 "atom_chars(%s, L)" % text("T"), "atom_codes(%s, L)" % text("T"), "string_chars(%s, L)" % text("T"), "string_codes(S, %s)" % text("T"),
                 "name(%s, L)" % text("T"), "name(N, %s)" % s(rstr()), "atom_to_id_%d" % 0 if False else "atomics_to_string([%s, %s], S)" % (text(), text()),
                 "normalize_space(atom(A), %s)" % text("T"), "string(%s)" % text(), "text_to_string(%s, S)" % text("T"), "read_term_from_atom(%s, T, _)" % q(rstr())])

# ---------------------------------------------------------------- the files

def write(d, k, rows):
    with open(os.path.join(d, "s13oddio_seqs_%d.pl" % k), "w", encoding="ascii", newline="\n") as f:
        f.write("% Written by s13oddio_gen.py (seed 20261230); not edited by hand.\n")
        f.write(":- style_check(-singleton).\n")
        for i, steps in rows:
            f.write("seq(%d, [%s]).\n" % (i, ", ".join(steps)))

REFUSED = "seq(9001, [mk(oddio_refused, []), open(oddio_refused, read, already_bound), all((stream_property(S, file_name(N)), atom_concat(_, oddio_refused, N))), (stream_property(S1, file_name(N1)), atom_concat(_, oddio_refused, N1), close(S1))])"

def main(d):
    n = 1
    for k, count, make in [(1, 750, stream_seq), (2, 750, stream_seq), (3, 750, db_seq), (4, 750, db_seq),
                           (5, 1000, None), (6, 1000, None), (7, 1000, None)]:
        rows = []
        for _ in range(count):
            rows.append((n, make(n) if make else [text_call(n)]))
            n += 1
        write(d, k, rows)
    # one fixed row (chunk 2): the stream that a refused open/3 leaves open is listed (pl-file.c setFileNameStream_unlocked)
    with open(os.path.join(d, "s13oddio_seqs_2.pl"), "a", encoding="ascii", newline="\n") as f:
        f.write("%s.\n" % REFUSED)

main(sys.argv[1])
