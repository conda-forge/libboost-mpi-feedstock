#!/bin/bash

# Hints:
# http://boost.2283326.n4.nabble.com/how-to-build-boost-with-bzip2-in-non-standard-location-td2661155.html
# http://www.gentoo.org/proj/en/base/amd64/howtos/?part=1&chap=3
# http://www.boost.org/doc/libs/1_55_0/doc/html/bbv2/reference.html

# Hints for OSX:
# http://stackoverflow.com/questions/20108407/how-do-i-compile-boost-for-os-x-64b-platforms-with-stdlibc

set -x -e

INCLUDE_PATH="${PREFIX}/include"
LIBRARY_PATH="${PREFIX}/lib"

# Always build PIC code for enable static linking into other shared libraries
CXXFLAGS="${CXXFLAGS} -fPIC"

if [[ "${target_platform}" == osx* ]]; then
    TOOLSET=clang
elif [[ "${target_platform}" == linux* ]]; then
    TOOLSET=gcc
fi

# http://www.boost.org/build/doc/html/bbv2/tasks/crosscompile.html
cat <<EOF > ${SRC_DIR}/tools/build/src/site-config.jam
using ${TOOLSET} : : ${CXX} ;
EOF

# Boost's default mpic++ lookup can pick an Intel MPI wrapper it cannot parse.
if [[ "${mpi}" == "impi-devel" ]]; then
cat <<EOF >> ${SRC_DIR}/tools/build/src/site-config.jam
using mpi : ${PREFIX}/bin/mpicxx ;
EOF
elif [[ "${mpi}" == "mpi_serial" ]]; then
    # mpi_serial ships only a static libmpi-serial.a + headers, no mpicc
    # wrapper compiler, so Boost.Build's mpicc auto-detection can't be used.
    # Use <library-file> (not <find-static-library>+<search>): the latter's
    # <search> property leaks into boost_mpi's own build properties via
    # requirement propagation, which makes Boost.Build's lib-generator treat
    # the whole boost_mpi target as an external SEARCHED_LIB and silently
    # skip compiling its sources.
    cat <<EOF >> ${SRC_DIR}/tools/build/src/site-config.jam
using mpi : : <library-file>${LIBRARY_PATH}/libmpi-serial.a <include>${INCLUDE_PATH} ;
EOF
else
cat <<EOF >> ${SRC_DIR}/tools/build/src/site-config.jam
using mpi ;
EOF
fi

LINKFLAGS="${LINKFLAGS} -L${LIBRARY_PATH}"

CXXFLAGS="$(echo ${CXXFLAGS} | sed 's/ -march=[^ ]*//g' | sed 's/ -mcpu=[^ ]*//g' |sed 's/ -mtune=[^ ]*//g')" \
CFLAGS="$(echo ${CFLAGS} | sed 's/ -march=[^ ]*//g' | sed 's/ -mcpu=[^ ]*//g' |sed 's/ -mtune=[^ ]*//g')" \
CXX=${CXX_FOR_BUILD:-${CXX}} CC=${CC_FOR_BUILD:-${CC}} ./bootstrap.sh \
    --prefix="${PREFIX}" \
    --with-libraries=mpi \
    --with-toolset=${TOOLSET} \
    --with-icu="${PREFIX}" || (cat bootstrap.log; exit 1)

ADDRESS_MODEL="${ARCH}"
ARCHITECTURE=x86
ABI="sysv"

if [ "${ADDRESS_MODEL}" == "aarch64" ] || [ "${ADDRESS_MODEL}" == "arm64" ]; then
    ADDRESS_MODEL=64
    ARCHITECTURE=arm
    ABI="aapcs"
elif [ "${ADDRESS_MODEL}" == "ppc64le" ]; then
    ADDRESS_MODEL=64
    ARCHITECTURE=power
fi

if [[ "$target_platform" == osx-* ]]; then
    BINARY_FORMAT="mach-o"
elif [[ "$target_platform" == linux-* ]]; then
    BINARY_FORMAT="elf"
fi

./b2 -q \
    variant=release \
    address-model="${ADDRESS_MODEL}" \
    architecture="${ARCHITECTURE}" \
    binary-format="${BINARY_FORMAT}" \
    abi="${ABI}" \
    debug-symbols=off \
    threading=multi \
    runtime-link=shared \
    link=shared \
    install-dependencies=off \
    toolset=${TOOLSET} \
    include="${INCLUDE_PATH}" \
    cxxflags="${CXXFLAGS}" \
    linkflags="${LINKFLAGS}" \
    --layout=system \
    -j"${CPU_COUNT}" \
    install

# Remove all headers as we only build Boost.MPI libraries.
rm -r "${PREFIX}/include/boost"
