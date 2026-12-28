#pragma once

#include <psi/build/disable_warnings.hpp>
#include <psi/build/no_unique_address.hpp>

#include <cstddef>

// __datasizeof( T ): the size of the type T without the padding at its end that
// the ABI lets another object use, i.e. the offset at which the compiler puts a
// char behind a [[no_unique_address]] member of type T. It is 0 for an empty
// type, sizeof( T ) for a C-like struct in the Itanium ABI and for most types
// in the MSVC ABI.
// A copy of a whole T (memcpy, placement new) can write all of sizeof( T ).
//
// Clang's keyword of the same name is not used (libc++ does not use it either):
// it is 1 for an empty type (https://github.com/llvm/llvm-project/issues/94816),
// and with Clang-CL it leaves out padding of alignas types that is not reused.
namespace psi::build::detail
{
    PSI_WARNING_DISABLE_PUSH()
    PSI_WARNING_GCC_OR_CLANG_DISABLE( -Winvalid-offsetof ) // supported for every type without a virtual base

    template <typename T>
    struct first_padding_byte
    {
        PSI_NO_UNIQUE_ADDRESS T    object;
                              char padding;
    };

    template <typename T>
    inline constexpr std::size_t datasizeof{ offsetof( first_padding_byte<T>, padding ) };

    PSI_WARNING_DISABLE_POP()
} // namespace psi::build::detail

#define __datasizeof( ... ) ( ::psi::build::detail::datasizeof<__VA_ARGS__> )
