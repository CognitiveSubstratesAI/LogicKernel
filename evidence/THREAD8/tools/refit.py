# refit.py: re-fit mutant rows whose `old` text no longer occurs exactly once after `warm.sh fmt` rewrapped a src file.
# Usage (python3 -I, repo root): refit.py PRE_REV [mutant files...]   PRE_REV = the revision holding the pre-format sources.
# For each failing row: find `old` in the pre-format source, map its whitespace-free span onto the working file, build the new
# `old` (indentation and line ends of the working file), apply the same middle edit to `new`; rewrite both string literals in the .py.
import ast, runpy, subprocess, sys, re
W = "/home/shivaji1012/code/lk-lane-s02"
pre = sys.argv[1]
files = sys.argv[2:] or subprocess.run(["git", "-C", W, "diff", "--name-only", "--diff-filter=AM", "origin/main", "HEAD", "--", "tools/mutants"], capture_output=True, text=True).stdout.split()
def strip_map(t):
    s = []; m = []
    for i, c in enumerate(t):
        if not c.isspace():
            s.append(c); m.append(i)
    return "".join(s), m
def lit(s):
    return repr(s) if '"' in s and "'" not in s else '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
unfixed = []; fixed = 0
for f in files:
    path = W + "/" + f
    src = open(path).read()
    ms = runpy.run_path(path)["MUTANTS"]
    tree = ast.parse(src)
    calls = {}
    for n in ast.walk(tree):
        if isinstance(n, ast.Call) and getattr(n.func, "id", "") == "dict":
            kw = {k.arg: k.value for k in n.keywords}
            if "id" in kw and isinstance(kw["id"], ast.Constant):
                calls[kw["id"].value] = kw
    lines = src.split("\n"); offs = [0]
    for l in lines: offs.append(offs[-1] + len(l) + 1)
    def pos(node): return offs[node.lineno - 1] + node.col_offset, offs[node.end_lineno - 1] + node.end_col_offset
    edits = []
    for m in ms:
        p = W + "/" + m["file"]
        post = open(p).read()
        if post.count(m["old"]) == 1: continue
        try: prev = subprocess.run(["git", "-C", W, "show", pre + ":" + m["file"]], capture_output=True, text=True, check=True).stdout
        except Exception: unfixed.append((m["id"], "no pre")); continue
        O, N = m["old"], m["new"]
        if prev.count(O) != 1: unfixed.append((m["id"], "old not once in pre")); continue
        core = O.strip()
        lead = O[:len(O) - len(O.lstrip())]; trail = O[len(O.rstrip()):]
        sc, _ = strip_map(core)
        sp, mp = strip_map(post)
        if sp.count(sc) != 1:
            unfixed.append((m["id"], "whitespace-free old x%d in post" % sp.count(sc))); continue
        k = sp.index(sc); a = mp[k]; b = mp[k + len(sc) - 1] + 1
        pcore = post[a:b]
        # leading / trailing whitespace of the new old
        wl = re.search(r"\s*$", post[:a]).group(0)
        wt = re.match(r"\s*", post[b:]).group(0)
        if "\n" in lead:
            nl = lead.count("\n"); L = wl if wl.count("\n") >= nl else lead
            L = "\n".join(L.split("\n")[-(nl + 1):])
        else:
            L = wl.split("\n")[-1][-len(lead):] if lead else ""
            if lead and len(wl.split("\n")[-1]) < len(lead): L = wl.split("\n")[-1]
        if "\n" in trail:
            nt = trail.count("\n"); T = "\n".join(wt.split("\n")[:nt + 1]) if wt.count("\n") >= nt else trail
        else:
            T = trail if not wt.startswith(trail) else trail
        newold = L + pcore + T
        # the middle edit of old -> new
        i = 0
        while i < min(len(O), len(N)) and O[i] == N[i]: i += 1
        j = 0
        while j < min(len(O), len(N)) - i and O[-1 - j] == N[-1 - j]: j += 1
        omid, nmid = O[i:len(O) - j], N[i:len(N) - j]
        if not omid or newold.count(omid) != 1:
            # fall back: whitespace-free middle edit applied to the whitespace-free core is not mappable: report
            unfixed.append((m["id"], "middle edit %r not once in the new old" % omid[:60])); continue
        newnew = newold.replace(omid, nmid, 1)
        if post.count(newold) != 1 or newnew == newold:
            unfixed.append((m["id"], "new old x%d" % post.count(newold))); continue
        kw = calls.get(m["id"])
        if kw is None or not all(isinstance(kw.get(x), ast.Constant) for x in ("old", "new")):
            unfixed.append((m["id"], "computed row (no literal old/new)")); continue
        edits.append((pos(kw["old"]), lit(newold))); edits.append((pos(kw["new"]), lit(newnew))); fixed += 1
    for (a, b), t in sorted(edits, reverse=True):
        src = src[:a] + t + src[b:]
    if edits: open(path, "w").write(src)
print("fixed", fixed, "unfixed", len(unfixed))
for u in unfixed: print("  ", u)
