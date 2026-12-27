################################################################################
#
# PSI Linux CMake tool chain file.
#
# Copyright (c) Domagoj Saric.
#
################################################################################

# MACOSX_RPATH

set( CPACK_SYSTEM_NAME "Linux" )

set( LINUX true )

set( PSI_os_suffix Linux )

if( NOT DEFINED PSI_ABI )
    if ( ${CMAKE_SIZEOF_VOID_P} EQUAL 8 )
        if ( ${CMAKE_SYSTEM_PROCESSOR} STREQUAL "aarch64" )
            set( PSI_ABI_DEFAULT aarch64 )
        else()
            set( PSI_ABI_DEFAULT x64 )
        endif()
    else()
        set( PSI_ABI_DEFAULT x86 )
    endif()

    set( PSI_ABI ${PSI_ABI_DEFAULT} CACHE STRING "Build architecture / ABI" )
    set_property( CACHE PSI_ABI PROPERTY STRINGS "x64" "x86" "aarch64" )

endif()

if( "${CMAKE_CXX_COMPILER_ID}" STREQUAL "Clang" )
    include( "${CMAKE_CURRENT_LIST_DIR}/clang.cmake" )
else()
    include( "${CMAKE_CURRENT_LIST_DIR}/gcc.cmake" )
endif()

set( PSI_LIBCPP_LOCATION /usr/include/c++/v1 )
include( ${CMAKE_CURRENT_LIST_DIR}/gcc_compatibles_stl.cmake )

option( PSI_STATIC_LIBC "Link all binaries statically with libc and libc++" false )

if( ${PSI_STATIC_LIBC} )
    list( APPEND PSI_common_link_options -static )
    if( ${PSI_CPP_LIBRARY} STREQUAL "stdc++" )
        list( APPEND PSI_common_link_options -static-libstdc++ -static-libgcc )
    elseif( ${PSI_CPP_LIBRARY} STREQUAL "libc++" )
        list( APPEND PSI_common_link_options -s c++ pthread dl c++abi unwind c dl m )
    endif()
endif()

set( PSI_arch_include_dir "${CMAKE_CURRENT_LIST_DIR}/linux" )
include( "${PSI_arch_include_dir}/${PSI_ABI}.abi.cmake" )

list( APPEND PSI_common_link_options $<$<CONFIG:RELEASE>:-Wl,--gc-sections> )

set( PSI_USE_LINKER "default" CACHE STRING "Linker to use" )
set_property( CACHE PSI_USE_LINKER PROPERTY STRINGS "default" "gold" "lld" )

# Whole-program LTO visibility (lld/gold) - https://clang.llvm.org/docs/LTOVisibility.html
# Caveat: it makes the link treat every class with default visibility - including
# the C++ standard library's and any third-party library's - as if the link
# saw all of its derived classes, so whole-program devirtualization turns a
# virtual call with a single override inside the LTO unit into a direct call
# to that override. That is only correct when no polymorphic object of such a
# class is created or destroyed outside the LTO unit: not inside a shared
# library (the standard library's own .so included: std::shared_ptr control
# blocks, std::filesystem directory iterators, std::promise shared state) and
# not by non-LTO objects linked in. Otherwise calls are devirtualized to the
# wrong override - e.g. a std::shared_ptr destroyed with another type's
# deleter. Enable it only for self-contained static links. Classes compiled
# with hidden visibility (-fvisibility=hidden, the default here) keep
# whole-program devirtualization without it; classes marked
# [[clang::lto_visibility_public]] are excluded from it either way. Mach-O
# and COFF links are not given this option (on COFF, LTO visibility does not
# follow symbol visibility in the first place). With PSI_USE_LINKER "default"
# the option has no effect.
option( PSI_LTO_WHOLE_PROGRAM_VISIBILITY "Link LTO targets with whole-program visibility (lld/gold; unsafe when polymorphic objects are created outside the LTO unit, see the toolchain file)" OFF )

if ( NOT PSI_USE_LINKER STREQUAL "default" )
    list( APPEND PSI_common_link_options -fuse-ld=${PSI_USE_LINKER} )
    list( APPEND PSI_common_link_options $<$<CONFIG:RELEASE>:-Wl,--icf=all> )

    if ( PSI_USE_LINKER STREQUAL "gold" AND CLANG )
        set( PSI_linker_LTO           ${PSI_linker_LTO_gold} )
        set( PSI_linker_LTO_thin_only ${PSI_linker_LTO_gold} )
        if ( PSI_LTO_WHOLE_PROGRAM_VISIBILITY )
            list( APPEND PSI_linker_LTO -Wl,-plugin-opt,whole-program-visibility )
        endif()
    elseif ( PSI_USE_LINKER STREQUAL "lld" )
        list( APPEND PSI_linker_LTO -Wl,--lto-O3 -Wl,--lto-CGO3 )
        if ( PSI_LTO_WHOLE_PROGRAM_VISIBILITY )
            list( APPEND PSI_linker_LTO -Wl,--lto-whole-program-visibility )
        endif()
        list( APPEND PSI_common_link_options $<$<CONFIG:RELEASE>:-Wl,-O3> )
    endif()
endif()

################################################################################
# Packed relative relocations (DT_RELR)
# A position independent executable or shared object has a relative relocation
# for every pointer-sized value that holds an address of its own image (vtables,
# tables of function pointers, ...). By default each one is a 24 byte
# `.rela.dyn` record, which costs file size, page cache and loader work at every
# start. DT_RELR stores them as a bitmap, typically two orders of magnitude
# smaller.
# The price is a loader that knows DT_RELR (glibc 2.36 and later, musl 1.2.4 and
# later). The link records it as a requirement on the symbol version
# GLIBC_ABI_DT_RELR, so an older loader refuses the binary with a clear message
# instead of misbehaving. That requirement is raised by whoever builds the
# binary, so it is turned on only if the C library the build uses is glibc 2.36
# or later, and only if the linker takes the option (probed with warnings as
# errors, as some linkers only warn about a -z keyword they do not know).
# Only Release links are affected. Set the option OFF to build for loaders
# older than the build host's.
################################################################################

option( PSI_PACK_RELATIVE_RELOCS "Link Release binaries with packed relative relocations (-z pack-relative-relocs); needs a loader that knows DT_RELR (glibc 2.36+) at run time" ON )

if ( PSI_PACK_RELATIVE_RELOCS )
    include( CheckCXXSourceCompiles )
    include( CheckLinkerFlag )
    check_cxx_source_compiles( "#include <features.h>\n#if !defined( __GLIBC__ ) || !__GLIBC_PREREQ( 2, 36 )\n#error no DT_RELR in this C library\n#endif\nint main() {}" PSI_LIBC_HAS_DT_RELR )
    # check_linker_flag replaces CMAKE_REQUIRED_LINK_OPTIONS with its argument, so
    # the choice of linker and the treatment of warnings as errors go in it
    set( PSI_relr_probe_options LINKER:--fatal-warnings LINKER:-z,pack-relative-relocs )
    if ( NOT PSI_USE_LINKER STREQUAL "default" )
        list( PREPEND PSI_relr_probe_options -fuse-ld=${PSI_USE_LINKER} )
    endif()
    check_linker_flag( CXX "${PSI_relr_probe_options}" PSI_LINKER_HAS_PACK_RELATIVE_RELOCS )
    if ( PSI_LIBC_HAS_DT_RELR AND PSI_LINKER_HAS_PACK_RELATIVE_RELOCS )
        list( APPEND PSI_common_link_options $<$<CONFIG:RELEASE>:-Wl,-z,pack-relative-relocs> )
    endif()
endif()

################################################################################
# malloc overcommit policy
# Linux has a 'configurable' overcommit policy.
# https://www.kernel.org/doc/html/v5.1/vm/overcommit-accounting.html
# https://www.etalabs.net/overcommit.html
# https://news.ycombinator.com/item?id=2544387
# http://elinux.org/images/a/a3/CELF_AvoidOOM.pdf
################################################################################

set( PSI_MALLOC_OVERCOMMIT_POLICY_default Partial )


################################################################################
# PSI_setup_target_for_arch()
################################################################################

function( PSI_setup_target_for_arch target base_target_name arch )
  set_property( TARGET ${target} PROPERTY ARCHIVE_OUTPUT_DIRECTORY_RELEASE "${PROJECT_BINARY_DIR}/lib" )
  set_property( TARGET ${target} PROPERTY LIBRARY_OUTPUT_DIRECTORY_RELEASE "${PROJECT_BINARY_DIR}/lib" )
  set_property( TARGET ${target} PROPERTY OUTPUT_NAME                      "${base_target_name}_${PSI_os_suffix}" )
endfunction()
