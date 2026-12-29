// Compile-time test, needs no build system:
//   c++ -std=c++20 -I include -fsyntax-only test/datasizeof.cpp
//   cl  -std:c++20 -I include -Zs           test/datasizeof.cpp
#include <psi/build/datasizeof.hpp>
#include <psi/build/no_unique_address.hpp>

#include <cstdint>

namespace
{
    struct empty      {};
    struct c_like     { std::uint64_t a  ; std::uint32_t b  ; };
    struct with_init  { std::uint64_t a{}; std::uint32_t b{}; };
    struct last_byte  { std::uint64_t a{}; std::uint8_t  b{}; };
    struct no_padding { std::uint64_t a{}; std::uint64_t b{}; };
    struct derived    : c_like     { std::uint8_t c; };
    struct closed final : no_padding { std::uint8_t c; };
    struct alignas( 32 ) over_aligned { std::uint32_t a{}; };
    template <typename T, typename U> struct two { T a{}; U b{}; };

    // What the compiler really does with the padding.
    template <typename T>
    struct followed { PSI_NO_UNIQUE_ADDRESS T object; std::uint8_t next; };
    template <typename T>
    inline constexpr bool agrees{ ( sizeof( followed<T> ) == sizeof( T ) ) == ( __datasizeof( T ) < sizeof( T ) ) };
    static_assert( agrees<last_byte   > );
    static_assert( agrees<over_aligned> );
    static_assert( agrees<empty       > );

#ifdef _MSC_VER // the MSVC ABI does not reuse the padding
    inline constexpr bool reused{ false };
#else
    inline constexpr bool reused{ true  };
#endif

    static_assert( __datasizeof( empty                            ) ==  0                   );
    static_assert( __datasizeof( c_like                           ) == 16                   );
    static_assert( __datasizeof( with_init                        ) == ( reused ? 12 : 16 ) );
    static_assert( __datasizeof( last_byte                        ) == ( reused ?  9 : 16 ) );
    static_assert( __datasizeof( no_padding                       ) == 16                   );
    static_assert( __datasizeof( derived                          ) == ( reused ? 17 : 24 ) );
    static_assert( __datasizeof( closed                           ) == ( reused ? 17 : 24 ) );
    static_assert( __datasizeof( over_aligned                     ) == ( reused ?  4 : 32 ) );
    static_assert( __datasizeof( two<std::uint64_t, std::uint8_t> ) == ( reused ?  9 : 16 ) );
    static_assert( __datasizeof( std::uint32_t                    ) ==  4                   );
    static_assert( __datasizeof( std::uint32_t[ 3 ]               ) == 12                   );
} // anonymous namespace
