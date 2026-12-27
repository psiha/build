################################################################################
#
# PSI Main build (compiler&linker) options file.
#
# Copyright (c) Domagoj Saric.
#
################################################################################


################################################################################
#
# add_compile_options()
#
################################################################################

# Similar to the builtin add_compile_options, but receives build configuration as a first
# parameter. Abstracts-away usage of generator expressions.
function( PSI_add_compile_options configuration )
    # Implementation note:
    # The builtin add_compile_options() seems broken (w/ CMake 3.5.2) when used
    # with multiple options: the "$<1" and ">" suffix end up in the compiler
    # options.
    # https://cmake.org/cmake/help/v3.5/command/add_compile_options.html
    # https://cmake.org/pipermail/cmake-developers/2012-August/016617.html
    # http://stackoverflow.com/a/35361099/6041906
    #                                         (14.05.2016.) (Domagoj Saric)
    foreach( arg ${ARGN} )
        add_compile_options( $<$<CONFIG:${configuration}>:${arg}> )
    endforeach()
endfunction()

function( PSI_target_compile_options configuration target visibility )
    foreach( arg ${ARGN} )
        target_compile_options( ${target} ${visibility} $<$<CONFIG:${configuration}>:${arg}> )
    endforeach()
endfunction()

# Similar to the builtin add_compile_options, but applies given options
# only to the c++ sources.
function( PSI_add_cxx_compile_options )
    if( ${CMAKE_GENERATOR} MATCHES "Visual Studio" )
        add_compile_options( ${ARGV} )
    else()
        foreach( arg ${ARGV} )
            add_compile_options( $<$<COMPILE_LANGUAGE:CXX>:${arg}> )
        endforeach()
    endif()
endfunction()

# Behaves as the combination of PSI_add_compile_options and
# PSI_add_cxx_compile_options - it applies given options only to
# C++ sources for a given build configuration.
function( PSI_add_cxx_compile_options_for_config configuration )
    if( ${CMAKE_GENERATOR} MATCHES "Visual Studio" )
        foreach( arg ${ARGN} )
            add_compile_options( $<$<CONFIG:${configuration}>:${arg}> )
        endforeach()
    else()
        foreach( arg ${ARGN} )
            add_compile_options( $<$<AND:$<CONFIG:${configuration}>,$<COMPILE_LANGUAGE:CXX>>:${arg}> )
        endforeach()
    endif()
endfunction()

# Removes options from the COMPILE_OPTIONS or LINK_OPTIONS property of the current directory (scope DIRECTORY) or of a
# target (scope "TARGET;<target>"). An option goes only if it is set as given: removing -MD leaves -MDd. With a
# configuration, it is the option as the PSI_*_options functions set it for that configuration.
function( PSI_remove_options scope property configuration )
    get_property( options ${scope} PROPERTY ${property} )
    foreach( option ${ARGN} )
        if ( configuration )
            # NOTE: do NOT toupper - the CONFIG generator expression is case-sensitive with VS generators and the
            # options were set with mixed-case configuration names (DevRelease, not DEVRELEASE).
            set( option "$<$<CONFIG:${configuration}>:${option}>" )
        endif()
        list( REMOVE_ITEM options "${option}" )
    endforeach()
    set_property( ${scope} PROPERTY ${property} ${options} )
endfunction()

# Removes already set compile options for a given configuration.
# Useful for unsetting flags set with the PSI_add_compile_options
function( PSI_remove_compile_options_for_config configuration )
    PSI_remove_options( DIRECTORY COMPILE_OPTIONS "${configuration}" ${ARGN} )
endfunction()

# Removes given compile options if they are already set.
# Useful for undoing CMake's builtin add_compile_options.
function( PSI_remove_compile_options )
    PSI_remove_options( DIRECTORY COMPILE_OPTIONS "" ${ARGN} )
endfunction()

# Removes given compile options from given target for given build type.
# Useful for undoing CMake's builtin target_compile_options
function( PSI_target_remove_compile_options_for_config target configuration )
    PSI_remove_options( "TARGET;${target}" COMPILE_OPTIONS "${configuration}" ${ARGN} )
endfunction()

# Removes given compile options from given target.
# Useful for undoing CMake's builtin target_compile_options
function( PSI_target_remove_compile_options target )
    PSI_remove_options( "TARGET;${target}" COMPILE_OPTIONS "" ${ARGN} )
endfunction()

################################################################################
#
# add_link_options()
#
################################################################################

# Similar to CMake's builtin add_link_options, but applies given options only
# to the given build type.
function( PSI_add_link_options configuration )
    foreach( arg ${ARGN} )
        add_link_options( $<$<CONFIG:${configuration}>:${arg}> )
    endforeach()
endfunction()

function( PSI_target_link_options configuration target visibility )
    foreach( arg ${ARGN} )
        target_link_options( ${target} ${visibility} $<$<CONFIG:${configuration}>:${arg}> )
    endforeach()
endfunction()

# Removes given link options for given build type.
# Useful for undoing the effect of PSI_add_link_options
function( PSI_remove_link_options_for_config configuration )
    PSI_remove_options( DIRECTORY LINK_OPTIONS "${configuration}" ${ARGN} )
endfunction()

# Removes given link options.
# Useful for undoing CMake's builtin add_link_options.
function( PSI_remove_link_options )
    PSI_remove_options( DIRECTORY LINK_OPTIONS "" ${ARGN} )
endfunction()

# Removes given link options from given target for given build type.
# Useful for undoing CMake's builtin target_link_options.
function( PSI_target_remove_link_options_for_config target configuration )
    PSI_remove_options( "TARGET;${target}" LINK_OPTIONS "${configuration}" ${ARGN} )
endfunction()

# Removes given link options from given target.
# Useful for undoing CMake's builtin target_link_options.
function( PSI_target_remove_link_options target )
    PSI_remove_options( "TARGET;${target}" LINK_OPTIONS "" ${ARGN} )
endfunction()

# w/ LTO enabled w/ non-Xcode generators/build environment debug symbols (i.e.
# the intermediate files containing them) "vanish" - to workaround this we
# order the linker to save the final .obj
# https://clang.llvm.org/docs/CommandGuide/clang.html#cmdoption-flto
# https://github.com/llvm/llvm-project/issues/113973
# https://stackoverflow.com/questions/71610020/debugger-doesnt-locate-symbols-in-source-when-interprocedural-optimization-is-e
# Have to place this function here (instead of the OSX toolchain) since there
# is no way w/ CMake to checkwhether a function exists (and provide a dummy
# implementation otherwise).
function( PSI_target_fix_debug_symbols_for_osx_lto target )
  if ( APPLE AND NOT CMAKE_GENERATOR STREQUAL "Xcode" ) # for simplicity do not check whether LTO is enabled 
    target_link_options( ${target} PRIVATE -Wl,-object_path_lto,${CMAKE_BINARY_DIR}/${target}_lto.o )
    # This step is not strictly necessary when using the default/Apple linker
    # (it produces a single lto .o file which the debugger is able to pickup)
    # but is with LLVM's lld (which produces an LTO directory with many .o
    # files).
    add_custom_command( TARGET ${target} POST_BUILD COMMAND dsymutil $<TARGET_FILE:${target}> VERBATIM )
  endif()
endfunction()

################################################################################
# LTO mode
################################################################################

# PSI_compiler_LTO and PSI_linker_LTO are the toolchain's default mode (ThinLTO
# where there is one). This sets <compile_var> and <link_var> to the flags of
# the requested mode, so a project can pick one per configuration:
#   PSI_lto_flags( full compile_lto link_lto )
#   PSI_add_compile_options( Release ${compile_lto} )
#   PSI_add_link_options   ( Release ${link_lto}    )
# "thin" is the default flags; "full" is the same flags with -flto=full and
# without PSI_linker_LTO_thin_only (the ThinLTO cache, cache policy and job
# count). Toolchains without ThinLTO (GCC, cl.exe) have one mode and get their
# flags for either.
function( PSI_lto_flags mode compile_var link_var )
    if ( NOT mode MATCHES "^(full|thin)$" )
        message( FATAL_ERROR "PSI_lto_flags: mode must be full or thin, not '${mode}'" )
    endif()
    set( compile_flags ${PSI_compiler_LTO} )
    set( link_flags    ${PSI_linker_LTO}   )
    if ( mode STREQUAL "full" AND THIN_LTO_SUPPORTED )
        list( TRANSFORM compile_flags REPLACE "^-flto=thin$" "-flto=full" )
        list( TRANSFORM link_flags    REPLACE "^-flto=thin$" "-flto=full" )
        list( REMOVE_ITEM link_flags ${PSI_linker_LTO_thin_only} )
    endif()
    set( ${compile_var} ${compile_flags} PARENT_SCOPE )
    set( ${link_var}    ${link_flags}    PARENT_SCOPE )
endfunction()

################################################################################
# default options
################################################################################

# http://www.cmake.org/Wiki/CMake_Cross_Compiling
# https://cmake.org/cmake/help/latest/manual/cmake-toolchains.7.html
# http://stackoverflow.com/questions/12802377/in-cmake-how-can-i-find-the-directory-of-an-included-file
if ( WIN32 ) # TODO: add detection of Windows Phone / Windows Universal platform
    include( "${CMAKE_CURRENT_LIST_DIR}/toolchains/windows.toolchain.cmake" )
elseif( APPLE AND NOT iOS )
    include( "${CMAKE_CURRENT_LIST_DIR}/toolchains/osx.toolchain.cmake" )
elseif( ${CMAKE_SYSTEM_NAME} MATCHES "Linux" )
    include( "${CMAKE_CURRENT_LIST_DIR}/toolchains/linux.toolchain.cmake" )
elseif( ANDROID_TOOLCHAIN ) # PSI android.toolchain.cmake does not define this variable, while native Android Studio toolchain does
    include( "${CMAKE_CURRENT_LIST_DIR}/toolchains/android-studio.toolchain.cmake" )
elseif( EMSCRIPTEN )
    include( "${CMAKE_CURRENT_LIST_DIR}/toolchains/emscripten.cmake" )
else()
    # Android and iOS (crosscompiling platforms) have to specify the toolchain
    # file explicitly.
endif()


include( "${CMAKE_CURRENT_LIST_DIR}/overcommit_policy.cmake" )
list( APPEND PSI_common_compile_definitions ${PSI_overcommit_compile_definitions} )

# https://gitlab.kitware.com/cmake/cmake/-/issues/25725
# https://github.com/llvm/llvm-project/issues/83435
#...and yet and yet...still w/ Clang 19.5 VS 17.14.16
if ( CMAKE_CXX_COMPILER_ID MATCHES Clang AND CMAKE_CXX_COMPILER_FRONTEND_VARIANT MATCHES MSVC )
    # the one statement of the dialect for this driver (it does not take /std:c++latest); it comes after CMake's own
    # standard flag, so it also raises targets that ask for an older standard
    add_compile_options(
        $<$<COMPILE_LANGUAGE:CXX>:/clang:-std=gnu++2c>
        $<$<COMPILE_LANGUAGE:C>:/clang:-std=gnu2x>
    )
else()
    set( CMAKE_CXX_STANDARD 26 )
endif()
set( CMAKE_C_STANDARD     23 )
set( CMAKE_CXX_EXTENSIONS ON )

set( PSI_compiler_dev_release_flags ${PSI_compiler_release_flags} )
# -DNDEBUG is added to the release flags below. It is still there when this file is included again by a nested project
# and no toolchain file sets the flags anew (iOS).
list( REMOVE_ITEM PSI_compiler_dev_release_flags -DNDEBUG )
if ( CLANG_CL )
    # The debug runtime, except for a target compiled with a sanitizer, which clang-cl does not support with it: that one
    # gets the release runtime with the basic iterator checks. CMake decides it per target when it generates the build,
    # so the project can add the sanitizer after this file, for the whole project or for one target. All targets linked
    # into one binary need the same answer (lld-link reports a mismatch).
    list( REMOVE_ITEM PSI_compiler_dev_release_flags -MD )
    if ( "${CMAKE_CXX_FLAGS} ${CMAKE_CXX_FLAGS_DEVRELEASE}" MATCHES "fsanitize=" )
        set( PSI_compiler_uses_sanitizer 1 )
    else()
        set( PSI_compiler_uses_sanitizer $<BOOL:$<FILTER:$<TARGET_PROPERTY:COMPILE_OPTIONS>,INCLUDE,fsanitize=>> )
    endif()
    if ( NOT PSI_DO_NOT_ADD_DEFAULT_BUILD_FLAGS )
        set( CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<AND:$<CONFIG:DevRelease>,$<NOT:${PSI_compiler_uses_sanitizer}>>:Debug>DLL" )
        add_compile_definitions( $<$<AND:$<CONFIG:DevRelease>,${PSI_compiler_uses_sanitizer}>:_ITERATOR_DEBUG_LEVEL=1> )
    endif()
else()
    if ( MSVC )
        string( REPLACE "MD" "MDd" PSI_compiler_dev_release_flags "${PSI_compiler_dev_release_flags}" )
    endif()
    list( APPEND PSI_compiler_dev_release_flags -D_DEBUG )
endif()
list( APPEND PSI_compiler_dev_release_flags ${PSI_stl_dev_release_defines} )
list( APPEND PSI_compiler_release_flags -DNDEBUG )
if( NOT PSI_DO_NOT_ADD_DEFAULT_BUILD_FLAGS )
    PSI_add_compile_options( Debug      ${PSI_compiler_debug_flags}       ${PSI_compiler_debug_symbols} )
    PSI_add_compile_options( Release    ${PSI_compiler_release_flags}                                   )
    PSI_add_compile_options( DevRelease ${PSI_compiler_dev_release_flags} ${PSI_compiler_debug_symbols} )

    add_compile_options    ( ${PSI_common_compiler_options} ${PSI_default_warnings}             )
    add_compile_definitions( ${PSI_common_compile_definitions}                                  )
    add_link_options       ( ${PSI_common_link_options}                                         )
    PSI_add_link_options   ( Debug      ${PSI_linker_debug_symbols}                             )
    PSI_add_link_options   ( Release    ${PSI_linker_release_flags}                             )
    PSI_add_link_options   ( DevRelease ${PSI_linker_release_flags} ${PSI_linker_debug_symbols} )
endif()
