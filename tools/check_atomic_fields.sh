#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — a plain read or write of a Julia `@atomic` field raises
# ConcurrencyViolationError at run time, on the line that reaches it (S13TRIEAT: `atoms_unregistering` and
# an atom's `references` became @atomic, and tests written before went on reading them plainly).
#
#   tools/check_atomic_fields.sh [ROOT]    ROOT/{src,packages,test,ext}, *.jl (default: this checkout)
#
# The fields are the `@atomic name::T` lines of the structs under src/ and packages/. A hit is `x.name`, a
# `getfield`/`setfield!` of `:name` without an order, or a `(; name) = x`, that no `@atomic`, `@atomicswap`,
# `@atomicreplace` or `@atomiconce` covers. Comments and strings are not code; `$(...)` in a string is.
# A name shared with something else is listed in SHARED below with its reason. Exit 0 no hit; 1 a hit or
# a shared name without an entry; 2 usage, or a tree with no .jl file or no declaration (an empty scan
# would pass by default). Its cases: tools/test_check_atomic_fields.sh.
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
[ -d "$ROOT" ] || { echo "check_atomic_fields: no such directory: $ROOT" >&2; exit 2; }
python3 -I - "$ROOT" <<'PY'
import bisect, os, re, sys
root = sys.argv[1]
IDS = r'[A-Za-z_\u0080-\U0010ffff][\w!\u0080-\U0010ffff]*'
ID = re.compile(IDS)

def jl(sub):
    for d, _, fs in os.walk(os.path.join(root, sub)):
        for f in sorted(fs):
            if f.endswith('.jl'):
                yield os.path.relpath(os.path.join(d, f), root)

def blank(s):
    "comments, strings and character literals become spaces; `$( )` in a string stays code; newlines stay"
    out = list(s)
    n = len(s)
    def wipe(a, b):
        for k in range(a, min(b, n)):
            if out[k] != '\n':
                out[k] = ' '
    def code(i, closer):
        depth = 0
        while i < n:
            c = s[i]
            if c == '#':
                if s.startswith('#=', i):
                    lvl, j = 1, i + 2
                    while j < n and lvl:
                        if s.startswith('#=', j): lvl += 1; j += 2
                        elif s.startswith('=#', j): lvl -= 1; j += 2
                        else: j += 1
                else:
                    j = s.find('\n', i)
                    j = n if j < 0 else j
                wipe(i, j); i = j; continue
            if c in '"`':
                i = string(i); continue
            if c == "'":
                prev = s[i - 1] if i else ' '
                if not (prev.isalnum() or prev in "_)]}'!."):
                    m = re.compile(r"'(\\[^']+|\\'|[^\\\n])'").match(s, i)
                    if m:
                        wipe(i, m.end()); i = m.end(); continue
            if closer:
                if c == '(':
                    depth += 1
                elif c == ')':
                    if depth == 0:
                        return i + 1
                    depth -= 1
            i += 1
        return n
    def string(i):
        q = s[i] * 3 if s.startswith(s[i] * 3, i) else s[i]
        raw = i > 0 and (s[i - 1].isalnum() or s[i - 1] == '_')
        j = i + len(q); seg = i
        while j < n and not s.startswith(q, j):
            if s[j] == '\\': j += 2; continue
            if not raw and s.startswith('$(', j):
                wipe(seg, j + 1); j = code(j + 2, True); seg = j - 1; continue
            j += 1
        wipe(seg, j + len(q))
        return j + len(q)
    code(0, False)
    return ''.join(out)

def balanced(s, i):
    "index after the bracket group that opens at i"
    depth = 0
    for j in range(i, len(s)):
        if s[j] in '([{': depth += 1
        elif s[j] in ')]}':
            depth -= 1
            if depth == 0: return j + 1
    return len(s)

def target(s, i):
    "the position of the dot of the field that an atomic macro ending at i covers, or None"
    m = re.compile(r'\(?\s*(?::[a-z_]+\s*,?\s*)?').match(s, i)
    i = m.end()
    last = None
    if i < len(s) and s[i] == '(':
        end = balanced(s, i)
        inner = target(s, i)
        i = end
        last = inner
    else:
        m = ID.match(s, i)
        if not m: return None
        i = m.end()
    while i < len(s):
        m = re.compile(r'\.(' + IDS + ')').match(s, i)
        if m: last = i; i = m.end(); continue
        if s[i] in '([{': i = balanced(s, i); continue
        break
    return last

DECL = re.compile(r'^[ \t]*(?:const[ \t]+)?@atomic[ \t]+(' + IDS + r')[ \t]*(?:::[^=\n]*)?(?:=[^=\n][^\n]*)?$', re.M)
files = [f for sub in ('src', 'packages', 'test', 'ext') for f in jl(sub)]
text = {f: blank(open(os.path.join(root, f), encoding='utf-8').read()) for f in files}
STRUCT = re.compile(r'^[ \t]*(?:(?:Base\.)?@kwdef[ \t]+)?(?:mutable[ \t]+)?struct[ \t]+\w+[^\n]*\n(.*?)^end\b', re.M | re.S)
fields = {}
for f in files:
    if not f.startswith(('src/', 'packages/')): continue
    for s in STRUCT.finditer(text[f]):
        for m in DECL.finditer(s.group(1)):
            at = s.start(1) + m.start(1)
            fields.setdefault(m.group(1), []).append('%s:%d' % (f, text[f].count('\n', 0, at) + 1))
if not fields:
    print('check_atomic_fields: no @atomic field declaration under src/: an empty scan proves nothing', file=sys.stderr)
    sys.exit(2)

# ---- the exceptions: a name that something else than an atomic field also carries -------------------
# name: (why the name alone says nothing, the receivers that do hold the atomic field, their types)
# For such a name an access is a hit only when the receiver chain matches the pattern, or is a name the
# file declares with one of the types (`x::T`) or binds to a matching receiver (`x = ...`). For `references`
# and `next` the receivers are also what `fetchAtomArray`, `atomValue`, `reserveAtom` and a one-line helper
# over them return. Another route to the holder is NOT seen: that is the limit of a check without types.
SHARED = {
    'references': ('streams, tries, source files, records and locales have a plain `references`', None, ['atom']),
    'magic':      ('streams, tries, source files, locales, queries and others have a plain `magic`', r'(^|\.)(ld\w*|LD|thread_data)$', ['PL_local_data', 'LD']),
    'next':       ('every linked list has a plain `next`', None, ['atom']),
    'table':      ('functors_t, coverage, worklist and others have a plain `table`', r'(^|\.)atoms$', ['atoms_t']),
    'highest':    ('functors_t.highest is plain', r'(^|\.)(atoms|at)$', ['atoms_t']),
    'rehashing':  ('functors_t.rehashing is plain', r'(^|\.)atoms$', ['atoms_t']),
    'live':       ('trie_node_chunk and foreign_state_pool have a plain `live`', r'(^|\.)reg(istration)?$|\.types\[[^\n]*\]$', ['blob_registration']),
    'space':      ('the char type `CTF.space` and clause statistics have a `space`', r'(^|\.)reg(istration)?$|\.types\[[^\n]*\]$', ['blob_registration']),
    'storage':    ('`Task.storage` is Julia\'s', r'(^|\.)(tries|registry)$', ['trie_table']),
    'count':      ('counting_mutex, sourceFile and many others have a plain `count`', r'\.(tries|procedures|operators)$', ['name_table', 'trie_table']),
    'kvs':        ('Table and TableEnum have a plain `kvs`', r'\.(procedures|operators)$', ['name_table']),
    'top':        ('stacks of blocks and buffers have a plain `top`', r'(^|\.)predicate_references$', ['definition_refs']),
    'owner':      ('pl_mutex and recursiveMutexOwned have a plain `owner`', r'(^|\.)rehash_lock$|\bmutexes\[[^\n]*\]$', ['counting_mutex']),
    'used':       ('mem_chunk and name_kvs have a plain `used`', r'^(tr\d?|trie|atrie|vtrie)\.chunks$', ['trie_node_chunk']),
    'filled':     ('name_kvs and EnvironGrowState have a plain `filled`', r'\.log$', ['key_log']),
    'log':        ('`Base.log` and others', r'(^|\.)key_order$', ['key_order']),
    'v':          ('a short name, carried by values of other types', r'\bblocks\[[^\n]*\]$', ['ldef_block']),
    'stop':       ('streams over memory, ranges and requests have a plain `stop`', r'(^|\.)sched$', ['clib_schedule']),
    'open':       ('qcursor, MapFileApi and `Base.open` carry the name', r'\.os$', ['os_signals_t']),
}
PRODUCER = r'(?:fetchAtomArray|atomValue|reserveAtom)'
cache = {}
ends = {}

def block(f, pos):
    "the top-level block around `pos`: between two lines that are `end` at the margin"
    s = text[f]
    if f not in ends:
        ends[f] = [0] + [m.end() for m in re.finditer(r'^end\b', s, re.M)] + [len(s)]
    k = bisect.bisect_right(ends[f], pos)
    return ends[f][k - 1], ends[f][min(k, len(ends[f]) - 1)]

def holders(f, name, at):
    "the pattern that names a holder of `name`, and the variables of the block at `at` that are one"
    if (f, name, at) not in cache:
        s = text[f][at[0]:at[1]]
        why, pattern, types = SHARED[name]
        if pattern is None:
            helpers = re.findall(r'^[ \t]*(?:function )?(\w+)\([^\n=]*\)\s*=\s*(?:\w+\.)?' + PRODUCER + r'\(', text[f], re.M)
            call = r'(?:\w+\.)?(?:' + '|'.join([PRODUCER] + list(map(re.escape, helpers))) + r')\('
            pattern = '^' + call
            bound = set(re.findall(r'(\w+)[ \t]*=[ \t]*\[?\s*' + call, s))
        else:
            bound = set(re.findall(r'(\w+)[ \t]*=[ \t]*[\w.]*(?:' + pattern.lstrip('^').rstrip('$') + r')[ \t]*$', s, re.M)) \
                if not pattern.startswith('(^') else set()
        t = '|'.join(types)
        bound |= set(re.findall(r'(\w+)::(?:Union\{Nothing,[ \t]*)?(?:(?:LK|LogicKernel)\.)?(?:' + t + r')\b(?![\w.])', s))
        cache[(f, name, at)] = (re.compile(pattern), bound)
    return cache[(f, name, at)]

def held(f, name, recv, pos):
    pattern, bound = holders(f, name, block(f, pos))
    # `x.references[]` is a `Ref` (a locale's): the atom's field is a plain UInt32
    if name == 'references' and text[f][pos:pos + 12] == '.references[':
        return False
    return bool(pattern.search(recv)) or recv in bound

PLAIN = re.compile(r'(?:^|;)[ \t]*(?:const[ \t]+)?(' + IDS + r')(?=[ \t]*(?:::|;|$))', re.M)
plain = set()
for f in files:
    if not f.startswith(('src/', 'packages/')): continue
    for sm in STRUCT.finditer(text[f]):
        plain.update(m.group(1) for m in PLAIN.finditer(sm.group(1)) if m.group(1) in fields)
names = '|'.join(sorted(map(re.escape, fields), key=len, reverse=True))
ACCESS = re.compile(r'(?<=[\w!)\]}\u0080-\U0010ffff])\.(' + names + r')(?![\w!])')
BYNAME = re.compile(r'\b(getfield|setfield!|getproperty|setproperty!|swapfield!|modifyfield!)\(')
DESTR = re.compile(r'\(\s*;([^()=]*)\)\s*=(?!=)')
MODULES = {'Base', 'Core', 'Threads', 'LogicKernel', 'LK', 'Libc', 'Sys', 'Iterators', 'Meta', 'Math', 'Main'}
MACRO = re.compile(r'@atomic(?:swap|replace|once)?(?![\w])')
hits = []
for f in files:
    s = text[f]
    covered = set()
    for m in MACRO.finditer(s):
        d = target(s, m.end())
        if d is not None: covered.add(d)
    found = []
    for m in ACCESS.finditer(s):
        if m.start() in covered: continue
        r = re.search(r'(' + IDS + r')$', s[max(0, m.start() - 80):m.start()])
        if r and r.group(1) in MODULES: continue
        ls = s.rfind('\n', 0, m.start()) + 1
        if re.match(r'\s*(using|import|export|public)\b', s[ls:m.start()]): continue
        # the receiver: the chain that ends at the dot
        i = m.start()
        while i > ls:
            c = s[i - 1]
            if c in ')]':
                depth = 0
                while i > ls:
                    i -= 1
                    if s[i] in ')]': depth += 1
                    elif s[i] in '([':
                        depth -= 1
                        if depth == 0: break
            elif c.isalnum() or c in '_!.' or ord(c) > 127:
                i -= 1
            else:
                break
        found.append((m.start(), m.group(1), s[i:m.start()]))
    for m in BYNAME.finditer(s):
        args = s[m.end():balanced(s, m.end() - 1) - 1]
        parts, depth, cur = [], 0, ''
        for c in args:
            if c in '([{': depth += 1
            if c in ')]}': depth -= 1
            if c == ',' and depth == 0: parts.append(cur.strip()); cur = ''
            else: cur += c
        parts.append(cur.strip())
        need = {'getfield': 3, 'getproperty': 3, 'setfield!': 4, 'setproperty!': 4, 'swapfield!': 4, 'modifyfield!': 5}[m.group(1)]
        if len(parts) >= 2 and parts[1][:1] == ':' and parts[1][1:] in fields and len(parts) < need:
            found.append((m.start(), parts[1][1:], parts[0]))
    for m in DESTR.finditer(s):
        for w in ID.findall(m.group(1)):
            if w in fields: found.append((m.start(), w, '(;)'))
    for pos, name, recv in sorted(found):
        if name in SHARED and not held(f, name, recv, pos):
            continue
        line = s.count('\n', 0, pos) + 1
        hits.append((f, line, name, recv))
for name in sorted(plain - set(SHARED)):
    print('check_atomic_fields: `%s` (atomic at %s) is also a plain field: give it an entry in SHARED with the reason and the holding receivers' % (name, ', '.join(fields[name])))
for name in sorted(set(SHARED) - set(fields)):
    print('check_atomic_fields: note: the exception `%s` names no @atomic field here' % name)
for f, line, name, recv in hits:
    print('check_atomic_fields: %s:%d: plain access of the @atomic field `%s` of `%s`' % (f, line, name, recv))
bad = len(hits) + len(plain - set(SHARED))
if bad:
    print('check_atomic_fields: %d finding(s): write `@atomic x.field` (a plain access raises ConcurrencyViolationError)' % bad)
    sys.exit(1)
print('check_atomic_fields: %d .jl file(s) scanned, %d @atomic field name(s), no plain access' % (len(files), len(fields)))
PY
