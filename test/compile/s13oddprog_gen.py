# ORIGINAL: writes the generated programs of test_s13oddprog_*_swipl.jl (fixed seed); upstream has no such generator.
# Usage: python3 -I s13oddprog_gen.py <output directory>. It writes s13oddprog_<k>.pl for k in 1..10; the expected lines
# (test_s13oddprog_<k>_swipl.out) come from swipl 11.1.0 running s13oddprog_rows.pl over each of them (that file's header).
# Every program ends: the call graph is a DAG, and each recursion counts down.
import random
import sys

SEED = 20261230
CHUNKS = 10
LEFT_OUT = {1228}  # programs that are not written


class G:
    def __init__(self, rng, pre):
        self.r = rng
        self.pre = pre  # predicate name prefix
        self.clauses = []
        self.preds = []  # name/arity whose clauses the code row reads

    def add(self, *cl):
        self.clauses.extend(cl)

    def const(self):
        r = self.r
        return r.choice([
            "a", "b", "c", "[]", "'A b'", "f", "0", "1", "-1", "2", "17", "1.5", "-0.0", "1.0",
            "\"ab\"", "\"\"", "123456789012345678901234567890", "-9223372036854775808", "1r3", "-7r5",
        ])

    def term(self, depth, vs):
        r = self.r
        k = r.random()
        if depth <= 0 or k < 0.35:
            if vs and r.random() < 0.55:
                return r.choice(vs)
            if r.random() < 0.08:
                return "_"
            return self.const()
        if k < 0.55:
            return "f(%s)" % self.term(depth - 1, vs)
        if k < 0.7:
            return "g(%s,%s)" % (self.term(depth - 1, vs), self.term(depth - 1, vs))
        if k < 0.82:
            n = r.randint(1, 3)
            items = ",".join(self.term(depth - 1, vs) for _ in range(n))
            tail = "|" + r.choice(vs) if vs and r.random() < 0.35 else ""
            return "[%s%s]" % (items, tail)
        if k < 0.92:
            return "h(%s,%s,%s)" % tuple(self.term(depth - 1, vs) for _ in range(3))
        return self.const()

    def arith(self, depth, vs):
        r = self.r
        if depth <= 0 or r.random() < 0.4:
            if vs and r.random() < 0.3:
                return r.choice(vs)
            return r.choice(["0", "1", "2", "3", "-5", "7", "1.5", "100000000000000000000", "1r3",
                             "9223372036854775807", "pi", "e", "max_tagged_integer", "random_float_x",
                             "a", "\"a\"", "[1]", "inf", "nan"] if r.random() < 0.25 else
                            ["0", "1", "2", "3", "-5", "7", "100", "2.5"])
        op = r.choice(["+", "-", "*", "/", "//", "mod", "rem", "min", "max", "**", "^", ">>", "<<", "/\\", "xor", "div", "gcd"])
        if r.random() < 0.2:
            f = r.choice(["abs", "sign", "-", "float", "integer", "truncate", "msb", "sqrt", "succ_x", "cot", "\\"])
            return "%s(%s)" % (f, self.arith(depth - 1, vs))
        a, b = self.arith(depth - 1, vs), self.arith(depth - 1, vs)
        if op in ("**", "^", "<<"):
            b = r.choice(["0", "1", "2", "3", "-1", "10"])
        if op in ("min", "max", "gcd"):
            return "%s(%s,%s)" % (op, a, b)
        return "(%s %s %s)" % (a, op, b)

    def test(self, vs):
        r = self.r
        v = r.choice(vs)
        k = r.randrange(6)
        if k == 0:
            return "%s(%s)" % (r.choice(["var", "nonvar", "atom", "integer", "atomic", "callable", "is_list",
                                          "string", "number", "float", "rational", "compound", "ground"]), v)
        if k == 1:
            return "%s %s %s" % (v, r.choice(["==", "\\==", "=@=", "\\=@=", "@<", "@=<", "@>", "\\="]), self.term(2, vs))
        if k == 2:
            return "%s = %s" % (v, self.term(2, vs))
        if k == 3:
            return "%s %s %s" % (self.arith(1, vs), r.choice(["<", ">", "=<", ">=", "=:=", "=\\="]), self.arith(1, vs))
        if k == 4:
            return "%s is %s" % (v, self.arith(2, vs))
        return "compare(%s, %s, %s)" % (v, r.choice(vs), self.term(1, vs))

    def facts(self, name, n):
        r = self.r
        keys = ["a", "b", "c", "1", "2", "1.0", "\"ab\"", "[]", "[x]", "f(a)", "f(b)", "f(f(c))", "g(a,b)", "123456789012345678901234567890", "1r3"]
        cls = []
        for _ in range(n):
            a = r.choice(keys + ["_", "f(X)", "[X|_]", "g(X,X)"])
            b = r.choice(keys + ["_", "Y"])
            if r.random() < 0.3:
                body = r.choice([" :- !", " :- true", " :- fail", " :- var(X)", " :- nonvar(X)"])
                if "X" not in a and "X" in body:
                    a = "X"
            else:
                body = ""
            cls.append("%s(%s,%s)%s." % (name, a, b, body))
        self.add(*cls)
        self.preds.append((name, 2))

    def goal(self, depth, vs, q):
        r = self.r
        if depth <= 0:
            k = r.randrange(10)
            if k < 3:
                return "%s(%s,%s)" % (q, r.choice(vs + ["a", "f(a)", "1", "_"]), r.choice(vs + ["_"]))
            if k == 3:
                return "!"
            if k == 4:
                return r.choice(["true", "fail", "true"])
            if k == 5:
                return "%s = %s" % (r.choice(vs), self.term(2, vs))
            return self.test(vs)
        k = r.randrange(20)
        s = lambda: self.goal(depth - 1, vs, q)
        if k < 5:
            return "(%s, %s)" % (s(), s())
        if k < 7:
            return "(%s ; %s)" % (s(), s())
        if k < 9:
            return "(%s -> %s ; %s)" % (s(), s(), s())
        if k == 9:
            return "(%s *-> %s ; %s)" % (s(), s(), s())
        if k == 10:
            return "(%s -> %s)" % (s(), s())
        if k == 11:
            return "\\+ %s" % self.paren(s())
        if k == 12:
            return "call(%s)" % self.paren(s())
        if k == 13:
            return "findall(%s, %s, %s)" % (r.choice(vs), self.paren(s()), r.choice(vs + ["L"]))
        if k == 14:
            return "catch(%s, %s, %s)" % (self.paren(s()), r.choice(["_", "E", "ball(E)", "error(E,_)"]), self.paren(s()))
        if k == 15:
            return r.choice(["call(%s, %s, %s)" % (q, r.choice(vs), r.choice(vs)),
                             "call((%s(%s,_), !))" % (q, r.choice(vs)),
                             "call(',', %s(%s,_), !)" % (q, r.choice(vs)),
                             "call(;, %s(%s,_), true)" % (q, r.choice(vs)),
                             "call(->, %s(%s,_), true)" % (q, r.choice(vs)),
                             "(G%d = (%s, !), call(G%d))" % (depth, self.atomgoal(vs, q), depth),
                             "once(%s)" % self.paren(s()),
                             "forall(%s, %s)" % (self.atomgoal(vs, q), self.paren(s())),
                             "ignore(%s)" % self.paren(s()),
                             "call((fail ; !, %s))" % self.atomgoal(vs, q)])
        if k == 16:
            return "throw(%s)" % r.choice(["ball(%s)" % r.choice(vs), "oops", "ball(_)", r.choice(vs)])
        if k == 17:
            return "(%s ; !, %s)" % (s(), s())
        return "%s(%s,%s)" % (q, r.choice(vs), r.choice(vs + ["_"]))

    def atomgoal(self, vs, q):
        return "%s(%s,%s)" % (q, self.r.choice(vs), self.r.choice(vs + ["_"]))

    def paren(self, g):
        return "(%s)" % g

    def head_args(self, vs, n):
        return ",".join(self.term(2, vs) if self.r.random() < 0.5 else self.r.choice(vs) for _ in range(n))


def p_random(g, opt):
    r = g.r
    p, q = g.pre, g.pre + "_q"
    vs = ["A", "B", "C"]
    g.facts(q, r.randint(2, 4))
    for _ in range(r.randint(1, 3)):
        body = g.goal(r.randint(1, 3), vs, q)
        if r.random() < 0.3:
            body = "%s = %s, %s" % (r.choice(vs), g.term(3, vs), body)
        g.add("%s(%s) :- %s." % (p, g.head_args(vs, 2), body))
    g.preds.append((p, 2))
    return "%s(X,Y)" % p, "[X,Y]"


def p_index(g, opt):
    r = g.r
    p, q = g.pre, g.pre + "_q"
    g.facts(q, r.randint(3, 6))
    shapes = ["a", "b", "1", "1.0", "\"ab\"", "[]", "[H|T]", "f(a)", "f(b)", "f(f(X))", "f(X)", "g(a,X)", "g(X,b)",
              "123456789012345678901234567890", "1r3", "X", "[a]", "[a,b|T]", "h(a,b,c)", "h(_,_,d)"]
    for i in range(r.randint(2, 5)):
        g.add("%s(%s,%s,%d)%s." % (p, r.choice(shapes), r.choice(shapes + ["_"]), i,
                                    r.choice(["", "", "", " :- !", " :- true", " :- %s(a,_)" % q])))
    g.preds.append((p, 3))
    call = r.choice(["%s(K,V,I)" % p, "%s(%s,V,I)", "%s(K,%s,I)", "%s(%s,%s,I)"])
    args = tuple(r.choice(["a", "b", "1", "1.0", "\"ab\"", "[]", "[a]", "f(a)", "f(Z)", "f(f(c))", "g(a,Z)", "[a,b,c]", "h(Z,b,d)", "1r3", "c"])
                 for _ in range(call.count("%s") - (1 if call.startswith("%s") else 0)))
    if call.count("%s") > 1:
        call = call % ((p,) + args)
    return call, "[K,V,I,Z]"


def p_head(g, opt):
    r = g.r
    p = g.pre
    vs = ["A", "B", "C"]
    for _ in range(r.randint(2, 3)):
        t1 = g.term(3, vs)
        t2 = g.term(3, vs)
        t3 = r.choice(vs)
        body = []
        for _ in range(r.randint(1, 3)):
            body.append("%s = %s" % (r.choice(["X", "Y", "A"]), g.term(2, vs)))
        if r.random() < 0.6:
            body.insert(r.randrange(len(body) + 1), g.test(vs))
        if r.random() < 0.3:
            body.insert(r.randrange(len(body) + 1), "!")
        g.add("%s(X,Y,%s) :- %s." % (p, t3 if r.random() < 0.7 else t1 if r.random() < 0.5 else t2, ", ".join(body)))
    g.preds.append((p, 3))
    a1 = r.choice(["X", g.term(2, []), "f(U)", "[U|W]"])
    a2 = r.choice(["Y", g.term(2, []), "g(U,W)"])
    return "%s(%s,%s,Z)" % (p, a1, a2), "[%s,%s,Z,U,W]" % (a1, a2)


def p_arith(g, opt):
    r = g.r
    p = g.pre
    vs = ["A", "B"]
    for i in range(r.randint(2, 4)):
        body = "R is %s" % g.arith(3, vs)
        k = r.random()
        if k < 0.25:
            body = "%s %s %s, %s" % (g.arith(2, vs), r.choice(["<", ">", "=:=", "=<"]), g.arith(2, vs), body)
        elif k < 0.4:
            body = "catch(%s, error(E,C), R = caught(E,C))" % body
        elif k < 0.5:
            body = "succ_or_zero(%s), %s" % (r.choice(vs), body) if False else "( %s -> true ; R = no )" % body
        elif k < 0.6:
            body = "C = %s, D is C + 1, %s, R2 = D" % (g.arith(1, vs), body)
        elif k < 0.7:
            body = "%s, R == R, T is R" % body
        g.add("%s(%d,A,B,R) :- %s." % (p, i, body))
    g.preds.append((p, 4))
    return "%s(N,%s,%s,R)" % (p, r.choice(["1", "3", "2.5", "-7", "100000000000000000000", "1r3", "a", "_"]),
                              r.choice(["0", "2", "-1", "0.0", "5"])), "[N,R]"


def p_ssu(g, opt, ques):
    r = g.r
    p, q = g.pre, g.pre + "_q"
    vs = ["A", "B"]
    g.facts(q, 2)
    shapes = ["a", "b", "1", "1.0", "\"ab\"", "[]", "[H|T]", "f(X)", "f(a)", "g(X,X)", "g(X,Y)", "X", "_"]
    for _ in range(r.randint(2, 4)):
        h = "%s(%s,%s,R)" % (p, r.choice(shapes), r.choice(["Z", "K", "_", "a"]))
        guard = r.choice(["", "", ", integer(X)", ", X == a", ", nonvar(X)", ", X = Y", ", X \\== Y", ", q_g(X)",
                           ", %s(X,_)" % q, ", X > 0", ", !", ", (X == a ; X == b)"])
        guard = guard.replace("q_g(X)", "atom(X)")
        body = r.choice(["R = yes", "R = X", "fail", "true", "!, R = c", "%s(X,R)" % q, "R = f(X,Y)",
                          "(R = 1 ; R = 2)", "R = H-T", "throw(ball(X))"])
        if ques and r.random() < 0.6:
            left = "(%s, %s)" % (h, guard[2:]) if guard else h
            g.add("?=>(%s, (%s))." % (left, body))
        else:
            g.add("%s%s => %s." % (h, guard, body))
    g.preds.append((p, 3))
    a = r.choice(["a", "b", "1", "1.0", "\"ab\"", "[]", "[1,2]", "f(a)", "f(Z)", "g(1,1)", "g(1,2)", "g(Z,W)", "Z", "7"])
    return "%s(%s,K,R)" % (p, a), "[%s,K,R,Z,W]" % a


def p_exc(g, opt):
    r = g.r
    p, q = g.pre, g.pre + "_q"
    vs = ["A", "B"]
    g.facts(q, 3)
    srcs = ["throw(ball(A))", "A is B + a", "atom_length(A, B)", "undefined_%s_x" % p, "arg(x, A, B)", "B is 1/0",
            "throw(_)", "functor(A, B, 3)", "%s(A,B)" % q, "call(A)", "call((A, B))", "must_be(integer, A)",
            "atom_codes(A, B)", "A =.. B", "msort(A, B)", "throw(f(A,B,_))", "assertz(atom_length(x,y))",
            "A = f(B), throw(A)", "length(A, a)", "number_codes(A, \"3x\")", "succ(A, 0)"]
    g.add("%s_t(A,B) :- %s." % (p, r.choice(srcs)))
    g.add("%s_t(A,B) :- %s, %s." % (p, r.choice(["true", "A = 1", "B = x", "%s(A,B)" % q]), r.choice(srcs)))
    catcher = r.choice(["E", "ball(E)", "error(E,_)", "error(E, context(C,_))", "f(E,_,_)", "nomatch"])
    how = r.choice([
        "catch(%s_t(X,Y), %s, true)" % (p, catcher),
        "catch(catch(%s_t(X,Y), %s, throw(again(%s))), again(Z), true)" % (p, catcher, "x"),
        "catch((%s_t(X,Y), fail ; X = after), %s, true)" % (p, catcher),
        "catch(findall(X-Y, %s_t(X,Y), L), E, true)" % p,
        "catch(\\+ %s_t(X,Y), E, true)" % p,
    ])
    g.add("%s(X,Y,E,C,L,Z) :- %s." % (p, how))
    g.preds.extend([(p, 6), (p + "_t", 2)])
    return "%s(X,Y,E,C,L,Z)" % p, "[X,Y,E,C,L,Z]"


def p_cleanup(g, opt):
    r = g.r
    p, q = g.pre, g.pre + "_q"
    g.facts(q, r.randint(1, 3))
    goal = r.choice(["true", "fail", "%s(_,X)" % q, "%s(a,X)" % q, "throw(ball(x))", "member(X,[1,2,3])", "X = 1", "!",
                     "(X = 1 ; X = 2)", "(X = 1 ; throw(two))"])
    clean = r.choice(["true", "fail", "nb_setval(%s_v, done)" % p, "throw(from_cleanup)", "Z = bound", "writeq_x = writeq_x", "!"])
    catcher = r.choice(["C", "exit", "fail", "!", "exception(Ex)", "external_exception(Ex)", "_"])
    after = r.choice(["true", "!", "fail", "throw(after)", "X == 1", "true, !", "X > 1"])
    wrap = "setup_call_catcher_cleanup(S = set, %s, %s, %s)" % (goal, catcher, clean)
    if r.random() < 0.3:
        wrap = "setup_call_cleanup(S = set, %s, %s)" % (goal, clean)
    g.add("%s_i(X,S,C,Ex,Z) :- %s, %s." % (p, wrap, after))
    g.add("%s_i(last,_,_,_,_)." % p)
    way = r.choice([
        "catch(%s_i(X,S,C,Ex,Z), B, true)",
        "catch(findall(X-S-C-Z, %s_i(X,S,C,Ex,Z), L), B, true)",
        "catch(once(%s_i(X,S,C,Ex,Z)), B, true)",
        "catch((%s_i(X,S,C,Ex,Z), !), B, true)",
        "catch((%s_i(X,S,C,Ex,Z) -> true ; true), B, true)",
    ]) % p
    g.add("%s(X,S,C,Ex,Z,L,B) :- %s." % (p, way))
    g.preds.extend([(p, 7), (p + "_i", 5)])
    return "%s(X,S,C,Ex,Z,L,B)" % p, "[X,S,C,Ex,Z,L,B]"


def p_luv(g, opt):
    r = g.r
    p = g.pre
    d = p + "_d"
    g.add(":- dynamic %s/1." % d, *["%s(%d)." % (d, i) for i in range(r.randint(1, 4))])
    act = lambda: r.choice(["assertz(%s(9))" % d, "asserta(%s(8))" % d, "retract(%s(X))" % d, "retract(%s(0))" % d,
                             "retract(%s(1))" % d, "retractall(%s(_))" % d, "retract(%s(2))" % d, "assertz((%s(7) :- true))" % d,
                             "ignore(retract(%s(3)))" % d, "abolish(%s/1)" % d, "true"])
    k = r.randrange(4)
    if k == 0:
        g.add("%s(L,M) :- findall(X, (%s(X), %s, %s), L), findall(Y, %s(Y), M)." % (p, d, act(), act(), d))
    elif k == 1:
        g.add("%s_w(0) :- !." % p,
              "%s_w(N) :- ( %s(_), %s, fail ; true ), M is N - 1, %s_w(M)." % (p, d, act(), p),
              "%s(L,M) :- %s_w(2), findall(Y, %s(Y), L), M = x." % (p, p, d))
    elif k == 2:
        g.add("%s(L,M) :- findall(R-X, (clause(%s(X), true, R0), %s, (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, %s(Y), M)." % (p, d, act(), d))
    else:
        g.add("%s(X,M) :- %s(X), %s, findall(Y, %s(Y), M)." % (p, d, act(), d))
    g.preds.append((p, 2))
    return "%s(L,M)" % p, "[L,M]"


def p_tabled(g, opt):
    r = g.r
    p = g.pre
    e, t = p + "_e", p + "_t"
    nodes = ["a", "b", "c", "d"][: r.randint(2, 4)]
    edges = sorted(set((r.choice(nodes), r.choice(nodes)) for _ in range(r.randint(2, 6))))
    g.add(*["%s(%s,%s,%d)." % (e, a, b, r.randint(1, 5)) for a, b in edges])
    g.preds.append((e, 3))
    k = r.randrange(4)
    if k == 0:  # variant
        g.add(":- table %s/2." % t)
        g.add(r.choice(["%s(X,Y) :- %s(X,Y,_)." % (t, e), "%s(X,X) :- %s(X,_,_)." % (t, e)]))
        g.add(r.choice([
            "%s(X,Y) :- %s(X,Z), %s(Z,Y,_)." % (t, t, e),
            "%s(X,Y) :- %s(X,Z,_), %s(Z,Y)." % (t, e, t),
            "%s(X,Y) :- %s(X,Z), %s(Z,Y)." % (t, t, t)]))
        q = r.choice(["%s(a,Y)", "%s(X,Y)", "%s(X,b)", "%s(a,a)", "%s(X,X)"]) % t
        g.add("%s(X,Y,L) :- %s = G, findall(G, G, L0), sort(L0, L), ( G = %s(X,Y) -> true )." % (p, q, t) if False else
              "%s(L) :- findall(X-Y, (%s(X,Y)), L0), sort(L0, L)." % (p, t))
        g.add("%s_c(X,Y) :- %s." % (p, q.replace("X", "X").replace("Y", "Y")))
        g.preds.append((p, 1))
        return "(%s(L), findall(X-Y, %s_c(X,Y), M0), sort(M0,M))" % (p, p), "[L,M]"
    if k == 1:  # subsumptive
        g.add(":- table %s/2 as subsumptive." % t)
        g.add("%s(X,Y) :- %s(X,Y,_)." % (t, e), "%s(X,Y) :- %s(X,Z,_), %s(Z,Y)." % (t, e, t))
        first = r.choice(["%s(_,_)", "%s(a,_)", "%s(_,b)"]) % t
        second = r.choice(["%s(a,Y)", "%s(a,b)", "%s(Y,Y)", "%s(b,Y)"]) % t
        g.add("%s(L,M) :- findall(x, %s, L), findall(Y, %s, M0), sort(M0, M)." % (p, first, second))
        g.preds.append((p, 2))
        return "%s(L,M)" % p, "[L,M]"
    if k == 2:  # well founded
        g.add(":- table %s/1, %s_u/1." % (t, p))
        g.add("%s(X) :- %s(X,Y,_), tnot(%s(Y))." % (t, e, t))
        if r.random() < 0.5:
            g.add("%s_u(X) :- member(X,[a,b]), tnot(%s_u(X))." % (p, p))
        else:
            g.add("%s_u(a) :- tnot(%s_u(b))." % (p, p), "%s_u(b) :- tnot(%s_u(a))." % (p, p), "%s_u(c) :- %s." % (p, r.choice(["true", "fail", "tnot(%s_u(a))" % p, "undefined"])))
        g.add("%s(X,T) :- member(X,[a,b,c,d]), call_delays(%s(X), D), ( D == true -> T = true ; T = undefined ) ." % (p, r.choice([t, p + "_u"])))
        g.preds.append((p, 2))
        return "%s(X,T)" % p, "[X,T]"
    # mode directed
    mode = r.choice(["min", "max", "first", "last", "lattice(shortest/3)", "-", "+"])
    g.add(":- table %s(+,+,%s)." % (t, mode))
    if mode.startswith("lattice"):
        g.add("shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).")
    g.add("%s(X,Y,D) :- %s(X,Y,D)." % (t, e))
    if mode in ("min", "lattice(shortest/3)", "first", "-"):
        g.add("%s(X,Y,D) :- %s(X,Z,D1), %s(Z,Y,D2), D is D1+D2." % (t, t, e))
    g.add("%s(L) :- findall(X-Y-D, %s(X,Y,D), L0), msort(L0, L)." % (p, t))
    g.preds.append((p, 1))
    return "%s(L)" % p, "[L]"


def p_global(g, opt):
    r = g.r
    p = g.pre
    k = lambda: p + r.choice(["_k", "_k2"])
    op = lambda v: r.choice([
        "nb_setval(%s, %s)" % (k(), g.term(2, [v])), "b_setval(%s, %s)" % (k(), g.term(2, [v])), "nb_getval(%s, %s)" % (k(), v),
        "b_getval(%s, %s)" % (k(), v), "nb_current(%s, %s)" % (k(), v), "%s = %s" % (v, g.const()),
        "( nb_setval(%s, f(%s)), fail ; true )" % (k(), v), "( b_setval(%s, f(%s)), fail ; true )" % (k(), v),
        "nb_delete(%s)" % k()])
    body = ", ".join(op(v) for v in ["A", "B", "C", "A"][: r.randint(3, 4)])
    g.add("%s(A,B,C) :- catch((%s), error(E,_), C = e(E))." % (p, body))
    g.add("%s(x,y,z)." % p)
    g.preds.append((p, 3))
    return "%s(A,B,C)" % p, "[A,B,C]"


def p_shift(g, opt):
    r = g.r
    p = g.pre
    g.add("%s_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true )." % p,
          "%s_w(_) :- %s." % (p, r.choice(["true", "shift(end)", "fail", "throw(end)"])))
    ans = r.choice(["R = go", "R = stop", "( X == 2 -> R = stop ; R = go )", "true", "fail"])
    g.add("%s_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> %s, Out = [X|O], %s_h(K, O) ; Out = [B|O], %s_h(K, O) )." % (p, ans, p, p))
    items = r.choice(["[1,2,3]", "[2,1]", "[]", "[a,f(B),a]", "[1,2,3,4]"])
    way = r.choice(["%s_h(%s_w(%s), O)", "findall(x, %s_h(%s_w(%s), O), Os)", "(%s_h(%s_w(%s), O), !)",
                    "catch(%s_h(%s_w(%s), O), E, true)"]) % (p, p, items)
    g.add("%s(O,Os,E,B) :- %s." % (p, way))
    g.preds.extend([(p, 4), (p + "_w", 1), (p + "_h", 2)])
    return "%s(O,Os,E,B)" % p, "[O,Os,E,B]"


def p_flags(g, opt):
    r = g.r
    p = g.pre
    if r.random() < 0.5:
        v = r.choice(["codes", "chars", "atom", "string"])
        g.add(":- set_prolog_flag(double_quotes, %s)." % v,
              "%s(\"ab\", X) :- X = \"cd\"." % p, "%s(X, Y) :- X = f(\"\"), Y = [\"a\"|\"b\"]." % p,
              ":- set_prolog_flag(double_quotes, codes).", ":- set_prolog_flag(double_quotes, string).")
        g.preds.append((p, 2))
        return "%s(A,B)" % p, "[A,B]"
    v = r.choice(["true", "error", "false"])
    g.add("%s_t(X,Y) :- %s." % (p, r.choice(["X = f(Y), Y = g(X)", "X = f(X)", "Y = X, X = [a|Y]", "f(X,Y) = f(g(Y),1)",
                                               "unify_with_occurs_check(X, f(Y))", "X = f(Y), Y \\= X"])))
    g.add("%s(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, %s), "
          "( catch(%s_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), "
          "set_prolog_flag(occurs_check, O)." % (p, v, p))
    g.preds.extend([(p, 2), (p + "_t", 2)])
    return "%s(R,E)" % p, "[R,E]"


PLAN = [("random", 1300), ("index", 320), ("head", 200), ("arith", 260), ("ssu", 180), ("qssu", 70), ("exc", 160),
        ("cleanup", 140), ("luv", 130), ("tabled", 320), ("global", 90), ("shift", 90), ("flags", 40)]
KINDS = {"random": p_random, "index": p_index, "head": p_head, "arith": p_arith,
         "ssu": lambda g, o: p_ssu(g, o, False), "qssu": lambda g, o: p_ssu(g, o, True), "exc": p_exc,
         "cleanup": p_cleanup, "luv": p_luv, "tabled": p_tabled, "global": p_global, "shift": p_shift, "flags": p_flags}


def main(out):
    rng = random.Random(SEED)
    plan = [k for k, n in PLAN for _ in range(n)]
    rng.shuffle(plan)
    per = (len(plan) + CHUNKS - 1) // CHUNKS
    for c in range(CHUNKS):
        lines = ["%% ORIGINAL: generated programs of test_s13oddprog_%d_swipl.jl (written by s13oddprog_gen.py, seed %d)." % (c + 1, SEED),
                 ":- style_check(-singleton).", ":- style_check(-discontiguous)."]
        for n in range(c * per, min((c + 1) * per, len(plan))):
            opt = rng.random() < 0.5
            if n in LEFT_OUT:
                continue
            g = G(random.Random(SEED * 100003 + n), "p%d" % n)
            goal, vars_ = KINDS[plan[n]](g, opt)
            preds = ",".join("%s/%d" % x for x in g.preds)
            lines.append("")
            lines.append(":- set_prolog_flag(optimise, %s)." % ("true" if opt else "false"))
            lines.extend(g.clauses)
            lines.append("sodp_prog(%d, %s, %s, %s, [%s])." % (n, plan[n], vars_, goal, preds))
        with open("%s/s13oddprog_%d.pl" % (out, c + 1), "w") as f:
            f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main(sys.argv[1])
