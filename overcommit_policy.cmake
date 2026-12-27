################################################################################
#
# PSI malloc overcommit policy.
#
# Copyright (c) Domagoj Saric.
#
################################################################################
# https://www.etalabs.net/overcommit.html
#
# Sets PSI_overcommit_compile_definitions from the cache entry
# PSI_MALLOC_OVERCOMMIT_POLICY (Disabled, Partial or Full; the platform default
# if the project has not set it). It adds no compiler or linker option, so a
# project that does not include build_options.cmake can include this file alone
# (after project(), which determines the platform).
#
# Platform defaults:
#  - Windows (phone variants included) does not overcommit: OOM conditions can
#    be reliably caught and handled there.
#  - Apple: iOS' "jetsam" mechanism is very similar to Android's overcommit
#    policy and is not configurable through public APIs; OSX uses a very similar
#    one ("memorystatus").
#    http://newosxbook.com/articles/MemoryPressure.html
#    https://developer.apple.com/library/content/documentation/Performance/Conceptual/ManagingMemory/Articles/AboutMemory.html
#  - Android has the most extreme policy, "allow all allocations even if no
#    RAM and swap is available": omit all allocation failure handling there.
#    https://groups.google.com/forum/#!topic/android-porting/l--HZ0urKVk
#    https://bugzilla.mozilla.org/show_bug.cgi?id=600939
#  - Emscripten depends on its ABORTING_MALLOC and ALLOW_MEMORY_GROWTH
#    settings.
#    https://github.com/emscripten-core/emscripten/blob/master/src/settings.js
#  - Linux (and anything else) has a configurable policy.
#    https://www.kernel.org/doc/html/v5.1/vm/overcommit-accounting.html
#    https://news.ycombinator.com/item?id=2544387
#    http://elinux.org/images/a/a3/CELF_AvoidOOM.pdf
################################################################################

if ( EMSCRIPTEN )
    set( PSI_MALLOC_OVERCOMMIT_POLICY_default Partial )
elseif ( WIN32 )
    set( PSI_MALLOC_OVERCOMMIT_POLICY_default Disabled )
elseif ( APPLE OR ANDROID )
    set( PSI_MALLOC_OVERCOMMIT_POLICY_default Full )
else()
    set( PSI_MALLOC_OVERCOMMIT_POLICY_default Partial )
endif()

set( PSI_MALLOC_OVERCOMMIT_POLICY ${PSI_MALLOC_OVERCOMMIT_POLICY_default} CACHE STRING "Assumed OS policy/implementation WRT memory allocation overcommit" )
set_property( CACHE PSI_MALLOC_OVERCOMMIT_POLICY PROPERTY STRINGS Disabled Partial Full )
set( PSI_overcommit_compile_definitions
    PSI_OVERCOMMIT_Disabled=0
    PSI_OVERCOMMIT_Partial=1
    PSI_OVERCOMMIT_Full=2
    PSI_MALLOC_OVERCOMMIT=PSI_OVERCOMMIT_${PSI_MALLOC_OVERCOMMIT_POLICY}
)
if ( PSI_MALLOC_OVERCOMMIT_POLICY STREQUAL Full )
    list( APPEND PSI_overcommit_compile_definitions PSI_NOEXCEPT_EXCEPT_BADALLOC=noexcept )
else()
    list( APPEND PSI_overcommit_compile_definitions PSI_NOEXCEPT_EXCEPT_BADALLOC= )
endif()
