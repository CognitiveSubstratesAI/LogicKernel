# ORIGINAL: S13RULE1Q — notes whose reason was no reason, written as the C has them; on every term type.
#   * pl-init.c parseCommandLineOptions :1198, pl-setup.c initSignals :1004: `--sigalert=N` sets the alert signal; `prolog_alert_signal(X, X)`
#     of swipl 11.1.0 started with the option is the expected value of each row
#   * pl-srcfile.c: three asserts, live in a released swipl: destroySourceFile :275, assertProcedureSource :1196, endReconsult :1698
# The rest is read from the C at af9e2e7e. NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-init.jl, src/pl-setup.jl, src/pl-srcfile.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database that ends no process, and its local data."
function _q1_dbs()
    db = _RDB()
    db.gd.halt_exit = false
    empty!(db.gd.halt_exited)
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    return (db, db.gd, db.ld)
end

if !Sys.iswindows()
    @testset "--sigalert=N names the alert signal (pl-init.c, pl-setup.c initSignals)" begin
        # the alert signal of a system started with the options; `nothing`: the options are refused
        function alert(options...)
            _, gd, ld = _q1_dbs()
            words = String["swipl", "-q", "-f", "none", "-F", "none", options...]
            return if LK.PL_initialise!(gd, ld, words)
                LK._sig_alert(gd.signals_handlers)
            else
                nothing
            end
        end
        usr1, usr2 = Sys.isapple() ? 30 : 10, LK.os_number_ex(:SIGUSR2)
        @test alert() == usr2
        @test alert("--sigalert=$usr1") == usr1                             # swipl: usr1
        @test alert("--sigalert=0") == 0                                    # swipl: 0
        @test alert("--sigalert=31") == 31                                  # swipl: sys
        @test alert("--sigalert=14", "--sigalert=$usr1") == usr1            # the last one counts
        @test alert("--sigalert= 7") == 7 && alert("--sigalert=+7") == 7    # strtol; swipl: bus
        for word in ("32", "-1", "0x1f", "5x", "", "7 ")                    # swipl prints its usage
            @test alert("--sigalert=$word") === nothing
        end
        _, gd, ld = _q1_dbs()
        @test LK.PL_initialise!(
            gd, ld,
            [
                "swipl",
                "-q",
                "-f",
                "none",
                "-F",
                "none",
                "--sigalert=14",
                "--sigalert=$usr1"
            ]
        )
        alrm = gd.signals_handlers[LK.SIGNAL_INDEX(14)]                     # the signal of the first option keeps its own handling
        @test (alrm.flags & LK.PLSIG_THROW) != 0 && alrm.handler != LK.SIGH_ALERT
        @test gd.signals_handlers[LK.SIGNAL_INDEX(usr2)].flags == 0         # and the default is not prepared
    end
end

@testset "the asserts of a source file (pl-srcfile.c)" begin
    db, gd, ld = _q1_dbs()
    file(name) = LK.lookupSourceFile(gd, _rs(name), true)
    f = file("/s13rule1q/f")
    delete!(gd.files_table, sym_key(f.name))
    @test_throws AssertionError LK.destroySourceFile!(gd, f)                # :275 the file is not in the table

    p, q = _rf("s13rule1q_p", _rg(1)), _rf("s13rule1q_q", _rg(1))
    _radd!(db, p)
    _radd!(db, q)
    pp, pq = _rproc(db, p), _rproc(db, q)
    clause = pp.definition.impl_clauses.first_clause.clause
    g = file("/s13rule1q/g")
    @test LK.startConsult(gd, ld, g) && LK.endConsult(gd, ld, g)
    @test LK.startConsult(gd, ld, g) && g.reload !== nothing                # the second consult is a reload
    @test_throws AssertionError LK.assertProcedureSource(gd, ld, g, pp, clause)     # :1196 no procedure is being loaded
    g.current_procedure = pq
    @test_throws AssertionError LK.assertProcedureSource(gd, ld, g, pp, clause)     # nor is it another one
    @test g.reload.number_of_clauses == 0                                   # refused before anything is counted
    g.current_procedure = nothing
    @test LK.endConsult(gd, ld, g) && g.reload === nothing                  # the references are balanced

    @test LK.startConsult(gd, ld, g)
    g.reload.pred_access_count += 1
    @test_throws AssertionError LK.endReconsult(gd, ld, g)                  # :1698
end
