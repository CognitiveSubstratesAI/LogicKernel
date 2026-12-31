# ORIGINAL: writes the inputs of test_s13oddtop_*_swipl.jl (the .in files, fixed seed) and, with `run`, the .out files from
# swipl: one process a session, standard input a pipe, run twice and compared byte for byte.
# Usage: python3 -I s13oddtop_gen.py in        |  python3 -I s13oddtop_gen.py run SWIPL
import os, random, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
R = random.Random(20261230)
BASE = ["-q", "-f", "none", "-F", "none"]
S = []                                          # (group, args, lines)

def add(group, lines, args=()):
    S.append((group, list(args), lines))

def queries():
    none = ["fail.", "member(x, []).", "atom(1).", "1 =:= 2.", "false.", "append(X, Y, [a]), fail."]
    one = ["true.", "X = 1.", "X = f(Y, Y).", "X = f(X).", "X = [a|X].", "A = f(B), B = g(A).", "X = Y.",
           "X = Y, Y = Z, Z = 1.", "X = \"a string\".", "X = 'A b'.", "X = [].", "X = '[]'.", "X = {a, b}.",
           "X is 1 rdiv 3.", "X is -7 rdiv 14.", "X is 10 ** 30.", "X is 7 ** 80.", "X is 1.0e300 * 10.",
           "X is -0.0.", "X is inf.", "X is nan.", "X = point{y: 2, x: 1}.", "X = _{a: _B}.", "X = t{}.",
           "numlist(1, 40, L).", "atom_codes(A, \"abcdefghijklmnopqrstuvwxyz\"), atom_codes(A, L).",
           "length(L, 30), maplist(=(a), L).", "X = f('$VAR'(1), '$VAR'(27), '$VAR'(x)).", "X = - (1), Y = -(-(1)), Z = 1 - -2.",
           "X = (a :- b, c ; d -> e).", "X = [f(,), '|'].", "X = 'a\\nb'.", "X = `codes`.", "_X = 1.", "_X = 1, Y = 2.",
           "X = f(_Y, _Z, _Y).", "dif(X, a).", "dif(f(X, Y), f(a, b)).", "freeze(X, writeln(hi)).",
           "freeze(X, true), freeze(Y, fail).", "when(nonvar(X), writeln(x)).", "when((ground(X-Y) ; ?=(X, Y)), true).",
           "put_attr(X, foo, bar).", "put_attr(X, foo, X).", "dif(X, Y), freeze(X, true), Z = X.",
           "use_module(library(clpfd)).", "atom_length(abc, N).", "length(L, 0).", "X = 'hello world', Y = X, Z = X.",
           "X = f(A, B, C), A = B.", "X = [1,2,3|T].", "copy_term(f(X, Y, X), C).", "term_variables(f(X, g(Y, X)), Vs).",
           "X = a*(b+c)^2.", "X = - - a, Y = \\+ (a, b), Z = 'op'(+, -).", "X = 0'a, Y = 16'ff, Z = 1.5e-10.",
           "string_concat(A, B, \"ab\").", "current_prolog_flag(toplevel_prompt, P).", "X = user:foo:bar, Y = (:- a)."]
    many = ["member(X, [a, b, c]).", "between(1, 4, X).", "append(X, Y, [a, b]).", "( X = 1 ; X = 2 ).",
            "( true ; fail ).", "( X = f(Y, Y) ; dif(Y, a) ; true ).", "member(X-Y, [a-b, c-_, _-d]).",
            "length(L, N).", "select(X, [p, q, r], Rest).", "( freeze(V, true) ; V = 2 )."]
    keys = [[], [";"], [";", "."], [";", ";", ";", ";"], ["."], ["c"], ["a"], [";", "w"], ["w"], ["p"], ["h"]]
    for q in none:
        add("query", [q])
    for q in one:
        add("query", [q, "true."])
    for q in many:
        for k in keys[:8]:
            add("query", [q] + k + ["writeln(next)."])
    for q in many[:5]:
        for k in (["p", "."], ["w", "."], ["h", "."], ["x", "."], [""], ["n"], [" "], ["r"], ["t"], ["b", "end_of_file."],
                  ["*"], ["+"], ["-"], ["e"]):
            add("query", [q] + k + ["writeln(next)."])
    for q in ["X = 1, Y = 2.", "atom(a).", "X = 'A', Y = \"B\", Z = [c, 'D e']."]:
        add("query", [q, q, "halt."])
    for q in ["X = '$x'.", "atom_to_term('foo(X, Y, X)', T, B).", "X = f('A', 'b c', [], '[]', {}, ',', '|', '.', ';')."]:
        add("query", [q])

def bindings_history():
    for l in [["X = f(a).", "Y = $X."], ["X = 1.", "Y = $X, Z = $Y."], ["Y = $Nope."], ["atom(a).", "history."],
              ["X = 1.", "Y = 2.", "writeln($X-$Y)."], ["!!."], ["true.", "!!."], ["X = 5.", "!X."]]:
        add("history", l)

ERRORS = ["foo(", "a b.", "X = )", "X = 'abc", "X = \"abc", "f(a,).", "[a|b|c].", "X = 0'.", "a :- :- b.", ". ", "X = `a", "f(a))).",
          "X = 1e.", "X = 16'zz.", "{a.", "X = [a,b.", "X = a = b.", "- - .", "X = /* oops", "a --> b --> c.", "X = 'a\\qb'.",
          "X = 2'3.", "p(a) q.", "X = f(a | b).", "A = (,).", "x(y)(z).", "X = #!.", "foo:.", "X = {|x||y|}.", "1a."]
UNCAUGHT = ["atom_length(X, Y).", "atom_length(1, a).", "X is foo + 1.", "X is 1 / 0.", "X is a.", "nope(1, 2).", "atom_codes(X, Y).",
            "throw(foo).", "throw(error(type_error(integer, x), _)).", "throw(\"s\").", "throw(f(A, B, A)).", "X is 1 << -1.0.",
            "succ(X, 0).", "arg(x, f(a), A).", "assertz(foo:-1).", "assertz(atom(x)).", "msort(a, X).", "number_codes(\"3x\", N).",
            "atom_to_term('a b', T, B).", "format(\"~q ~d\", [a, b]).", "format(\"~y\", [1]).", "open('/no/such', read, S).",
            "call(1).", "call((fail, 1)).", "X = f(X), atom_length(X, N).", "length(L, -1).", "length(a, N).",
            "atom_chars(X, [a|_]).", "throw(time_limit_exceeded).", "throw(unwind(halt(3))).", "abort.", "char_code(X, -1).",
            "sub_atom(f(a), B, L, A, S).", "throw(error(evaluation_error(undefined), context(foo/2, 'msg')))."]

def errors():
    for e in ERRORS:
        add("syntax", [e, "writeln(after)."])
    for e in UNCAUGHT:
        add("uncaught", [e, "writeln(after)."])
    for e in ERRORS[:12]:
        add("syntax", [":- X = 1.", e, "end_of_file."], [])
        add("syntax", ["[user].", "p(a).", e, "q.", "end_of_file.", "p(X)."])

CONSULTS = [
    ["p(X) :- q."], ["p(X, Y) :- true."], ["p(_X, Y) :- Z = 1."], ["p(A) :- q(B), r(B, C)."], ["p(__a) :- true."],
    ["p([H|T]).", "q."], ["p(a).", "q(b).", "p(c)."], ["p(a).", "p(b, c).", "q.", "p(d)."], ["atom(x)."], ["append([], a, b)."],
    ["p :- \\+ X = 1."], ["p(X) :- X = 'a b', Y = Y."], [":- dynamic d/1.", "d(1).", "e.", "d(2)."],
    [":- discontiguous p/1.", "p(a).", "q.", "p(b)."], [":- fail."], [":- throw(oops)."], [":- atom_length(X, _)."],
    [":- writeln(directive)."], [":- X = 1."], [":- member(X, [a, b]), writeln(X), fail."], [":- initialization(writeln(init))."],
    [":- initialization(fail)."], [":- initialization(writeln(x), now)."], ["(a, b) :- c."], ["a ; b."], [":- module(m, [z/0]).", "y."],
    ["p(X) :- X == Y."], ["p(\"s\", X) :- true."], [":- set_prolog_flag(nonexisting_flag, 1)."], [":- use_module(library(nope))."],
    [":- ensure_loaded(nofile)."], ["p :- q(A, _B, _C)."], ["foo(X) --> [X], bar(Y)."], ["x."], ["f(a) :- true.", "f(b) :- true."],
    [":- meta_predicate m(0).", "m(G) :- call(G)."], ["p([]) :- !.", "p(x)."], [":- style_check(-singleton).", "p(X) :- true."],
    ["goal_expansion(a, b) :- true."], ["p(X) :- ( X = 1, Y = 2 ; true )."], ["p(X) :- findall(Y, q(Y), Zs)."],
    [":- initialization(main).", "main :- writeln(main)."], [":- X is 1/0."], [":- nope_directive."]]

# NOT HERE: apropos/1, help/0,1. The swipl that writes the .out has no library(help) (a build without the manual), the kernel has.
def consults():
    for c in CONSULTS:
        add("consult", ["[user]."] + c + ["end_of_file.", "writeln(done)."])
    after = {"p(a).": ["p(X).", ";", "listing(p).", "p(a, b).", "q(x)."], }
    for q in ["listing(p/1).", "p(a, b).", "q.", "r(1).", "pp(a).", "P = p, listing(P).", "listing(nothing).", "portray_clause(a(X, Y, X))."]:
        add("unknown", ["[user].", "p(a).", "p(b).", "q(_).", "end_of_file.", q, "writeln(done)."])
    for q in ["assertz(foo(1)), foo(1, 2).", "writ(a).", "writel(a).", "atom_lenght(a, N).", "lists:appen(a, b, c).", "apend([], [], X).",
              "foo:bar.", "nomodule:nothing(1).", "lenght([], N).", "memberchk_(a, [a])."]:
        add("unknown", [q, "writeln(done)."])

def flags():
    sets = ["set_prolog_flag(toplevel_print_anonymous, false).", "set_prolog_flag(toplevel_print_anon, false).",
            "set_prolog_flag(answer_write_options, [quoted(false), max_depth(3)]).",
            "set_prolog_flag(answer_write_options, []).", "set_prolog_flag(toplevel_mode, recursive).",
            "set_prolog_flag(toplevel_mode, backtracking).", "set_prolog_flag(history, 0).",
            "set_prolog_flag(toplevel_list_wfs_residual_program, false).", "set_prolog_flag(toplevel_residual_vars, true).",
            "set_prolog_flag(toplevel_print_factorized, true).", "set_prolog_flag(toplevel_extra_white_line, true).",
            "set_prolog_flag(double_quotes, atom).", "set_prolog_flag(unknown, fail).", "set_prolog_flag(occurs_check, true).",
            "set_prolog_flag(occurs_check, error).", "set_prolog_flag(float_format, '~2f').", "set_prolog_flag(toplevel_name_variables, false).",
            "set_prolog_flag(toplevel_prompt, '>> ').", "set_prolog_flag(character_escapes, false).", "set_prolog_flag(prefer_rationals, true).",
            "set_prolog_flag(back_quotes, string).", "set_prolog_flag(bounded, true).", "set_prolog_flag(nosuch_flag, true).",
            "current_prolog_flag(nosuch_flag, X).", "create_prolog_flag(mine, a, []).", "set_prolog_flag(answer_format, x)."]
    probes = ["X = f(_A, \"s\", 'B', [1,2,3,4,5,6,7,8,9,10,11,12]).", "X = f(X).", "dif(X, a).", "X = 1.5, atom(Y)."]
    for s in sets:
        for p in R.sample(probes, 2):
            add("flags", [s, p, "writeln(done)."])

def tracer():
    prog = ["[user].", "p(X) :- q(X), r(X).", "q(1).", "q(2).", "r(2).", "end_of_file."]
    keysets = [[""] * 30, ["c"] * 30, ["l"], ["s"] * 8, ["n"], ["a"], ["f"] + [""] * 8, ["r"] + [""] * 20, ["g"] + [""] * 20,
               ["w"] + [""] * 20, ["p"] + [""] * 20, ["d"] + [""] * 20, ["+"] + [""] * 20, ["h"] + [""] * 20, ["?"] + [""] * 20,
               ["i"] + [""] * 20, ["m"] + [""] * 20, ["e"] + [""] * 20, ["@", "writeln(in)."] + [""] * 20, ["b"] + ["end_of_file."] + [""] * 20,
               ["A"] + [""] * 20, ["L"] + [""] * 20, ["="] + [""] * 20, ["u"] * 20, ["."] + [""] * 20, ["*"] + [""] * 20]
    for k in keysets:
        add("trace", prog + ["trace, p(X).", ] + k + ["writeln(done)."])
    for g in ["spy(q/1), p(X).", "spy(p/1), p(X).", "leash(-all), trace, p(X).", "leash(+call), leash(-exit), trace, p(X).",
              "visible(-exit), trace, p(X).", "visible(+unify), trace, p(2).", "trace, fail.", "trace, atom_length(abc, N).",
              "trace, catch(throw(x), E, true).", "trace, atom_length(X, N).", "trace(q/1), p(X).", "trace(q/1, +fail), p(X).",
              "debug, spy(r/1), p(X).", "debugging.", "spy(nothing/9).", "nodebug.", "trace, findall(X, q(X), L).",
              "trace, ( q(X), X > 1 -> true ; false ).", "trace, \\+ r(1).", "leash(bad)."]:
        add("trace", prog + [g] + [""] * 12 + ["writeln(done)."])

def halts():
    for l in [["halt."], ["halt(3)."], ["halt(-1)."], ["halt(256)."], ["halt(a)."], ["halt(_)."], ["halt(2147483648)."],
              ["member(X, [a, b]), writeln(X), halt(X).", "writeln(after)."], ["( X = 1 ; X = 2 ).", ";", "halt."],
              [":- halt(4)."], ["[user].", ":- halt(5).", "end_of_file.", "writeln(x)."], ["break.", "writeln(in).", "halt(6)."],
              ["break.", "writeln(in).", "end_of_file.", "writeln(out)."], ["break.", "break.", "X = 1.", "end_of_file.", "end_of_file.", "true."],
              ["call_cleanup(halt, writeln(cleanup))."], ["setup_call_cleanup(true, halt(2), writeln(c))."],
              ["catch(halt(2), E, (writeln(caught(E))))."], ["initialization(halt)."], ["writeln(a)."], [], ["end_of_file."], ["halt. writeln(x)."],
              ["X = 1. Y = 2."], ["writeln(a). writeln(b)."], ["   "], ["% only a comment"], ["/* c */ true."], ["read(X).", "foo(Y, Y)."],
              ["read_term(user_input, T, []).", "a b."], ["at_halt(writeln(bye)).", "halt."], ["prompt(_, 'p> '), read(X).", "1."],
              ["get_char(C).", "x"], ["garbage_collect, writeln(ok)."], ["format(user_error, \"e~n\", []), writeln(o)."],
              ["print_message(warning, format(\"w ~a\", [x]))."], ["print_message(error, format(\"e\", []))."],
              ["print_message(informational, format(\"i\", []))."], ["print_message(banner, format(\"b\", []))."],
              ["message_to_codes."], ["expand_file_name('.', X)."], ["writeq('$VAR'('x y')), nl."]]:
        add("halt", l)

def cmdline():
    opts = ["-x", "-g", "-t", "-f", "-F", "-l", "-s", "-p", "-d", "-D", "-q", "-O", "-h", "--help", "--version", "-v", "--abi", "--arch",
            "-b", "-c", "-o", "--quiet", "--home", "--home=/nonexistent", "--on-error", "--on-error=print", "--on-error=status",
            "--on-error=bad", "--on-warning=status", "--on-warning=", "--traditional", "--no-packs", "--no-debug", "--debug",
            "--stack-limit=1m", "--stack-limit=bad", "--stack-limit", "--table-space=1m", "--table-space=x", "--pldoc", "--pldoc=x",
            "--signals", "--no-signals", "--threads", "--no-threads", "--tty", "--no-tty", "--color", "--color=no", "--color=bad",
            "--packs", "--foreign", "--no-optimised", "--optimised", "--encoding=utf8", "--unknown-option", "-Z", "--", "-", "--nothing=1",
            "--dump-runtime-variables", "-nosignals", "--on-halt=x", "--sigalert=0", "--sigalert=x", "--shared-table-space=1m",
            "--single-user", "--no-inline-goal-expansion", "--no-autoload", "--autoload=false", "--plrc", "--compileout", "--foo=bar"]
    q = ["writeln(in)."]
    for o in opts:
        add("cmd", q, [o])
    for a in [["-g"], ["-g", "writeln(g1)", "-g", "writeln(g2)"], ["-g", "fail"], ["-g", "throw(x)"], ["-g", "a b"], ["-g", "halt"],
              ["-g", "halt(7)"], ["-g", "X = 1"], ["-g", "member(X,[1,2])"], ["-g", ""], ["-t", "halt"], ["-t", "writeln(top)"],
              ["-t", "fail"], ["-t", "throw(x)"], ["-t", "a b"], ["-t", "nope"], ["-t"], ["-g", "writeln(a)", "-t", "halt(2)"],
              ["-q", "-q"], ["-f"], ["-f", "nofile.pl"], ["-F"], ["-F", "nofile"], ["-l"], ["-l", "nofile.pl"], ["nofile.pl"],
              ["-s", "nofile.pl"], ["-x", "nofile"], ["-p"], ["-p", "a=b"], ["-d"], ["-d", "nochannel"], ["-D", "a=b"], ["-D", "a"],
              ["-Da=1"], ["-D"], ["--", "a", "b"], ["-g", "current_prolog_flag(argv, A), print(A), nl", "--", "-x", "y"],
              ["--on-error=status", "-g", "nope_x", "-t", "halt"], ["--on-warning=status", "-g", "print_message(warning, format(w, []))", "-t", "halt"],
              ["--on-error=status", "-g", "print_message(error, format(e, []))", "-t", "halt"], ["-g", "initialization(main)", "-t", "halt"],
              ["-q", "-g", "writeln(x)", "--", "-g", "no"], ["--quiet", "--traditional", "-g", "X = \"ab\", print(X), nl", "-t", "halt"],
              ["-O", "-g", "current_prolog_flag(optimise, V), writeln(V)", "-t", "halt"],
              ["--no-debug", "-g", "current_prolog_flag(generate_debug_info, V), writeln(V)", "-t", "halt"]]:
        add("cmd", q, a)
    scripts = ["main :- writeln(main).\n:- initialization(main, main).\n", ":- initialization(main, main).\nmain :- halt(9).\n",
               ":- initialization(main, main).\nmain :- fail.\n", ":- initialization(main, main).\nmain :- throw(x).\n",
               ":- initialization(main, main).\nmain :- X is a+1, writeln(X).\n", ":- initialization(main, main).\n",
               "main :- writeln(m).\n:- initialization(main).\n", ":- initialization(writeln(now), now).\n:- initialization(writeln(restore), restore_state).\n",
               ":- initialization(main, halt).\nmain :- writeln(h).\n", "p(X) :- q.\n", "p( .\nq.\n", ":- fail.\n", ":- halt(8).\n",
               ":- initialization(main, main).\nmain(A) :- true.\nmain :- current_prolog_flag(argv, V), print(V), nl.\n",
               ":- use_module(library(main)).\n:- initialization(main, main).\nmain(Argv) :- print(Argv), nl.\n"]
    for i, text in enumerate(scripts):
        for a in (["s.pl"], ["s.pl", "a", "--b"], ["-l", "s.pl"], ["-g", "writeln(g)", "s.pl"]):
            S.append(("script", a, ["#file " + str(i), *text.split("\n")[:-1], "#input", "writeln(in)."]))

def build():
    queries(); bindings_history(); errors(); consults(); flags(); tracer(); halts()
    cmdline()

GROUPS = [["query"], ["query", "history"], ["syntax", "uncaught"], ["consult", "unknown", "flags"], ["trace", "halt"], ["cmd", "script"]]

def chunks():
    build()
    q = [s for s in S if s[0] == "query"]
    parts = [q[:len(q) // 2], q[len(q) // 2:] + [s for s in S if s[0] == "history"]]
    for g in GROUPS[2:]:
        parts.append([s for s in S if s[0] in g])
    return parts

def esc(s):
    return s.replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t").replace("\r", "\\r")

def write_in():
    for k, part in enumerate(chunks(), 1):
        with open(os.path.join(HERE, "test_s13oddtop_%d_swipl.in" % k), "w") as f:
            for i, (g, args, lines) in enumerate(part, 1):
                f.write("=%s-%d\t%s\t%s\n" % (g, i, "\t".join(esc(a) for a in args), ""))
                f.write("".join("|" + l + "\n" for l in lines))

def read_in(k):
    out = []
    for l in open(os.path.join(HERE, "test_s13oddtop_%d_swipl.in" % k)).read().split("\n"):
        if l.startswith("="):
            cells = l[1:].split("\t")
            out.append((cells[0], [c for c in cells[1:] if c != ""], []))
        elif l.startswith("|"):
            out[-1][2].append(l[1:])
    return out

def norm(s, d, root):
    s = s.replace(d, "<dir>")
    s = s.replace(os.path.join(root, "lib", "swipl"), "<home>").replace(root, "<root>")
    s = re.sub(r"_[G_L]?\d+", "_N", s)
    return re.sub(r"0x[0-9a-f]+", "0xN", s)

# The stack collector: a backtrace prints a frame's argument as '<garbage_collected>' when swipl's collector happens to have run
# while the error was handled (C: pl-gc.c; with it off the same swipl prints the term, `toplevel_call(user:user: ...)`). When it
# runs is a matter of stack sizes, not of the language, so such a session is written again with the flag `gc` false.
NOGC = ["-g", "set_prolog_flag(gc,false)"]

def one(swipl, name, args, lines, d):
    res = one_run(swipl, name, args, lines, d)
    # unknown-54 shows the collector in another way: with a collected frame argument the backtrace term is ground, and
    # caller//1 (boot/messages.pl) then prints it as "prolog_stack/1: " in front of the message.
    if "<garbage_collected>" in res or name == "unknown-54":
        res = one_run(swipl, name, NOGC + args, lines, d)
    return res

def one_run(swipl, name, args, lines, d):
    text = lines
    if name.startswith("script"):
        cut = lines.index("#input")
        with open(os.path.join(d, "s.pl"), "w") as f:
            f.write("".join(l + "\n" for l in lines[1:cut]))
        text = lines[cut + 1:]
    env = {"HOME": d, "LANG": "C.UTF-8", "PATH": "/usr/bin:/bin", "TERM": "dumb"}
    try:
        p = subprocess.run([swipl] + BASE + args, input="".join(l + "\n" for l in text).encode(), cwd=d, env=env,
                           capture_output=True, timeout=20)
    except subprocess.TimeoutExpired:
        return "timeout"
    root = os.path.dirname(os.path.dirname(swipl))
    dec = lambda b: esc(norm(b.decode("utf-8", "replace"), d, root))
    return "%d\t%s\t%s" % (p.returncode, dec(p.stdout), dec(p.stderr))

def run(swipl):
    for k in range(1, len(GROUPS) + 1):
        rows = read_in(k)
        got = []
        for _ in range(2):
            with tempfile.TemporaryDirectory() as d:
                got.append(["%s\t%s" % (n, one(swipl, n, a, l, d)) for n, a, l in rows])
        bad = [i for i, (x, y) in enumerate(zip(*got)) if x != y]
        print(k, len(rows), "sessions; differ between the two runs:", [rows[i][0] for i in bad])
        for i, row in enumerate(got[0]):
            if i in bad:
                got[0][i] = rows[i][0] + "\tunstable"
        with open(os.path.join(HERE, "test_s13oddtop_%d_swipl.out" % k), "w") as f:
            f.write("".join(r + "\n" for r in got[0]))

if __name__ == "__main__":
    if sys.argv[1] == "in":
        write_in()
    else:
        run(sys.argv[2])
