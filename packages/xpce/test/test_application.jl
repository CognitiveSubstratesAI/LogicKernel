# ORIGINAL: test of packages/xpce/src/win/application.jl. The expected values are worked out from application.c.
include("booted_frames.jl")

@testset "members" begin                                   # application.c appendApplication to getMemberApplication
    app, other = an_application("app"), an_application("other")
    @test app.kind == X.NAME_user &&
        app in X.Application.(values_of(X.S_application.TheApplications))
    a, b = a_frame("a"), a_frame("b")
    b.name = name("bee")
    @test X.appendApplication(app, a) && X.appendApplication(app, b)
    @test values_of(X.getContainsApplication(app)) == [a, b] && a.application == app
    @test X.appendApplication(app, a) && values_of(app.members) == [a, b]
    @test X.firstApplication(app, b) && values_of(app.members) == [b, a] &&
        !X.firstApplication(other, a)
    @test X.getMemberApplication(app, name("bee")) == b &&
        X.getMemberApplication(app, name("x")) === nothing
    @test X.applicationFrame(a, other) && values_of(other.members) == [a] &&
        values_of(app.members) == [b]
    @test X.deleteApplication(app, b) && X.isNil(b.application) &&
        !X.deleteApplication(app, b)
end

@testset "leader" begin                                    # application.c leaderApplication
    app, fr, second = an_application("led"), a_frame("a"), a_frame("b")
    @test X.leaderApplication(app, fr) && app.leader == fr && fr.application == app
    @test X.leaderApplication(app, second) && X.isNil(fr.application) &&
        app.leader == second
    @test X.deleteApplication(app, second) && X.isNil(app.leader)
end

@testset "modal" begin                                     # application.c modalApplication; frame.c modalFrame
    app, a, b = an_application("modal"), a_frame("a"), a_frame("b")
    X.appendApplication(app, a)
    X.appendApplication(app, b)
    @test X.getModalApplication(app) === nothing
    @test X.modalFrame(a, X.NAME_application) && X.getModalApplication(app) == a
    @test X.blockedByModalFrame(b) === nothing             # it is not open
    a.status = X.NAME_window
    @test X.blockedByModalFrame(b) == a && X.blockedByModalFrame(a) === nothing
    a.status = X.NAME_unmapped
    @test X.modalFrame(a, X.NAME_transient) && isempty(values_of(app.modal))
    @test X.resetApplication(app) && X.isNil(app.modal) &&
        X.getModalApplication(app) === nothing
end
