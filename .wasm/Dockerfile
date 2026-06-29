FROM ubuntu:24.04

ARG QT_VERSION=6.8.3
ARG EMSDK_VERSION=3.1.56
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake ninja-build python3 python3-pip \
        git curl ca-certificates libxkbcommon0 zlib1g-dev \
        libgl1-mesa-dev libfontconfig1 libdbus-1-3 libfreetype6-dev \
        pkg-config xz-utils libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

RUN pip install --break-system-packages aqtinstall

# Host Qt (Linux gcc_64) provides moc/rcc/uic and serves as QT_HOST_PATH
RUN aqt install-qt -O /opt/Qt linux desktop ${QT_VERSION} linux_gcc_64

# Wasm Qt (single-threaded) provides target libraries for wasm32
# Note: the wasm_singlethread package is Windows-host-built on the mirror,
# but Qt cross-compilation uses QT_HOST_PATH for host tools (moc/rcc/uic),
# so the build host of the wasm package does not affect CMake builds.
RUN aqt install-qt -O /opt/Qt all_os wasm ${QT_VERSION} wasm_singlethread

# Emscripten SDK pinned to Qt 6.8's required version
RUN git clone https://github.com/emscripten-core/emsdk.git /opt/emsdk \
    && /opt/emsdk/emsdk install ${EMSDK_VERSION} \
    && /opt/emsdk/emsdk activate ${EMSDK_VERSION} \
    && rm -rf /opt/emsdk/.git

ENV EMSDK=/opt/emsdk
ENV QT_HOST_PATH=/opt/Qt/${QT_VERSION}/gcc_64
ENV QT_WASM_PATH=/opt/Qt/${QT_VERSION}/wasm_singlethread
ENV PATH=/opt/emsdk:/opt/emsdk/upstream/emscripten:${PATH}

# Boost headers (header-only deps used by the core engine)
# Isolated symlink avoids host /usr/include conflicting with Emscripten sysroot
RUN apt-get update && apt-get install -y --no-install-recommends libboost-dev \
    && mkdir -p /opt/boost/include && ln -s /usr/include/boost /opt/boost/include/boost \
    && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

WORKDIR /work
ENTRYPOINT ["/entrypoint.sh"]
