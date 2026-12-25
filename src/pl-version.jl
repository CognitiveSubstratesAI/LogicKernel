# UPSTREAM: swipl-devel src/pl-version.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-version.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2012, University of Amsterdam
# allow-new-artifact: a port of the pin's src/pl-version.c, read from the pin (git show 18168e62) for this file
#
# THE GIT VERSION (pl-version.c), class A of ONES: `setGITVersion`, which sets the read-only Prolog flags `version_git` and
# `cmake_build_type` from the macros of the build (`GIT_VERSION` of `version.h`, `CMAKE_BUILD_TYPE`). The version flags are set by
# `initPrologFlags` (src/os/pl-prologflag.jl), at the end of which it is called, as pl-prologflag.c:2940 does.

# PORT: pl-version.c setGITVersion
# DIVERGES: `GIT_VERSION` is cmake/GitVersion.cmake's `git describe --match "V*"` of the pin with the `V` cut, as a build of the pin
# gets it, `CMAKE_BUILD_TYPE` is the kernel's `BUILD_TYPE` (both in src/os/pl-prologflag.jl); they are always defined.
"Set the read-only flags `version_git`, the git version of the build, and `cmake_build_type` (pl-version.c `setGITVersion`)."
function setGITVersion(gd::PL_global_data{T})::Nothing where {T}
    setPrologFlag(gd, "version_git", FT_ATOM | FF_READONLY, GIT_VERSION)    # PL_set_prolog_flag("version_git", PL_ATOM|FF_READONLY, GIT_VERSION)
    setPrologFlag(gd, "cmake_build_type", FT_ATOM | FF_READONLY, BUILD_TYPE)  # PL_set_prolog_flag("cmake_build_type", PL_ATOM|FF_READONLY, CMAKE_BUILD_TYPE)
    return nothing
end
