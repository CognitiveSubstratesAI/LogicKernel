# ORIGINAL: swipl-devel's scripts/upload-pack (vendor/swipl-devel/scripts/upload-pack, S13FOLD2) on a pack in a local git repository, no network.
# test/core_lang/test_s13fold2_upload_pack.jl — the script asks three questions: with the answers y, y, n it tags the version, signed, and pushes the tag to
# the repository's own remote, here a directory. With y, n, y it gives `swipl` its goals on standard input: here a `swipl` of PATH that
# only writes them down (the repository is a clone of this package's, which makes no commit; the script reads pack.pl of the working tree), since the script installs from github.com. No kernel is started; that pack_install/2 works is the pack tests' matter.
using Test, LogicKernel

const _UP_SCRIPT = joinpath(
    pkgdir(LogicKernel), "vendor", "swipl-devel", "scripts", "upload-pack"
)

const _UP_ROOT = pkgdir(LogicKernel)
if Sys.isunix() && ispath(joinpath(_UP_ROOT, ".git")) && Sys.which("git") !== nothing &&
    Sys.which("ssh-keygen") !== nothing
    @testset "S13FOLD2 upload-pack tags, pushes and installs a pack" begin
        mktempdir() do dir
            pack, remote, bin = joinpath(dir, "hello"),
            joinpath(dir, "remote.git"),
            joinpath(dir, "bin")
            mkdir(bin)
            run(`git clone -q --shared --no-checkout $_UP_ROOT $pack`)
            run(`git clone -q --shared --bare --no-tags $_UP_ROOT $remote`)
            # git looks at no configuration but the one made here; the tag is signed with a key made here
            env = (
                "PATH" => string(bin, ':', ENV["PATH"]), "HOME" => dir,
                "GITHUBUSER" => "somebody",
                "GIT_CONFIG_GLOBAL" => joinpath(dir, "gitconfig"),
                "GIT_CONFIG_NOSYSTEM" => "1", "GIT_TERMINAL_PROMPT" => "0"
            )
            sh(cmd) = readchomp(addenv(Cmd(cmd; dir=pack), env...))
            run(
                pipeline(
                    `ssh-keygen -q -t ed25519 -N "" -f $(joinpath(dir, "key"))`;
                    stdout=devnull
                )
            )
            write(
                joinpath(dir, "gitconfig"),
                """
                [user]
                    name = Test
                    email = test@example.com
                    signingkey = $(joinpath(dir, "key.pub"))
                [gpg]
                    format = ssh
                """
            )
            sh(`git remote set-url origin $remote`)
            old = sh(`git tag`)                             # the package's own tags; a clone without them would do as well
            write(
                joinpath(pack, "pack.pl"),
                "name(hello).\nversion('1.2.3').\ntitle('Hello').\n"
            )
            write(joinpath(bin, "swipl"), "#!/bin/sh\ncat > '$(joinpath(dir, "goals"))'\n")
            chmod(joinpath(bin, "swipl"), 0o755)

            "The script in the pack's directory with `answers` on standard input: its status and output."
            function upload(answers)
                out = IOBuffer()
                cmd = addenv(Cmd(`bash $_UP_SCRIPT`; dir=pack), env...)
                p = run(
                    pipeline(
                        ignorestatus(cmd); stdin=IOBuffer(answers), stdout=out, stderr=out
                    )
                )
                return p.exitcode, String(take!(out))
            end

            @test upload("n\n") == (1, "Package and upload hello, version 1.2.3? (y/n) ")
            @test sh(`git tag`) == old

            status, out = upload("what\ny\ny\nn\n")
            @test status == 0
            @test contains(out, "Please answer yes or no\n")
            @test contains(out, "Tag repository with V1.2.3? (y/n) ")
            @test contains(
                out, "Install from https://github.com/somebody/hello/archive/V1.2.3.zip? "
            )
            @test sh(`git --git-dir=$remote rev-parse V1.2.3^\{commit\}`) ==
                sh(`git rev-parse HEAD`)
            tag = sh(`git --git-dir=$remote cat-file tag V1.2.3`)
            @test contains(tag, "Pack release tag for 1.2.3") &&
                contains(tag, "BEGIN SSH SIGNATURE")
            @test !ispath(joinpath(dir, "goals"))

            @test first(upload("y\nn\ny\n")) == 0
            @test read(joinpath(dir, "goals"), String) ==
                "catch(pack_remove(hello), _, true).\n" *
                  "pack_install('https://github.com/somebody/hello/archive/V1.2.3.zip', [interactive(false)]).\n"
        end
    end
else
    @info "test_s13fold2_upload_pack: no git repository, git or ssh-keygen here; upload-pack is not tried"
end
