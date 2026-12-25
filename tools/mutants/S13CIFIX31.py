# S13CIFIX31's mutant list: the pending package files, all in the tree or none, and the one skip that asks for them.
# And the class of an event, which WITH_CLASS sets in packages/sgml/parser.jl.
# The rows of the list are made so that each is killed in a tree with the pending files and in one without.
V = "test/test_vendored_packages.jl"
C = "test/library/test_s13plt_clpqr.jl"
H = "test/library/test_s13plt_http.jl"
S = "test/library/test_s13plt_ssl.jl"
S12 = "test/library/test_s13ssl12_wb.jl"
G = "test/library/test_s13divsgml_swipl.jl"
TARGETS = [V, C, H, S, S12, G]

P = "tools/package_blobs_pending.txt"
F = "test/package_files.jl"
X = "packages/sgml/parser.jl"

MUTANTS = [
    dict(id="S13CIFIX31-1 the list drops packages/http/http_server_health.pl (KILL V: the present set, or the index's entry without a file)",
         file=P, targets=[V],
         old="100644 blob 9900346ba5965f839aafcd26efcb0273d4dccef9\tpackages/http/http_server_health.pl\n", new=""),
    dict(id="S13CIFIX31-2 one pending file is there when the others are not, or not there when they are (KILL V: all or none)",
         file=P, targets=[V],
         old="\tpackages/clpqr/clpqr/class.pl\n", new="\tpackages/clpqr/clpqr/no_class.pl\n"),
    dict(id="S13CIFIX31-3 a tree that lacks one pending file counts as whole (KILL V: one removed)",
         file=F, targets=[V],
         old="    return length(pk_pending_missing(root)) in (0, length(pk_pending_rows()))\n",
         new="    return length(pk_pending_missing(root)) in 0:length(pk_pending_rows())\n"),
    dict(id="S13CIFIX31-4 a test may ask to be skipped for any file (KILL V: hub.pl, zlib/)",
         file=F, targets=[V],
         old='        isempty(mine) && error("$n is not in tools/package_blobs_pending.txt")\n', new=""),
    dict(id="S13CIFIX31-5 an element closed by omission has the class explicit (KILL G: t74, t75, t76)",
         file=X, targets=[G],
         old="        p.event_class = EV_OMITTED\n        closure = p.closure\n", new="        closure = p.closure\n"),
    dict(id="S13CIFIX31-6 an element opened by omission has the class explicit (KILL G: t76)",
         file=X, targets=[G],
         old="                    p.event_class = EV_OMITTED\n", new=""),
    dict(id="S13CIFIX31-7 an element closed by the second / has the class explicit (KILL G: t75)",
         file=X, targets=[G],
         old="                p.event_class = EV_SHORTTAG\n                sgml_on_end_element(closure, p, element)\n",
         new="                sgml_on_end_element(closure, p, element)\n"),
    dict(id="S13CIFIX31-8 the class stays shorttag after the tag (KILL G: t75)",
         file=X, targets=[G],
         old="                process_declaration(p, (p.buffer::icharbuf).data)\n                p.event_class = oc\n",
         new="                process_declaration(p, (p.buffer::icharbuf).data)\n"),
    dict(id="S13CIFIX31-9 a short reference has the class explicit (KILL G: t77)",
         file=X, targets=[G],
         old="            p.event_class = EV_SHORTREF\n", new=""),
]
