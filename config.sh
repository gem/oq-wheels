# Custom utilities for Fiona wheels.
#
# Test for OSX with [ -n "$IS_OSX" ].
function fetch_unpack {
    # Fetch input archive name from input URL
    # Parameters
    #    url - URL from which to fetch archive
    #    archive_fname (optional) archive name
    #
    # Echos unpacked directory and file names.
    #
    # If `archive_fname` not specified then use basename from `url`
    # If `archive_fname` already present at download location, use that instead.
    if [ -z "$IS_OSX" ]; then
      dnf install -y wget
    fi
    local url=$1
    if [ -z "$url" ];then echo "url not defined"; exit 1; fi
    local archive_fname=${2:-$(basename $url)}
    local arch_sdir="${ARCHIVE_SDIR:-archives}"
	echo "local archive name and sdir $archive_fname $arch_sdir"
    # Make the archive directory in case it doesn't exist
    mkdir -p $arch_sdir
    local out_archive="${arch_sdir}/${archive_fname}"
    # If the archive is not already in the archives directory, get it.
    if [ ! -f "$out_archive" ]; then
        # Source it from multibuild archives if available.
        local our_archive="${MULTIBUILD_DIR}/archives/${archive_fname}"
        if [ -f "$our_archive" ]; then
            ln -s $our_archive $out_archive
        else
            # Otherwise download it.
            # curl -v --insecure -L $url > $out_archive
            echo "url of the archive $url"
            sleep 3
            if [ -z "$IS_OSX" ]; then
               echo 'wget -v -O "$out_archive" "$url" '
               wget -v -O "$out_archive" "$url"
            else
               echo 'curl -v -L $url > $out_archive'
               curl -v -L $url > $out_archive
            fi
        fi
    fi
    # Unpack archive, refreshing contents, echoing dir and file
    # names.
    rm_mkdir arch_tmp
    install_rsync
    (cd arch_tmp && \
        untar ../$out_archive && \
        ls -1d * &&
        rsync --delete -ah * ..)
}

function build_geos {
    if [ -e geos-stamp ]; then return; fi
    CFLAGS="$CFLAGS -g -O2"
    CXXFLAGS="$CXXFLAGS -g -O2"
    local cmake=cmake
    fetch_unpack http://download.osgeo.org/geos/geos-${GEOS_VERSION}.tar.bz2
    (cd geos-${GEOS_VERSION} \
        && mkdir build && cd build \
        && $cmake .. \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
        -DCMAKE_INSTALL_PREFIX:PATH=$BUILD_PREFIX \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET \
        -DBUILD_SHARED_LIBS=ON \
        -DCMAKE_BUILD_TYPE=Release \
        -DENABLE_IPO=ON \
        -DBUILD_APPS:BOOL=OFF \
        -DBUILD_TESTING:BOOL=OFF \
        && $cmake --build . -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    touch geos-stamp
        #&& sudo $cmake --install .)
}

function build_jsonc {
    if [ -e jsonc-stamp ]; then return; fi
    local cmake=cmake
    fetch_unpack https://s3.amazonaws.com/json-c_releases/releases/json-c-${JSONC_VERSION}.tar.gz
    (cd json-c-${JSONC_VERSION} \
        && $cmake -DCMAKE_INSTALL_PREFIX=$BUILD_PREFIX -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET . \
        && make -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    if [ -n "$IS_OSX" ]; then
        for lib in $(ls ${BUILD_PREFIX}/lib/libjson-c.5*.dylib); do
            sudo install_name_tool -id $lib $lib
        done
        for lib in $(ls ${BUILD_PREFIX}/lib/libjson-c.dylib); do
            sudo install_name_tool -id $lib $lib
        done
    fi
    touch jsonc-stamp
}


function build_tiff {
    if [ -e tiff-stamp ]; then return; fi
    #build_zlib
	build_new_zlib
    build_jpeg
    #if [ -n "$IS_OSX" ]; then brew install curl; else echo "compilation on ML" ; fi
    ensure_xz
    fetch_unpack https://download.osgeo.org/libtiff/tiff-${TIFF_VERSION}.tar.gz
    (cd tiff-${TIFF_VERSION} \
        && mv VERSION VERSION.txt \
        && (patch -u --force < ../patches/libtiff-rename-VERSION.patch || true) \
        && ./configure --prefix=$BUILD_PREFIX \
        && make -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    touch tiff-stamp
}


function build_proj {
    build_sqlite
    CFLAGS="$CFLAGS -DPROJ_RENAME_SYMBOLS -g -O2"
    CXXFLAGS="$CXXFLAGS -DPROJ_RENAME_SYMBOLS -DPROJ_INTERNAL_CPP_NAMESPACE -g -O2"
    if [ -z "$IS_OSX" ]; then
        PKG_CONFIG_PATH="/usr/local/lib64/pkgconfig:/usr/local/lib/pkgconfig:$BUILD_PREFIX/lib64/pkgconfig:$BUILD_PREFIX/lib/pkgconfig:$PKG_CONFIG_PATH"
        echo -e "/usr/local/lib64\n/usr/local/lib" > /etc/ld.so.conf.d/usr-local.conf
        ldconfig
    fi
    if [ -e proj-stamp ]; then return; fi
    local cmake=cmake
	echo "env: $PROJ_DIR and build prefix ${BUILD_PREFIX}"
	echo "env: $PROJ_DATA and build prefix ${BUILD_PREFIX}"
	#
    fetch_unpack http://download.osgeo.org/proj/proj-${PROJ_VERSION}.tar.gz
	(cd proj-${PROJ_VERSION}
    mkdir build
    cd build
    cmake .. \
    -DCMAKE_INSTALL_PREFIX=$PROJ_DIR \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET \
    -DCMAKE_PREFIX_PATH=$BUILD_PREFIX \
    -DBUILD_SHARED_LIBS=ON \
    -DCMAKE_BUILD_TYPE=Release \
    -DENABLE_IPO=ON \
    -DBUILD_APPS:BOOL=ON \
    -DBUILD_TESTING:BOOL=OFF
#    -DCMAKE_INSTALL_LIBDIR=lib
#    -DBUILD_CCT:BOOL=ON \
#    -DBUILD_CS2CS:BOOL=ON \
#    -DBUILD_GEOD:BOOL=ON \
#    -DBUILD_GIE:BOOL=ON \
#    -DBUILD_GMOCK:BOOL=ON \
#    -DBUILD_PROJINFO:BOOL=ON \
#    -DBUILD_TESTING:BOOL=OFF
    cmake --build . -j4
    (if [ -n "$IS_OSX" ]; then sudo cmake --install . ; else cmake --install .; fi))
	# https://github.com/OSGeo/PROJ-data
	echo "fetch_unpack https://github.com/OSGeo/PROJ-data/archive/refs/tags/${PROJ_DATA_VER}.tar.gz "
	ls -lrt
	echo "ls -lrt ${PROJ_DATA}"
	ls -lrt ${PROJ_DATA}
	#projsync --all
    touch proj-stamp
}


function build_sqlite {
    if [ -e sqlite-stamp ]; then return; fi
    fetch_unpack https://www.sqlite.org/2026/sqlite-autoconf-${SQLITE_VERSION}.tar.gz
    CFLAGS="$CFLAGS -DSQLITE_ENABLE_RTREE=1 -DSQLITE_ENABLE_COLUMN_METADATA=1"
    (cd sqlite-autoconf-${SQLITE_VERSION} \
        && ./configure --prefix=$BUILD_PREFIX \
        && make -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    touch sqlite-stamp
}


function build_expat {
    if [ -e expat-stamp ]; then return; fi
    fetch_unpack https://github.com/libexpat/libexpat/releases/download/R_2_10_0/expat-${EXPAT_VERSION}.tar.gz
    (cd expat-${EXPAT_VERSION} \
        && ./configure --prefix=$BUILD_PREFIX \
        && make -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    touch expat-stamp
}


function build_nghttp2 {
    if [ -e nghttp2-stamp ]; then return; fi
    fetch_unpack https://github.com/nghttp2/nghttp2/releases/download/v${NGHTTP2_VERSION}/nghttp2-${NGHTTP2_VERSION}.tar.gz
    (cd nghttp2-${NGHTTP2_VERSION}  \
        && ./configure --enable-lib-only --prefix=$BUILD_PREFIX \
        && make -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    touch nghttp2-stamp
}


function build_openssl {
    if [ -e openssl-stamp ]; then return; fi
    if [ -z "$IS_OSX" ]; then dnf -y install perl-core; fi
    fetch_unpack ${OPENSSL_DOWNLOAD_URL}/${OPENSSL_ROOT}.tar.gz
    check_sha256sum $ARCHIVE_SDIR/${OPENSSL_ROOT}.tar.gz ${OPENSSL_HASH}
    (cd ${OPENSSL_ROOT} \
        && ./config -fPIC --prefix=$BUILD_PREFIX \
        && make -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    touch openssl-stamp
}


function build_curl {
    if [ -e curl-stamp ]; then return; fi
    if [ -z "$IS_OSX" ]; then
      dnf install -y wget brotli-devel libzstd-devel libidn2-devel libssh2-devel ca-certificates libpsl-devel
    fi
    CFLAGS="$CFLAGS -g -O2"
    CXXFLAGS="$CXXFLAGS -g -O2"
    #build_zlib
	build_new_zlib
    build_nghttp2
    build_openssl
    local flags="--prefix=$BUILD_PREFIX --with-nghttp2=$BUILD_PREFIX --with-zlib=$BUILD_PREFIX --with-openssl --with-brotli --with-zstd --with-libidn2 --with-libssh2"
    #fetch_unpack https://curl.haxx.se/download/curl-${CURL_VERSION}.tar.gz
    (cd curl-${CURL_VERSION} \
        && LD_LIBRARY_PATH=$LD_LIBRARY_PATH:$BUILD_PREFIX/lib:$BUILD_PREFIX/lib64 ./configure $flags \
        && make -j4 \
        && if [ -n "$IS_OSX" ]; then sudo make install; else make install; fi)
    if [ -z "$IS_OSX" ]; then
        echo "configure LD library for curl"
        echo "/usr/local/lib" > /etc/ld.so.conf.d/local-curl.conf
        ldconfig
    fi
    touch curl-stamp
}

function build_pcre2 {
    build_simple pcre2 $PCRE_VERSION https://github.com/PCRE2Project/pcre2/releases/download/pcre2-${PCRE_VERSION}
}

function build_gdal {
    if [ -e gdal-stamp ]; then return; fi
    #build_zlib
	build_new_zlib
	build_netcdf
    build_jpeg
    build_libpng
    build_jsonc
    build_tiff
    build_proj
    build_sqlite
    build_expat
    build_geos
    if [ -z "$IS_OSX" ]; then
        PKG_CONFIG_PATH="/usr/local/lib64/pkgconfig:/usr/local/lib/pkgconfig:$BUILD_PREFIX/lib64/pkgconfig:$BUILD_PREFIX/lib/pkgconfig:$PKG_CONFIG_PATH"
        echo -e "/usr/local/lib64\n/usr/local/lib" > /etc/ld.so.conf.d/usr-local.conf
        ldconfig
    fi
    EXPAT_PREFIX=$BUILD_PREFIX
    CFLAGS="$CFLAGS -DPROJ_RENAME_SYMBOLS -g -O2"
    CXXFLAGS="$CXXFLAGS -DPROJ_RENAME_SYMBOLS -DPROJ_INTERNAL_CPP_NAMESPACE -g -O2"
    if [ -n "$IS_OSX" ]; then
        brew install swig
    fi
    local py_exe
    py_exe=$(python -c "import sys; print(sys.executable)")
    "$py_exe" -m ensurepip --upgrade && "$py_exe" -m pip install --upgrade setuptools wheel numpy==2.4.6
	local cur_dir
    cur_dir=$(pwd)
    echo "valore di py_exe ${py_exe} e folder ${cur_dir}"
    ls -lrt
    local cmake=cmake
	if [ "$REPO_DIR" == "gdal" ]; then
		export GDAL==${GDAL_VERSION}
		cd gdal
    else
	   export GDAL==${GDAL_VERSION}
       fetch_unpack http://download.osgeo.org/gdal/${GDAL_VERSION}/gdal-${GDAL_VERSION}.tar.gz
       cd gdal-${GDAL_VERSION}
	fi
	mkdir build
	cd build
	# build using cmake
    cmake .. \
    -DCMAKE_INSTALL_PREFIX="$BUILD_PREFIX" \
    -DCMAKE_PREFIX_PATH="$BUILD_PREFIX;/usr/local" \
    -DCMAKE_INCLUDE_PATH="$BUILD_PREFIX/include;/usr/local/include" \
    -DCMAKE_LIBRARY_PATH="$BUILD_PREFIX/lib64;$BUILD_PREFIX/lib;/usr/local/lib64;/usr/local/lib" \
    -DCMAKE_PROGRAM_PATH="$BUILD_PREFIX/bin;/usr/local/bin" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET \
    -DBUILD_SHARED_LIBS=ON \
    -DCMAKE_BUILD_TYPE=Release \
    -DGDAL_BUILD_OPTIONAL_DRIVERS=ON \
    -DOGR_BUILD_OPTIONAL_DRIVERS=ON \
    -DGDAL_USE_GEOS=ON \
    -DGDAL_USE_TIFF=ON \
    -DGDAL_USE_TIFF_INTERNAL=OFF \
    -DGDAL_USE_GEOTIFF_INTERNAL=ON \
    -DGDAL_ENABLE_DRIVER_GIF=ON \
    -DGDAL_ENABLE_DRIVER_GRIB=ON \
    -DGDAL_ENABLE_DRIVER_JPEG=ON \
    -DGDAL_USE_ICONV=ON \
    -DGDAL_USE_JSONC=ON \
    -DGDAL_USE_JSONC_INTERNAL=OFF \
    -DGDAL_USE_ZLIB=ON \
    -DGDAL_USE_ZLIB_INTERNAL=OFF \
    -DGDAL_ENABLE_DRIVER_PNG=ON \
    -DGDAL_ENABLE_DRIVER_OGCAPI=OFF \
    -DOGR_ENABLE_DRIVER_GPKG=ON \
    -DBUILD_PYTHON_BINDINGS=ON \
    -DPython_EXECUTABLE="${py_exe}" \
    -DPython3_EXECUTABLE="${py_exe}" \
    -DPython_FIND_VIRTUALENV=FIRST \
    -DPython3_FIND_VIRTUALENV=FIRST \
    -DPython_FIND_FRAMEWORK=NEVER \
    -DPython3_FIND_FRAMEWORK=NEVER \
    -DBUILD_JAVA_BINDINGS=OFF \
    -DBUILD_CSHARP_BINDINGS=OFF \
    -DGDAL_USE_SFCGAL=OFF \
    -DGDAL_USE_XERCESC=OFF \
    -DGDAL_USE_LIBXML2=OFF \
    -DGDAL_USE_POSTGRESQL=OFF \
    -DGDAL_USE_ODBC=OFF \
    -DGDAL_ENABLE_DRIVER_AAIGRID=ON \
    -DGDAL_USE_NETCDF=ON \
    -DGDAL_ENABLE_DRIVER_NETCDF=ON
    cmake --build . -j4
    (if [ -n "$IS_OSX" ]; then sudo cmake --install . ; else cmake --install .; fi)
    if [ -z "$IS_OSX" ]; then
	    strip -v --strip-unneeded ${BUILD_PREFIX}/lib/libgdal.so.* || true
        strip -v --strip-unneeded ${BUILD_PREFIX}/lib64/libgdal.so.* || true
    fi
    touch gdal-stamp
    cd "$cur_dir"
}


function pre_build {
    # Any stuff that you need to do before you start building the wheels
    # Runs in the root directory of this repository.
    #if [ -n "$IS_OSX" ]; then
    #    # Update to latest zlib for OSX build
    #    build_new_zlib
    #fi
    if [ -z "$IS_OSX" ]; then
    	export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:/usr/local/lib
    	export LD_RUN_PATH=$LD_RUN_PATH:/usr/local/lib
    fi
    if [[ "$REPO_DIR" != "psutil" ]]; then
        build_nghttp2
        build_openssl
        # Remove previously installed curl.
        #sudo rm -rf /usr/local/lib/libcurl*
        if [ -n "$IS_OSX" ]; then sudo rm -rf /usr/local/lib/libcurl* ; else rm -rf /usr/local/lib/libcurl* ; fi
        fetch_unpack https://curl.haxx.se/download/curl-${CURL_VERSION}.tar.gz
        build_curl
        build_sqlite
        build_tiff
        build_proj
        if [[ "$REPO_DIR" != "pyproj" && "$REPO_DIR" != "geopandas" ]]; then
          build_jpeg
          build_libpng
          build_jsonc
          build_expat
          build_geos
          build_gdal
        fi
        if [ -n "$IS_OSX" ]; then
           export LDFLAGS="${LDFLAGS} -Wl,-rpath,${BUILD_PREFIX}/lib"
           if [[ "$REPO_DIR" == "pyproj" ]]; then
             export LDFLAGS="${LDFLAGS} -Wl,-rpath,${PROJ_DIR}/lib"
           fi
        fi
    fi
}

function run_tests {
    if [ -n "$IS_OSX" ]; then
        export PATH=$PATH:${BUILD_PREFIX}/bin
        export LC_ALL=en_US.UTF-8
        export LANG=en_US.UTF-8
    else
        export LC_ALL=C.UTF-8
        export LANG=C.UTF-8
        export CURL_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
        apt-get update
        apt-get install -y ca-certificates
    fi
    if [[ "$REPO_DIR" == "Fiona" ]]; then
      unset GDAL_DATA
      unset PROJ_LIB
      unset PROJ_DATA
       cp -R ../Fiona/tests ./tests
       python -m pip install "shapely" $TEST_DEPENDS
       GDAL_ENABLE_DEPRECATED_DRIVER_GTM=YES python -m pytest -vv tests -k "not test_collection_zip_http and not test_mask_polygon_triangle and not test_show_versions and not test_append_or_driver_error and not [PCIDSK] and not cannot_append[FlatGeobuf]"
       fio --version
       fio env --formats
       python ../test_fiona_issue383.py
    fi
    if [[ "$REPO_DIR" == "gdal" ]]; then
        echo "Run import to test that numpy is included"
        python3 -c 'from osgeo import gdal_array'
    fi
}


function build_wheel_cmd {
    local cmd=${1:-build_cmd}
    local repo_dir=${2:-$REPO_DIR}
    [ -z "$repo_dir" ] && echo "repo_dir not defined" && exit 1
    local wheelhouse=$(abspath ${WHEEL_SDIR:-wheelhouse})
    #start_spinner
    if [ -n "$(is_function "pre_build")" ]; then pre_build; fi
    #stop_spinner
    PIP_NO_BUILD_ISOLATION=1
    export PIP_NO_BUILD_ISOLATION=1
    pip install -U pip
    pip install -U build
	echo "REPO_DIR:: $REPO_DIR"

    if [ -n "$BUILD_DEPENDS" ]; then
        pip install $(pip_opts) $BUILD_DEPENDS
    fi
	if [ "$REPO_DIR" == "Fiona" ]; then
        local cur_dir=$(pwd)
        echo "folder ${cur_dir}"
        ls -lrt
    	(cd $repo_dir && GDAL_VERSION=$GDAL_VERSION $cmd $wheelhouse)
    fi
	if [ "$REPO_DIR" == "gdal" ]; then
	   cd $repo_dir/build/swig/python
       if [ -n "$IS_OSX" ]; then
           sudo rm -rf gdal-utils/GDAL.egg-info GDAL.egg-info
           sudo chown -R "$(whoami)":staff /Users/runner/work/oq-wheels/oq-wheels/gdal/build/swig/python
           $cmd "$wheelhouse"
       else
           $cmd "$wheelhouse"
       fi
    fi
	if [ "$REPO_DIR" == "pyproj" ]; then
        local cur_dir=$(pwd)
        echo "folder ${cur_dir}"
    	(cd $repo_dir && $cmd $wheelhouse)
	fi
	if [ "$REPO_DIR" == "psutil" ]; then
    	(cd $repo_dir && $cmd $wheelhouse)
	fi
	if [ "$REPO_DIR" == "pyogrio" ]; then
        local cur_dir=$(pwd)
        echo "folder ${cur_dir}"
        # setting git safe directory is required for properly building wheels when
        # git >= 2.35.3
        echo "=== env vars for pyogrio wheel build ==="
        env | grep -E "^(PYOGRIO_PACKAGE_DATA|GDAL_DATA|GDAL_CONFIG|GDAL_VERSION|GDAL_INCLUDE_PATH|GDAL_LIBRARY_PATH|PROJ_DATA|PROJ_LIB|PROJ_DIR|PROJ_WHEEL|PROJ_NETWORK|PATH)=" | sort
        echo "=== GDAL_DATA contents ==="
        ls -la "$GDAL_DATA" 2>/dev/null || echo "GDAL_DATA=$GDAL_DATA does not exist"
        echo "=== PROJ_LIB contents ==="
        ls -la "$PROJ_LIB" 2>/dev/null || echo "PROJ_LIB=$PROJ_LIB does not exist"
		(cd $repo_dir &&  git config --global --add safe.directory "*" && $cmd $wheelhouse)
	fi
	if [ "$REPO_DIR" == "geopandas" ]; then
        local cur_dir=$(pwd)
        echo "folder ${cur_dir}"
        # setting git safe directory is required for properly building wheels when
        # git >= 2.35.3
		(cd $repo_dir &&  git config --global --add safe.directory "*" && $cmd $wheelhouse)
	fi
	if [ "$REPO_DIR" == "rasterio" ]; then
        local cur_dir=$(pwd)
        echo "folder ${cur_dir}"
       (cd $repo_dir &&  git config --global --add safe.directory "*" && GDAL_VERSION=$GDAL_VERSION $cmd $wheelhouse)
    fi
    if [ -n "$IS_OSX" ]; then
       pip install delocate
       delocate-listdeps --all --depending $wheelhouse/*.whl
    else  # manylinux
       pip install auditwheel
    fi
    repair_wheelhouse $wheelhouse
}


function build_cmd {
    local abs_wheelhouse=$1
    python -vv -m build -o $abs_wheelhouse
}


function macos_arm64_native_build_setup {
    # Setup native build for single arch arm_64 wheels
    export PLAT="arm64"
    # We don't want universal2 builds and only want an arm64 build
    export _PYTHON_HOST_PLATFORM="macosx-13.0-arm64"
    export ARCHFLAGS+=" -arch arm64"
    $@
}
