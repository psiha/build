################################################################################
#
# PSI standalone build preamble.
#
# Copyright (c) Domagoj Saric.
#
################################################################################
# What a psi library needs to configure on its own, stated once: the Boost
# version, how the Boost libraries and the sibling psi libraries are fetched and
# the Boost::boost aggregate target. A library's CMakeLists.txt keeps only the
# bootstrap this file cannot carry itself (CPM and a pinned psi.build):
#
#   include( <CPM.cmake> )
#   CPMAddPackage( "gh:psiha/build#<commit>" )
#   include( ${build_SOURCE_DIR}/standalone_preamble.cmake )
#   PSI_add_boost( assert config core )
#   PSI_add_psi( config_ex err )
#   PSI_add_boost_aggregate( assert config core )
#
# The version variables below may be set before the include.
# PSI_add_boost and PSI_add_psi are macros, so CPM's <name>_SOURCE_DIR variables
# reach the caller; arguments after PACKAGE_ARGUMENTS go to every
# CPMAddPackage call (its own OPTIONS keyword included).
################################################################################

if ( NOT DEFINED PSI_boost_version )
    set( PSI_boost_version boost-1.93.0 )
endif()

foreach( library IN ITEMS config_ex err functionoid std_fix )
    if ( NOT DEFINED PSI_${library}_version )
        set( PSI_${library}_version master )
    endif()
endforeach()

# PSI_add_boost( <library>... [PACKAGE_ARGUMENTS <CPMAddPackage argument>...] )
macro( PSI_add_boost )
    cmake_parse_arguments( _psi_boost "" "" "PACKAGE_ARGUMENTS" ${ARGN} )
    foreach( _psi_library IN LISTS _psi_boost_UNPARSED_ARGUMENTS )
        CPMAddPackage( URI "gh:boostorg/${_psi_library}#${PSI_boost_version}" ${_psi_boost_PACKAGE_ARGUMENTS} )
    endforeach()
endmacro()

# PSI_add_psi( <library>... [PACKAGE_ARGUMENTS <CPMAddPackage argument>...] )
macro( PSI_add_psi )
    cmake_parse_arguments( _psi_sibling "" "" "PACKAGE_ARGUMENTS" ${ARGN} )
    foreach( _psi_library IN LISTS _psi_sibling_UNPARSED_ARGUMENTS )
        if ( NOT DEFINED PSI_${_psi_library}_version )
            message( FATAL_ERROR "PSI_add_psi: no version is stated for '${_psi_library}'" )
        endif()
        CPMAddPackage( URI "gh:psiha/${_psi_library}#${PSI_${_psi_library}_version}" ${_psi_sibling_PACKAGE_ARGUMENTS} )
    endforeach()
endmacro()

# PSI_add_boost_aggregate( <library>... ) : Boost::boost over the given Boost::
# targets (if the project does not have one), with config_ex's headers if fetched.
function( PSI_add_boost_aggregate )
    if ( TARGET Boost::boost )
        return()
    endif()
    add_library( Boost::boost INTERFACE IMPORTED )
    foreach( library IN LISTS ARGN )
        target_link_libraries( Boost::boost INTERFACE Boost::${library} )
    endforeach()
    if ( DEFINED config_ex_SOURCE_DIR )
        target_include_directories( Boost::boost INTERFACE "${config_ex_SOURCE_DIR}/include" )
    endif()
endfunction()
