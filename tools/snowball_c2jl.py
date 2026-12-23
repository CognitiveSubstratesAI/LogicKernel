#!/usr/bin/env python3
"""Translate the generated C of libstemmer (src_c/stem_UTF_8_<lang>.c) and its module table to Julia.

Usage: python3 -I tools/snowball_c2jl.py <libstemmer_c dir> <out dir>
It reads the languages from <libstemmer_c>/CMakeLists.txt and writes stem_UTF_8_<lang>.jl for each, and
modules_utf8.jl from libstemmer/modules_utf8.h. Only the C constructs of these files are known; any other
construct stops the run with file:line. Offsets stay the C's (0-based); every index into a Julia array adds 1.
"""
import os
import re
import sys

PIN = "7e3802e5d8ae"


class Stop(Exception):
    pass


TOKEN = re.compile(
    r"\s+|(?P<id>[A-Za-z_]\w*)|(?P<num>0[xX][0-9A-Fa-f]+|\d+)|(?P<chr>'(?:\\.|[^'\\])')"
    r"|(?P<str>\"[^\"]*\")|(?P<op>->|\+\+|--|\+=|-=|<=|>=|==|!=|&&|\|\||<<|>>|[-+*/&|^!<>=(){}\[\];,:.])"
)


def tokenize(path):
    text = open(path, encoding="utf-8").read()
    text = re.sub(r"/\*.*?\*/", lambda m: "\n" * m.group(0).count("\n"), text, flags=re.S)
    out = []
    skipping = False
    for n, line in enumerate(text.split("\n"), 1):
        s = line.strip()
        if skipping:
            skipping = not s.startswith("#endif")
            continue
        if s.startswith("#"):
            if re.fullmatch(r"#ifdef\s+__cplusplus", s):
                skipping = True
                continue
            if re.fullmatch(r'#include\s+"\.\./runtime/header\.h"', s):
                continue
            raise Stop(f"{path}:{n}: unknown preprocessor line {s!r}")
        pos = 0
        while pos < len(line):
            m = TOKEN.match(line, pos)
            if not m:
                raise Stop(f"{path}:{n}: unknown character {line[pos]!r}")
            pos = m.end()
            if m.lastgroup:
                out.append((m.lastgroup, m.group(m.lastgroup), n))
    out.append(("eof", "", 0))
    return out


PREC = [("||",), ("&&",), ("|",), ("^",), ("&",), ("==", "!="), ("<", ">", "<=", ">="), ("<<", ">>"), ("+", "-"), ("*",)]

# name -> (number of C arguments, result kind)
RUNTIME = {
    "in_grouping_U": (5, "int"), "in_grouping_b_U": (5, "int"), "out_grouping_U": (5, "int"),
    "out_grouping_b_U": (5, "int"), "eq_s": (3, "int"), "eq_s_b": (3, "int"), "eq_v": (2, "int"),
    "eq_v_b": (2, "int"), "find_among": (3, "int"), "find_among_b": (3, "int"), "skip_utf8": (5, "int"),
    "slice_from_s": (3, "int"), "slice_from_v": (2, "int"), "slice_del": (1, "int"), "insert_s": (5, "int"),
    "insert_v": (4, "int"), "slice_to": (2, "vec"), "assign_to": (2, "vec"), "SN_create_env": (3, "env"),
}


class Parser:
    def __init__(self, path, lang):
        self.path, self.lang = path, lang
        self.toks = tokenize(path)
        self.i = 0
        self.tables = {}        # C name -> Julia name
        self.functions = {}     # C name -> Julia name
        self.among_funcs = []   # C names, in the order of their numbers

    # tokens
    def peek(self, k=0):
        return self.toks[self.i + k][1]

    def kind(self, k=0):
        return self.toks[self.i + k][0]

    def fail(self, why):
        t = self.toks[self.i]
        raise Stop(f"{self.path}:{t[2]}: {why} (at {t[1]!r})")

    def take(self, value=None):
        t = self.toks[self.i]
        if value is not None and t[1] != value:
            self.fail(f"expected {value!r}")
        self.i += 1
        return t[1]

    def ident(self):
        if self.kind() != "id":
            self.fail("expected a name")
        return self.take()

    def number(self):
        sign = 1
        if self.peek() == "-":
            self.take()
            sign = -1
        if self.kind() != "num":
            self.fail("expected a number")
        return sign * int(self.take(), 0)

    # expressions: nodes are tuples
    def expr(self, level=0):
        if level == len(PREC):
            return self.unary()
        e = self.expr(level + 1)
        while self.peek() in PREC[level]:
            op = self.take()
            e = ("bin", op, e, self.expr(level + 1))
        return e

    def unary(self):
        if self.peek() == "+":                      # `+ 3` of the hop calls
            self.take()
            return self.unary()
        if self.peek() in ("!", "-"):
            op = self.take()
            return ("un", op, self.unary())
        if self.peek() == "(" and self.peek(1) == "void" and self.peek(2) == ")":
            self.i += 3
            return ("void", self.unary())
        return self.postfix()

    def postfix(self):
        if self.peek() == "(":
            self.take()
            e = self.expr()
            self.take(")")
        elif self.kind() == "num":
            e = ("num", self.take())
        elif self.kind() == "id":
            e = ("name", self.take())
        else:
            self.fail("unknown expression")
        while True:
            if self.peek() == "->":
                self.take()
                e = ("member", e, self.ident())
            elif self.peek() == "[":
                self.take()
                ix = self.expr()
                self.take("]")
                e = ("index", e, ix)
            elif self.peek() == "(":
                if e[0] != "name":
                    self.fail("call of a non-name")
                self.take()
                args = []
                while self.peek() != ")":
                    args.append(self.expr())
                    if self.peek() == ",":
                        self.take()
                    elif self.peek() != ")":
                        self.fail("bad argument list")
                self.take(")")
                e = ("call", e[1], args)
            else:
                return e


class Function:
    """Parse and emit one function body."""

    def __init__(self, parser):
        self.p = parser
        self.out = []
        self.scopes = [{"z": "z"}]
        self.used = {"z"}
        self.labels = {}    # label -> loop stack
        self.gotos = []     # (label, loop stack, line)
        self.loops = []
        self.breakable = []     # "while" or "switch", innermost last
        self.loopno = 0

    def emit(self, depth, text):
        self.out.append("    " * depth + text)

    def lookup(self, name):
        for s in reversed(self.scopes):
            if name in s:
                return s[name]
        self.p.fail(f"unknown name {name}")

    def declare(self, name):
        visible = any(name in s for s in self.scopes)
        julia = name
        k = 1
        while visible and julia in self.used:    # a shadowing declaration gets its own Julia name
            k += 1
            julia = f"{name}_{k}"
        self.scopes[-1][name] = julia
        self.used.add(julia)
        return julia

    # expression -> (code, kind, atomic)
    def code(self, e):
        p = self.p
        t = e[0]
        if t == "num":
            return e[1], "int", True
        if t == "name":
            if e[1] in p.tables:
                return p.tables[e[1]], "vec", True
            if e[1] == "z":
                return "z", "env", True
            return self.lookup(e[1]), "int", True
        if t == "member":
            if e[1] != ("name", "z"):
                p.fail("member of something that is not z")
            if e[2] in ("c", "l", "lb", "bra", "ket"):
                return f"z.{e[2]}", "int", True
            if e[2] in ("p", "S", "I", "B"):
                return f"z.{e[2]}", "vec" if e[2] == "p" else "array", True
            p.fail(f"unknown member {e[2]}")
        if t == "index":
            base, _, _ = self.code(e[1])
            if base not in ("z.p", "z.S", "z.I", "z.B"):
                p.fail("index of an unknown array")
            text = f"{base}[{self.plus_one(e[2])}]"
            if base == "z.S":
                return text, "vec", True
            if base == "z.I":
                return text, "int", True
            return f"Int({text})", "int", True
        if t == "call":
            return self.call(e[1], e[2])
        if t == "un":
            c, k, atomic = self.code(e[2])
            if e[1] == "!":
                if k == "bool":
                    return f"!{c}" if atomic else f"!({c})", "bool", False
                if k != "int":
                    p.fail("! of a non-integer")
                return f"{c} == 0" if atomic else f"({c}) == 0", "bool", False
            return (f"-{c}" if atomic else f"-({c})"), "int", e[2][0] == "num"
        if t == "bin":
            op = e[1]
            a, ka, aa = self.code(e[2])
            b, kb, ab = self.code(e[3])
            if op in ("==", "!=") and ka == "vec" and b == "0":
                return f"{a} {'===' if op == '==' else '!=='} SN_NULL", "bool", False
            if op in ("&&", "||"):
                a, aa = self.boolean(a, ka, aa)
                b, ab = self.boolean(b, kb, ab)
                kind = "bool"
            else:
                if ka != "int" or kb != "int":
                    p.fail(f"operands of {op} are not integers")
                kind = "bool" if op in ("==", "!=", "<", ">", "<=", ">=") else "int"
            a = a if aa else f"({a})"
            b = b if ab else f"({b})"
            return f"{a} {op} {b}", kind, False
        p.fail(f"unknown expression node {t}")

    def boolean(self, c, k, atomic):
        if k == "bool":
            return c, atomic
        if k != "int":
            self.p.fail("condition is not an integer")
        return (f"{c} != 0" if atomic else f"({c}) != 0"), False

    def integer(self, e):
        c, k, _ = self.code(e)
        if k == "bool":
            return f"Int({c})"
        if k != "int":
            self.p.fail("expected an integer value")
        return c

    def plus_one(self, e):
        if e[0] == "num":
            return str(int(e[1], 0) + 1)
        if e[0] == "bin" and e[1] == "-" and e[3] == ("num", "1"):
            return self.integer(e[2])
        c = self.integer(e)
        return f"{c} + 1"

    def call(self, name, args):
        p = self.p
        if name in p.functions:
            if args != [("name", "z")]:
                p.fail("a routine is called with something else than z")
            return f"{p.functions[name]}(z)", "int", True
        if name not in RUNTIME:
            p.fail(f"unknown function {name}")
        n, kind = RUNTIME[name]
        if len(args) != n:
            p.fail(f"{name} with {len(args)} arguments")
        codes = [self.code(a) for a in args]
        texts = [c for c, _, _ in codes]
        if name in ("find_among", "find_among_b"):
            texts.insert(0, f"{p.lang}_among_call")
        return f"{name}({', '.join(texts)})", kind, True

    # statements
    def block(self, depth):
        self.p.take("{")
        self.scopes.append({})
        while self.p.peek() != "}":
            self.statement(depth)
        self.p.take("}")
        self.scopes.pop()

    def body(self, depth):
        """The body of `if`, `else` or `while`."""
        if self.p.peek() == "{":
            self.block(depth)
        else:
            self.scopes.append({})
            self.statement(depth)
            self.scopes.pop()

    def statement(self, depth):
        p = self.p
        word = p.peek()
        if word == "{":
            self.block(depth)
        elif word == ";":
            p.take()
        elif word == "int":
            p.take()
            name = p.ident()
            init = "0"
            if p.peek() == "=":
                p.take()
                init = self.integer(p.expr())
            p.take(";")
            self.emit(depth, f"{self.declare(name)} = {init}")
        elif word == "if":
            self.if_statement(depth, "if")
            self.emit(depth, "end")
        elif word == "while":
            p.take()
            p.take("(")
            if p.peek() != "1":
                p.fail("a while loop that is not while(1)")
            p.take()
            p.take(")")
            self.emit(depth, "while true")
            self.loopno += 1
            self.loops.append(self.loopno)
            self.breakable.append("while")
            self.body(depth + 1)
            self.breakable.pop()
            self.loops.pop()
            self.emit(depth, "end")
        elif word == "switch":
            self.switch_statement(depth)
        elif word == "goto":
            p.take()
            label = p.ident()
            self.gotos.append((label, list(self.loops), p.toks[p.i - 1][2]))
            p.take(";")
            self.emit(depth, f"@goto {label}")
        elif word == "return":
            p.take()
            value = self.integer(p.expr()) if not (p.peek() == "SN_create_env") else self.code(p.expr())[0]
            p.take(";")
            self.emit(depth, f"return {value}")
        elif word in ("break", "continue"):
            if not self.loops:
                p.fail(f"{word} outside a loop")
            if word == "break" and self.breakable[-1] != "while":
                p.fail("a nested break inside a case")
            p.take()
            p.take(";")
            self.emit(depth, word)
        elif p.kind() == "id" and p.peek(1) == ":" and word not in ("case", "default"):
            p.take()
            p.take(":")
            self.labels[word] = list(self.loops)
            self.emit(depth, f"@label {word}")
        else:
            self.simple(depth)

    def simple(self, depth):
        p = self.p
        e = p.expr()
        op = p.peek()
        if op in ("=", "+=", "-="):
            p.take()
            if e[0] not in ("name", "member", "index"):
                p.fail("assignment to something that is not a place")
            left, kind, _ = self.code(e)
            if e[0] == "index" and left.startswith("Int("):
                left = left[4:-1]
            if kind == "vec":
                value, vk, _ = self.code(p.expr())
                if vk != "vec" or op != "=":
                    p.fail("bad assignment of a buffer")
            else:
                value = self.integer(p.expr())
            self.emit(depth, f"{left} {op} {value}")
        elif op in ("++", "--"):
            p.take()
            left, kind, _ = self.code(e)
            if e[0] != "name" or kind != "int":
                p.fail("++ or -- of something that is not a variable")
            self.emit(depth, f"{left} {op[0]}= 1")
        elif e[0] == "void":
            self.code(e[1])
        elif e[0] == "call":
            self.emit(depth, self.code(e)[0])
        else:
            p.fail("unknown statement")
        p.take(";")

    def if_statement(self, depth, keyword):
        p = self.p
        p.take("if")
        p.take("(")
        c, k, atomic = self.code(p.expr())
        p.take(")")
        self.emit(depth, f"{keyword} {self.boolean(c, k, atomic)[0]}")
        self.body(depth + 1)
        if p.peek() == "else":
            p.take()
            if p.peek() == "if":
                self.if_statement(depth, "elseif")
            else:
                self.emit(depth, "else")
                self.body(depth + 1)

    def switch_statement(self, depth):
        p = self.p
        p.take("switch")
        p.take("(")
        subject = self.integer(p.expr())
        p.take(")")
        p.take("{")
        self.scopes.append({})
        keyword = "if"
        self.breakable.append("switch")
        while p.peek() != "}":
            p.take("case")
            value = p.number()
            p.take(":")
            self.emit(depth, f"{keyword} {subject} == {value}")
            keyword = "elseif"
            start = len(self.out)
            last = None
            while p.peek() not in ("case", "default", "}"):
                if p.peek() == "break":
                    p.take()
                    p.take(";")
                    last = "break"
                    if p.peek() not in ("case", "}"):
                        p.fail("statements after the break of a case")
                    continue
                last = p.peek()
                self.statement(depth + 1)
            # the case leaves when it ends in `break` or its last line, at the case's own depth, jumps
            jumps = len(self.out) > start and re.match("    " * (depth + 1) + r"(return|@goto|continue)\b", self.out[-1])
            if last != "break" and not jumps and p.peek() != "}":
                p.fail("a case that falls through")
            if len(self.out) == start and last != "break":
                p.fail("an empty case")
        p.take("}")
        self.breakable.pop()
        self.scopes.pop()
        self.emit(depth, "end")

    def finish(self):
        for label, loops, line in self.gotos:
            if label not in self.labels:
                raise Stop(f"{self.p.path}:{line}: goto {label} has no label")
            target = self.labels[label]
            if loops[: len(target)] != target:
                raise Stop(f"{self.p.path}:{line}: goto {label} jumps into a loop")


def translate(path, lang):
    p = Parser(path, lang)
    unit = os.path.basename(path)
    chunks = []

    def mark(cname, jname):
        return f"# PORT: {unit} {cname} as {jname}"

    def prefixed(cname):
        return cname if cname.startswith(lang + "_") else f"{lang}_{cname}"

    functions = []
    while p.kind() != "eof":
        if p.peek() not in ("static", "extern"):
            p.fail("unknown top-level construct")
        p.take()
        if p.peek() == "const":
            p.take()
            if p.peek() == "struct":
                p.take()
                p.take("among")
                cname = p.ident()
                p.take("[")
                size = p.number()
                for t in ("]", "=", "{"):
                    p.take(t)
                rows = []
                while p.peek() != "}":
                    p.take("{")
                    s_size = p.number()
                    p.take(",")
                    if p.peek() == "0":
                        p.take()
                        s = "SN_NULL"
                    else:
                        s = p.tables.get(p.ident()) or p.fail("unknown search string")
                    p.take(",")
                    sub = p.number()
                    p.take(",")
                    result = p.number()
                    p.take(",")
                    func = 0
                    if p.peek() == "0":
                        p.take()
                    else:
                        fname = p.ident()
                        if fname not in p.functions:
                            p.fail("unknown among function")
                        if fname not in p.among_funcs:
                            p.among_funcs.append(fname)
                        func = p.among_funcs.index(fname) + 1
                    p.take("}")
                    rows.append(f"    SN_among({s_size}, {s}, {sub}, {result}, {func}),")
                    if p.peek() == ",":
                        p.take()
                p.take("}")
                p.take(";")
                if len(rows) != size:
                    p.fail(f"{cname} has {len(rows)} entries, declared {size}")
                jname = p.tables[cname] = prefixed(cname)
                chunks.append("\n".join([mark(cname, jname), f"const {jname} = SN_among["] + rows + ["]"]))
                continue
            if p.peek() == "symbol":
                p.take()
            else:
                p.take("unsigned")
                p.take("char")
            cname = p.ident()
            p.take("[")
            size = None if p.peek() == "]" else p.number()
            for t in ("]", "=", "{"):
                p.take(t)
            items = []
            while p.peek() != "}":
                if p.kind() == "chr":
                    lit = p.take()
                    if not (len(lit) == 3 and lit[1].isascii()) and lit not in ("'\\''", "'\\\\'"):
                        p.fail("a character literal that is not one ASCII character")
                    items.append(lit)          # the same literal in Julia
                else:
                    value = p.number()
                    if not 0 <= value <= 255:
                        p.fail("a byte out of range")
                    items.append(str(value) if value < 128 else f"0x{value:02X}")
                if p.peek() == ",":
                    p.take()
            p.take("}")
            p.take(";")
            if size is not None and size != len(items):
                p.fail(f"{cname} has {len(items)} items, declared {size}")
            jname = p.tables[cname] = prefixed(cname)
            chunks.append(f"{mark(cname, jname)}\nconst {jname} = UInt8[{', '.join(items)}]")
            continue
        # a function or its prototype
        if p.peek() in ("int", "void"):
            result = p.take()
        else:
            p.take("struct")
            p.take("SN_env")
            p.take("*")
            result = "env"
        cname = p.ident()
        p.take("(")
        params = []
        while p.peek() != ")":
            params.append(p.take())
        p.take(")")
        if p.peek() == ";":
            p.take()
            if cname.startswith("r_"):
                p.functions[cname] = prefixed(cname)
            continue
        jname = prefixed(cname)
        if cname.endswith("_close_env"):    # the C frees the state; Julia's GC does
            for t in ("{", "SN_close_env", "(", "z", ","):
                p.take(t)
            p.number()
            for t in (")", ";", "}"):
                p.take(t)
            continue
        if result == "env":
            if params != ["void"]:
                p.fail("unknown parameters of a create_env")
        elif params != ["struct", "SN_env", "*", "z"] or result != "int":
            p.fail("unknown signature")
        p.functions[cname] = jname
        fn = Function(p)
        fn.block(1)
        fn.finish()
        args, rtype = ("", "SN_env") if result == "env" else ("z::SN_env", "Int")
        functions.append("\n".join(
            [mark(cname, jname), f"\"`{cname}` of {unit}.\"", f"function {jname}({args})::{rtype}"] + fn.out + ["end"]))

    call = [f"# PORT: {unit} among.function as {lang}_among_call",
            f"\"The functions the `among` tables of {unit} name, by number.\""]
    if p.among_funcs:
        call.append(f"function {lang}_among_call(z::SN_env, func::Int)::Int")
        for k, cname in enumerate(p.among_funcs, 1):
            call.append(f"    func == {k} && return {p.functions[cname]}(z)")
        call += ["    return 0", "end"]
    else:
        call.append(f"{lang}_among_call(::SN_env, ::Int)::Int = 0")
    head = (f"# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/src_c/{unit} @ {PIN}\n"
            "# CLASS: code\n"
            f"# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/src_c/{unit} (licence: the package's)\n"
            "# The C file is \"generated automatically by the Snowball to ANSI C compiler\".\n"
            "#\n"
            "# GENERATED by tools/snowball_c2jl.py: do not edit. Offsets are the C's (0-based); indexing adds 1.")
    return "\n\n".join([head] + chunks + functions + ["\n".join(call)]) + "\n"


def modules(root, langs):
    path = os.path.join(root, "libstemmer", "modules_utf8.h")
    text = open(path, encoding="utf-8").read()
    rows = re.findall(r'\{"(\w+)", ENC_UTF_8, (\w+)_UTF_8_create_env, \2_UTF_8_close_env, \2_UTF_8_stem\},', text)
    declared = len(re.findall(r'\{"', text.split("static struct stemmer_modules modules[]")[1].split("};")[0]))
    m = re.search(r"static const char \* algorithm_names\[\] = \{(.*?)\};", text, re.S)
    if not m or len(rows) != declared:
        raise Stop(f"{path}: the module table or the name list has an unknown form")
    names = re.findall(r'"(\w+)"', m.group(1))
    unknown = [x for x in [lang for _, lang in rows] + names if x not in langs]
    if unknown:
        raise Stop(f"{path}: languages not in CMakeLists.txt: {sorted(set(unknown))}")
    out = [f"# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/libstemmer/modules_utf8.h @ {PIN}",
           "# CLASS: code",
           "# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/libstemmer/modules_utf8.h (licence: the package's)",
           "#",
           "# GENERATED by tools/snowball_c2jl.py: do not edit.",
           "",
           "# PORT: modules_utf8.h modules",
           "\"Each algorithm name and ISO 639 code with the number of its stemmer (modules_utf8.h).\"",
           "const modules = ("]
    out += [f"    (\"{name}\", {langs.index(lang) + 1})," for name, lang in rows]
    out += [")", "",
            "# PORT: modules_utf8.h algorithm_names",
            "\"The names of the algorithms (modules_utf8.h).\"",
            "const algorithm_names = (" + ", ".join(f"\"{n}\"" for n in names) + ")", "",
            "# PORT: modules_utf8.h stemmer_modules.create as sn_module_create",
            "\"The `create` function of the stemmer numbered `id`.\"",
            "function sn_module_create(id::Int)::SN_env"]
    out += [f"    id == {k} && return {lang}_UTF_8_create_env()" for k, lang in enumerate(langs, 1)]
    out += ["    throw(ArgumentError(\"no such stemmer\"))", "end", "",
            "# PORT: modules_utf8.h stemmer_modules.stem as sn_module_stem",
            "\"The `stem` function of the stemmer numbered `id`.\"",
            "function sn_module_stem(id::Int, z::SN_env)::Int"]
    out += [f"    id == {k} && return {lang}_UTF_8_stem(z)" for k, lang in enumerate(langs, 1)]
    out += ["    throw(ArgumentError(\"no such stemmer\"))", "end"]
    return "\n".join(out) + "\n"


def main(root, outdir):
    cmake = open(os.path.join(root, "CMakeLists.txt"), encoding="utf-8").read()
    langs = re.findall(r"src_c/stem_UTF_8_(\w+)\.c", cmake)
    if not langs:
        raise Stop(f"{root}/CMakeLists.txt: no stemmer listed")
    os.makedirs(outdir, exist_ok=True)
    for lang in langs:
        text = translate(os.path.join(root, "src_c", f"stem_UTF_8_{lang}.c"), lang)
        with open(os.path.join(outdir, f"stem_UTF_8_{lang}.jl"), "w", encoding="utf-8") as f:
            f.write(text)
        print(f"{lang}: {text.count(chr(10))} lines")
    with open(os.path.join(outdir, "modules_utf8.jl"), "w", encoding="utf-8") as f:
        f.write(modules(root, langs))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    try:
        main(sys.argv[1], sys.argv[2])
    except Stop as e:
        sys.exit(f"snowball_c2jl: {e}")
