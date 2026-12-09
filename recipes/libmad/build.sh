PKG_CODE="SSTlmad"
VERSION="0.15.1b"
URL="https://downloads.sourceforge.net/mad/libmad-0.15.1b.tar.gz"
SHA256="bbfac3ed6bfbc2823d3775ebb931087371e142bb0e9bb1bee51a76a6e0078690"

build_libmad() {
    banner "Building: libmad ${VERSION}"
    local dest="${STAGING}/libmad"
    rm -rf "$dest" "${WORK}/libmad-${VERSION}"

    download "${URL}" "${SOURCES}/libmad-${VERSION}.tar.gz" || return 1
    verify_sha256 "${SOURCES}/libmad-${VERSION}.tar.gz" "${SHA256}" || return 1
    tar -xf "${SOURCES}/libmad-${VERSION}.tar.gz" -C "$WORK" || return 1

    # The release's config.sub predates ARM Linux build hosts.
    local config_sub="${WORK}/libmad-${VERSION}/config.sub"
    if ! sh "$config_sub" "$BUILD" >/dev/null 2>&1; then
        local host_config_sub
        for host_config_sub in /usr/share/automake-*/config.sub \
                               /usr/share/misc/config.sub \
                               /usr/share/autoconf/build-aux/config.sub; do
            if [ -f "$host_config_sub" ] &&
               sh "$host_config_sub" "$BUILD" >/dev/null 2>&1 &&
               sh "$host_config_sub" "$TARGET" >/dev/null 2>&1; then
                cp "$host_config_sub" "$config_sub" || return 1
                break
            fi
        done
        sh "$config_sub" "$BUILD" >/dev/null 2>&1 ||
            die "No config.sub supports build host $BUILD"
    fi

    # libmad 0.15.1b uses GCC flags removed in later versions.
    # Patch them out of configure AND Makefile.am/Makefile.in.
    sed -i 's/-fforce-mem//g' "${WORK}/libmad-${VERSION}/configure"
    sed -i 's/-fforce-mem//g' "${WORK}/libmad-${VERSION}/Makefile.am" 2>/dev/null || true
    sed -i 's/-fforce-mem//g' "${WORK}/libmad-${VERSION}/Makefile.in" 2>/dev/null || true
    sed -i 's/-fforce-addr//g' "${WORK}/libmad-${VERSION}/configure"
    sed -i 's/-fforce-addr//g' "${WORK}/libmad-${VERSION}/Makefile.am" 2>/dev/null || true
    sed -i 's/-fforce-addr//g' "${WORK}/libmad-${VERSION}/Makefile.in" 2>/dev/null || true
    sed -i 's/-fregmove//g' "${WORK}/libmad-${VERSION}/configure"
    sed -i 's/-fregmove//g' "${WORK}/libmad-${VERSION}/Makefile.in" 2>/dev/null || true

    # Also fix the obsolete AM_CONFIG_HEADER macro
    sed -i 's/AM_CONFIG_HEADER/AC_CONFIG_HEADERS/' \
        "${WORK}/libmad-${VERSION}/configure.ac" 2>/dev/null || true

    # Don't use std_cross_build — libmad's configure bakes obsolete GCC
    # flags into the Makefile. We need to override CFLAGS at make time.
    local libmad_build_dir="${WORK}/libmad-build"
    rm -rf "${libmad_build_dir}"
    mkdir -p "${libmad_build_dir}"
    cd "${libmad_build_dir}"

    log "  Configuring libmad..."
    "${WORK}/libmad-${VERSION}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --disable-debugging \
        --enable-shared \
        --disable-static \
        CC="${CC}" \
        CFLAGS="${COMMON_CFLAGS} ${COMMON_CPPFLAGS} -DFPM_SPARC -Wall" \
        LDFLAGS="${COMMON_LDFLAGS}" \
        LIBS="${COMMON_LIBS}" \
        > "${LOGS}/libmad-configure.log" 2>&1 \
    || { log "  Configure FAILED:"; tail -30 "${LOGS}/libmad-configure.log"; return 1; }

    # libmad's configure unconditionally injects obsolete GCC flags
    # (-fforce-mem, -fforce-addr, -fregmove) into the Makefile regardless
    # of what CFLAGS we pass. Override at make time to stomp them.
    local LIBMAD_CFLAGS="${COMMON_CFLAGS} ${COMMON_CPPFLAGS} -DFPM_SPARC -DHAVE_CONFIG_H -I. -I${WORK}/libmad-${VERSION} -Wall"

    log "  Building libmad..."
    logged_make "${LOGS}/libmad-make.log" -j"${NPROC}" CFLAGS="${LIBMAD_CFLAGS}" || return 1

    log "  Installing libmad to staging..."
    logged_make "${LOGS}/libmad-install.log" install DESTDIR="${dest}" CFLAGS="${LIBMAD_CFLAGS}" || return 1

    # Stage headers and shared libraries for downstream builds.
    local sysroot_prefix="${SYSROOT}${PREFIX}"
    mkdir -p "${sysroot_prefix}/lib" "${sysroot_prefix}/include" || return 1
    cp -pP "${dest}${PREFIX}/lib"/libmad.so* "${sysroot_prefix}/lib/" || return 1
    cp -p "${dest}${PREFIX}/include/mad.h" "${sysroot_prefix}/include/" || return 1

    pkg_staging "${PKG_CODE}" "${VERSION}" "${dest}" "${PACKAGES_DIR}/libmad"
}
