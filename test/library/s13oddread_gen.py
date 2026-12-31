# ORIGINAL: no swipl-devel counterpart — writes the rows of test/library/test_s13oddread_*_swipl.jl.
# Fixed seed: `python3 -I s13oddread_gen.py DIR` writes s13oddread_rows_1..8.pl into DIR. The expected lines are
# swipl 11.1.0's: `swipl -q -f none -F none s13oddread.pl s13oddread_rows_K.pl -g 'main(1),halt'`.
import random
import re
import sys

R = random.Random(20261230)
ch = R.choice


def chance(p):
    return R.random() < p


# ---------------------------------------------------------------- texts to read
def digits(base="0123456789", n=3):
    return "".join(ch(base) for _ in range(R.randint(1, n)))


def number():
    k = R.randrange(9)
    if k == 0:
        return digits() + ch(["", "", "a", "_", "e", "E", "e+", ".e1", "'"])
    if k == 1:
        return ch(["0x", "0o", "0b", "0X", "16'", "36'", "2'", "37'", "1'", "8'"]) + digits("0123456789abcdefzABZ_ ", 4)
    if k == 2:
        esc = ch(["a", "b", "c", "d", "e", "f", "n", "r", "s", "t", "v", "z", "0", "\\", "'", '"', "`", "x41\\",
                  "x41", "101\\", "101", "u0041", "u41", "U00000041", "U110000", "\n", " ", "q", "x\\", "8\\"])
        return "0'" + ch(["a", "'", "''", " ", "\\" + esc, "\\" + esc, "\t", "\n", "é", "𝔸", "(", "_", "0"]) + ch(["", "", "a", "'"])
    if k == 3:
        sep = ch(["_", " ", "__", "_ ", " _", "_/**/", "_\n", "_/*x*/ ", "  ", " \n"])
        return digits() + sep + digits() + (sep + digits() if chance(0.3) else "")
    if k == 4:
        return ch(["", "-"]) + digits() + ch(["r", "r", "R"]) + ch([digits(), "0", "-1", "", "1r2"])
    if k == 5:
        return digits() + ch([".", ".", ". "]) + digits() + ch(["", "", "Inf", "NaN", "e10", "e+10", "e-10", "e400",
                                                              "e-400", "E5", "e", "e+", "r3", ".5", "_000", "INF", "nan"])
    if k == 6:
        return ch(["1.0Inf", "-1.0Inf", "1.5NaN", "1.0NaN", "2.0Inf", "1.0e10Inf", "1.5e1NaN", "inf", "nan", "infinite",
                   "1Inf", "1.0inf", "+1.0Inf", "- 1.0Inf", "0.5NaN", "1.999999999999999999999NaN"])
    if k == 7:
        return ch(["9223372036854775807", "-9223372036854775808", "9223372036854775808", "1" * 40, "0'\\x110000\\",
                   "1.7976931348623157e308", "1.8e308", "4.9e-324", "2.0e-325", "-0.0", "- 1", "-  1.5", "+1", "+ 1",
                   "-/**/1", "-(1)", "- (1)", "-(-(1))", "1 - -1", "1- -1", "1 -1", "a- - 1", "- a", "-0'a", "-0x1F"])
    return ch(["-", "+", "- ", "\\"]) + number()


def qchar(q):
    k = R.randrange(10)
    if k < 3:
        return ch("abcXYZ019 _+-.,()[]{}|%/*#$&:;=<>?@^~!é€λ日𝔸")
    if k == 3:
        return q + q
    if k == 4:
        return ch(["\n", "\t", "\r\n", "\x01", "\x7f", "\u200b", "\u2028", "\u00a0"])
    if k == 5:
        return ch([x for x in ["'", '"', "`"] if x != q])
    return "\\" + ch(["a", "b", "c   \n  x", "c x", "c", "\n   ", "\n", "e", "f", "n", "r", "s", "t", "v", "z", "0\\", "0",
                      "\\", "'", '"', "`", "x41\\", "x41", "x\\", "xG\\", "x110000\\", "xD800\\", "101\\", "101", "1234567\\",
                      "8\\", "u0041", "u004", "uD800", "U0001D538", "U00110000", "u00e9", " ", "?", "%", "N", "377\\",
                      "x0\\", "400\\"])


def quoted():
    q = ch(["'", "'", '"', '"', "`"])
    body = "".join(qchar(q) for _ in range(R.randrange(5)))
    end = q if chance(0.93) else ""
    return q + body + end + (ch(["", "", "(a)", " (a)", "a", "'", '"']) if chance(0.2) else "")


def variable():
    return ch(["_", "_A", "A", "B", "Xs", "_G1", "_123", "Åx", "Ωmega", "_é", "Ab_1", "__", "A", "_A", "B"])


def plain_atom():
    return ch(["a", "b", "f", "foo", "aB_1", "é", "λx", "日本", "xʰ", "a²", "[]", "{}", "!", ";", "|", ",", "'$VAR'",
               "'A b'", "''", "++>", ".", "..", "=..", "#", "$", "\\", "/*", "⊕", "≤≥", "→", "§", "°", "·", "×", "÷",
               "¬", "±", "•", "…", "a·b", "ǅ", "ª", "µ", "ß", "١", "Ⅻ", "️"])


OPS = [":-", "-->", "?-", "dynamic", "discontiguous", ";", "|", "->", "*->", ",", "\\+", "=", "\\=", "==", "\\==", "@<",
       "=..", "is", "=:=", "<", "=<", "+", "-", "/\\", "\\/", "xor", "*", "/", "//", "rem", "mod", "div", "<<", ">>", "**",
       "^", "\\", "$", "::=", ":=", "as", ">:<", ":<", ".", "table", "initialization", "meta_predicate", "public",
       "thread_local", "module_transparent", "multifile", "volatile", "non_terminal", "=>", "::", "rdiv", "?"]


def atomic():
    k = R.randrange(12)
    if k < 2:
        return number()
    if k < 4:
        return quoted()
    if k < 6:
        return variable()
    if k < 8:
        return ch(OPS)
    return plain_atom()


def sp():
    return ch(["", "", "", " ", " ", "\n", " /*c*/ ", "%c\n", "/* /* n */ */", "\t"])


def expr(d):
    if d <= 0:
        return atomic()
    k = R.randrange(14)
    s = sp
    if k == 0:
        return expr(d - 1) + s() + ch(OPS) + s() + expr(d - 1)
    if k == 1:
        return ch(OPS) + ch([" ", " ", "", "  "]) + expr(d - 1)
    if k == 2:
        return ch(OPS + [plain_atom(), variable(), quoted()]) + ch(["(", "(", "(", " (", "/**/(", "\n("]) + args(d - 1) + ")"
    if k == 3:
        return "(" + s() + expr(d - 1) + s() + ")"
    if k == 4:
        tail = ch(["", "", "|" + expr(d - 1), "|", ",", "|a|b", "|a,b", "||a"])
        return "[" + s() + (args(d - 1) if chance(0.85) else "") + tail + s() + "]"
    if k == 5:
        return "{" + s() + (expr(d - 1) if chance(0.85) else "") + s() + "}"
    if k == 6:
        tag = ch(["t", "T", "_", "'a b'", "point", "1", "\"s\"", "f(a)", "[]", "#"])
        kv = ",".join(ch(["a", "b", "1", "a", "K", "'x y'", "1.5", "f(a)"]) + s() + ch([":", ":", "-", "=", ""]) + s() + expr(d - 1)
                      for _ in range(R.randrange(3)))
        return tag + ch(["{", "{", "{", " {"]) + kv + "}"
    if k == 7:
        return ch(OPS) + s() + ch(OPS)
    if k == 8:
        return expr(d - 1) + s() + ch(OPS)
    if k == 9:
        return ch(["- ", "-", "+", "+ ", "\\+ ", "\\+", "- - ", "-(-", "- (", "-("]) + expr(d - 1) + ch(["", "", ")"])
    if k == 10:
        return ch(["f(,)", "f(a,)", "f(,a)", "f()", "[,]", "[a,,b]", "(,)", "a,,b", "f(|)", "(|)", "[|]", "{|}", "{,}",
                   "f(a|b)", "(a|b)", "[a|b|c]", "a|b", "(a", "a)", "[a", "a]", "{a", "a}", "f(a", "a b", "a B", "A(x)",
                   "a.b", "M.f(x)", "X = t{a:1}.a", "- - -", "= = =", "\\+ (a,b)", "f(:- a)", "f((:- a))", "f(a :- b, c)",
                   "[a :- b]", "{a :- b}", "f(a;b)", "f(a->b)", "f(dynamic)", "dynamic a, b", "- (-)", "-(-)-(-)",
                   "f(- , +)", "f(* , *)", "[*|*]", "a = \\+", "\\+ = a", "f(,, a)", "p :- !", "0''", "0'''", "'a'(b)"])
    if k == 11:
        return quoted() + s() + quoted()
    return atomic()


def args(d):
    return ("," + sp()).join(expr(d) for _ in range(R.choice([1, 1, 1, 2, 2, 3])))


def end():
    if chance(0.7):
        return "."
    return ch([". ", ".\n", ".%", ".% c", "", "", " .", ". x.", ".)", "..", " . ", "./*c*/", ".\t", " %", " /*", " /* x",
               "./**/ y.", ".\n\nb.", " \n.", ". .", "/**/.", ".a", "%.\n."])


def text():
    t = sp() + expr(R.choice([0, 1, 1, 2, 2, 2, 3, 3])) + end()
    if chance(0.06) and len(t) > 2:
        i = R.randrange(len(t))
        t = t[:i] + ch(["", ")", "(", "'", "\"", ",", "|", "`", "]", "0'", "\\", "%", "/*"]) + t[i + R.randrange(2):]
    return t


FLAGSETS = (
    [[f"f(double_quotes,{v})"] for v in ["codes", "chars", "atom", "string"]]
    + [[f"f(back_quotes,{v})"] for v in ["codes", "string", "symbol_char"]]
    + [[f"f(rational_syntax,{v})"] for v in ["natural", "compatibility"]]
    + [["f(prefer_rationals,true)"], ["f(var_prefix,true)"], ["f(iso,true)"], ["f(character_escapes,false)"],
       ["f(occurs_check,true)"], ["f(double_quotes,codes)", "f(back_quotes,symbol_char)"],
       ["o(200,xfy,'++>')"], ["o(700,xf,'!')"], ["o(900,fy,neg)", "o(100,yf,'?')"], ["o(9,fx,@)", "o(200,xfx,@)"],
       ["o(1200,xfx,'~>')"], ["o(400,yfx,foo)", "o(200,fy,foo)"], ["o(1001,xfy,'|')"], ["o(0,yfx,+)"],
       ["o(999,fx,a)", "o(1,yf,b)"], ["o(700,xfx,f)", "o(700,fx,p)", "o(700,xf,q)"], ["o(200,xfy,'{}')"],
       ["o(200,xfy,'[]')"], ["o(100,fx,$)", "o(100,xfx,'.')"]]
)

FLAG_TEXTS = ["\"ab\\x41\\\".", "`a b`.", "1r3.", "-2r4.", "[1r3, \"\", ``].", "Ab_c = _d.", "a ++> b ++> c.", "- 1 !.",
              "neg neg a ?.", "@ a @ b.", "a ~> b.", "a foo foo b.", "'\\n'.", "0'\\\\.", "f(a|b).", "a b.", "p a q.",
              "x f y f z.", "[a {} b].", "a [] b.", "$ a.", "a.b.", "1 000.", "0'a.", "\"a\" \"b\".", "- (-(1)).",
              "'a\\\\b'.", "{a}.", "f(\"x\", 'y', `z`).", "0'' ."]


def codes(s):
    return "[" + ",".join(str(ord(c)) for c in s) + "]"


def read_row():
    if chance(0.82):
        return f"rd([],{codes(text())})"
    env = ch(FLAGSETS)
    t = ch(FLAG_TEXTS) if chance(0.4) else text()
    return f"rd([{','.join(env)}],{codes(t)})"


# ---------------------------------------------------------------- terms to write
def qa(s):
    out = "'"
    for c in s:
        if c == "'" or c == "\\":
            out += "\\" + c
        elif 32 <= ord(c) < 127:
            out += c
        else:
            out += "\\x%x\\" % ord(c)
    return out + "'"


ATOMS = ["a", "foo", "[]", "{}", "|", ",", ";", "!", "", " ", "a b", "A", "_x", "Åx", "é", "λ", "日本", "𝔸", "1a", "aB",
         "+", "-", "*", "=", ":-", "?-", "-->", "->", "\\+", "\\", "dynamic", "is", "mod", "$", "$VAR", "$V", ".", "..",
         "=..", "/*", "*/", "%", "'", '"', "`", "a'b", "a\nb", "a\tb", "\x01", "\x7f", "\u00a0", "\u200b", "\u2028",
         "\ufeff", "a\u0301", "\u0301", "°", "§", "·", "→", "⊕", "≤", "€", "ǅ", "ª", "١", "Ⅻ", "xʰ", "a²", "(", ")",
         "[", "]", "{", "}", "#", "a.b", ".a", "fy", "yf", "++", "- -", "+1", "-1", "pfoo", "end_of_file", "?", "as", "^"]
UOPS = ["-", "+", "\\+", "\\", "$", "dynamic", "?-", ":-", "table", "discontiguous", "multifile", "?", "neg", "!"]
BOPS = [":-", "-->", ";", "|", "->", "*->", ",", "=", "\\=", "==", "=..", "is", "<", "+", "-", "*", "/", "//", "mod",
        "**", "^", ":", "$", "as", "::=", ":=", ">:<", "=>", "++>", "===>", "xor", "<<", ">>", "@<", "/\\", "rem"]
NUMS = ["0", "1", "-1", "42", "-42", "1.0", "-1.0", "-0.0", "0.1", "1.0e10", "-1.5e-7", "1.0e22", "1.0e-300", "1.0Inf",
        "-1.0Inf", "1.5NaN", "100000000000000000000", "-100000000000000000000", "1r3", "-1r3", "123456.789",
        "9223372036854775807", "3.141592653589793", "2r7"]


def wterm(d):
    if d <= 0 or chance(0.2):
        k = R.randrange(10)
        if k < 3:
            return ch(NUMS)
        if k < 7:
            return qa(ch(ATOMS))
        if k == 7:
            return ch(["X", "Y", "Z", "_", "X"])
        if k == 8:
            return ch(['""', '"abc"', '"a\\nb\\"c\'"', '"\\xe9\\\\x1\\"', "[]", "[]", "'[]'", "{}"])
        return "'$VAR'(%s)" % ch(["0", "1", "26", "27", "-1", "'A'", "'_B'", "'a b'", "x", '"C"', "f(x)", "_", "100000"])
    k = R.randrange(12)
    e = lambda: wterm(d - 1)
    if k == 0:
        return f"{qa(ch(UOPS))}({e()})"
    if k in (1, 2):
        return f"{qa(ch(BOPS))}({e()},{e()})"
    if k == 3:
        return f"{qa(ch(UOPS + BOPS))}({qa(ch(UOPS + BOPS))})"
    if k == 4:
        n = R.randrange(1, 5)
        items = ",".join(e() for _ in range(n))
        return "[" + items + ch(["", "", "|" + e(), "|T"]) + "]"
    if k == 5:
        return "'{}'(" + e() + ")"
    if k == 6:
        return qa(ch([a for a in ATOMS if a != "."])) + "(" + ",".join(e() for _ in range(R.randrange(1, 4))) + ")"
    if k == 7:
        kv = ",".join(f"{key}: {e()}" for key in R.sample(["a", "b", "1", "'x y'", "'A'", "[]"], R.randrange(3)))
        return ch(["t", "_", "T", "'A b'", "point"]) + "{" + kv + "}"
    if k == 8:
        return f"{qa(ch(['-', '+', '-', chr(92)]))}({ch(NUMS)})"
    if k == 9:
        return f"{qa(ch(BOPS))}({qa(ch(ATOMS + BOPS))},{ch(NUMS)})"
    if k == 10:
        return "f(%s,%s)" % (ch(['(a,b)', '(a;b)', '(a:-b)', '(a->b)', "'|'(a,b)", "(a=b)", "','", "'|'", "-(-(a))", "- 1", "-(1)"]), e())
    return f"{qa(ch(['{}', '[]', '[|]', '$VAR']))}({e()},{e()})"


BOOLS = ["quoted", "ignore_ops", "dotlists", "brace_terms", "no_lists", "cycles", "partial", "fullstop", "nl",
         "character_escapes", "character_escapes_unicode", "quote_non_ascii", "portray", "numbervars", "portrayed"]
VALUED = ["spacing(next_argument)", "spacing(standard)", "max_depth(1)", "max_depth(2)", "max_depth(3)", "max_depth(5)",
          "max_depth(0)", "max_depth(10)", "priority(0)", "priority(200)", "priority(999)", "priority(1000)",
          "priority(1200)", "module(s13ops)", "module(user)", "float_format('~15d')", "float_format('~2e')",
          "float_format('~a')", "blobs(portray)", "attributes(ignore)", "attributes(write)", "attributes(portray)",
          "attributes(dots)", "portray_goal(print)", "portray_goal([X,Y]>>writeq(g(X,Y)))", "portray_goal(s13g)"]


def option():
    if chance(0.6):
        return "%s(%s)" % (ch(BOOLS), ch(["true", "true", "true", "false"]))
    return ch(VALUED)


def opts():
    o = [option() for _ in range(ch([0, 1, 1, 2, 2, 2, 3]))]
    if chance(0.4):
        o.insert(0, "quoted(true)")
    if chance(0.07):
        o.append("variable_names(['Xv'=X,'_Y'=Y,'a b'=Z])")
    return "[" + ",".join(o) + "]"


def write_row():
    k = R.randrange(100)
    if k < 8:
        return "wp(%s,%s)" % (ch(["write", "print", "writeq", "write_canonical"]), wterm(R.randrange(1, 4)))
    if k < 12:
        cyc = ch(["f(V)", "[a|V]", "[V]", "V-V", "a+V", "-V", "'{}'(V)", "t{a:V}", "f(V,[V|V])", "','(a,V)"])
        o = ch(["[cycles(true)]", "[cycles(true),quoted(true)]", "[max_depth(3)]", "[max_depth(5),quoted(true)]",
                "[cycles(true),max_depth(4)]", "[cycles(true),portray(true)]", "[cycles(true),dotlists(true)]"])
        return "cy(%s,V,%s)" % (o, cyc)
    if k < 16:
        o = ch(["[]", "[attributes(write)]", "[attributes(ignore)]", "[attributes(portray)]", "[attributes(dots)]",
                "[quoted(true),attributes(write)]", "[portray(true),attributes(portray)]"])
        return "at(%s,V,%s,%s)" % (o, ch(["V", "f(V,V)", "[V|V]", "V+1", "-V"]), wterm(1))
    if k < 20:
        t = ch(["pfoo", "pp(pfoo)", "f(pfoo,pp(a))", "pfail", "[pfoo|pp(X)]", "pfoo+pp(-(1))", "- pfoo", "'$VAR'(1)"])
        return "wr(%s,%s)" % (ch(["[portray(true)]", "[portray(true),quoted(true)]", "[portrayed(true),numbervars(true)]"]), t)
    return "wr(%s,%s)" % (opts(), wterm(R.choice([1, 1, 2, 2, 3, 3, 4])))


# ---------------------------------------------------------------- format/2
def fmt_args():
    return ch(["a", "'A b'", "1", "-1", "0", "1234567", "-1234567", "100000000000000000000", "1.5", "-0.0", "1.0Inf",
               "1.5NaN", "1r3", "-7r3", '"str"', "[97,98]", "[a,b]", "f(X,'A',\"s\",[1])", "X", "[]", "1.0e300",
               "0.5", "2.5", "-2.5", "123456789012345678901234567890.0", "a+(-1)", "'$VAR'(3)", "8364", "128512",
               "[0'a|T]", "-5", "17", "f(x)"])


def directive():
    num = ch(["", "", "", "0", "1", "2", "3", "8", "10", "20", "*", "`a", "`-", "36", "37", "100"])
    c = ch("adDfFeEgGshiqpwcrRxX~n|+teoI?z")
    if c == "F":
        c = "f"
    col = ch(["", "", ":"])
    return "~" + num + col + c


def fmt_row():
    n = R.choice([1, 1, 2, 2, 3, 4])
    f = ""
    want = 0
    column = chance(0.4)
    for _ in range(n):
        f += ch(["", "", "x", " ", "ab", "é", "~n"])
        d = directive()
        if column and chance(0.6):
            d = ch(["~t~w~10|", "~w~t~10+", "~t~d~8+", "~a~t~5|", "~t~a~t~11+", "~`-t~20|", "~t~2f~12+", "~e~30|", "~t~w~3+",
                    "~w~t~0+", "~t~w~2|~t~w~4|", "~a~t~a~1|", "~t~d~t~2+", "~`0t~d~8|", "~+~w~+", "~t~s~6+", "~i~t~4|",
                    "~t~c~5|", "~t~a~*+", "~40|~t~a~30|", "~t~D~12+", "~t~p~6+", "~n~t~a~6|", "~t~a~6:|", "~t~a~+~t~a~+"])
        f += d
        want += sum(1 for i, x in enumerate(d) if x == "~" and i + 1 < len(d)) and 1
        want += d.count("*")
    if chance(0.3):
        f += ch(["~n", "~", "~q", "~", "~|", "~t~20|end"])
    if chance(0.15):
        want += ch([-1, 1])
    a = [fmt_args() for _ in range(max(0, want))]
    if "|" in f or "+" in f:
        # a variable's name has a length of its own in each system, so no variable stands where a column is measured
        a = ["x" if x == "X" else "[0'a]" if x == "[0'a|T]" else "f(x,'A',\"s\",[1])" if x.startswith("f(X") else x for x in a]
    if re.search(r"~(\d{2,}|\*|`.):?[dD]", f):
        # an integer past 64 bits under a large digit count: left out (the oracle's answer is not stable there)
        a = ["1234567" if len(x.lstrip("-")) > 18 and x.lstrip("-").isdigit() else x for x in a]
    args = "[" + ",".join(a) + "]" if (len(a) != 1 or chance(0.8)) else a[0]
    return "fm(%s,%s)" % (qa(f), args)


def dedup(make, n, seen):
    out = []
    while len(out) < n:
        r = make()
        if r not in seen:
            seen.add(r)
            out.append(r)
    return out


def main(dirname):
    seen = set()
    rows = dedup(read_row, 8000, seen) + dedup(write_row, 6000, seen) + dedup(fmt_row, 2000, seen)
    for k in range(8):
        part = rows[2000 * k:2000 * (k + 1)]
        with open(f"{dirname}/s13oddread_rows_{k + 1}.pl", "w", encoding="ascii") as f:
            f.write(f"% ORIGINAL: rows of test_s13oddread_{k + 1}_swipl.jl, written by s13oddread_gen.py; do not edit.\n")
            f.write(":- style_check(-singleton).\n")
            f.write("rows(%d).\n" % len(part))
            for i, r in enumerate(part, 1):
                f.write(f"row({i},{r}).\n")


main(sys.argv[1])
