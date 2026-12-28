# Linux with gcc 16.2, GEOS 3.15.1 and Blood 0.0.25. On x86-64 it is the reference for the parity tests. See parity/linux.sh.
FROM gcc:16.2.0@sha256:806a70e45f87f28a7b559d9344395639c3a4498dc917228cb1d098456c292fd9

RUN apt-get update && apt-get install -y --no-install-recommends clang lld cmake python3 && rm -rf /var/lib/apt/lists/*

# No fused operations: on arm64, gcc makes them by default, and GEOS then has other results.
RUN curl -fsSLO https://download.osgeo.org/geos/geos-3.15.1.tar.bz2 \
	&& echo "8eb6dc2ea78b00c2f5109c6b0dba9e028c60bad42d7b1b0cc9952b12dc71f571  geos-3.15.1.tar.bz2" | sha256sum -c \
	&& tar xjf geos-3.15.1.tar.bz2 \
	&& cmake -S geos-3.15.1 -B geos-build -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS=-ffp-contract=off -DBUILD_TESTING=OFF -DBUILD_GEOSOP=OFF \
		-DCMAKE_C_COMPILER=/usr/local/bin/gcc -DCMAKE_CXX_COMPILER=/usr/local/bin/g++ -DCMAKE_INSTALL_LIBDIR=lib \
	&& cmake --build geos-build -j 12 && cmake --install geos-build && ldconfig \
	&& rm -r geos-3.15.1 geos-3.15.1.tar.bz2 geos-build

RUN case $(uname -m) in \
		x86_64) name=linux-x86_64 sum=0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84 ;; \
		aarch64) name=linux-arm64 sum=68a0dd09f4386ee8a39c4120857e015fc94afa1830ca98341bb7a0fb294b2249 ;; \
	esac \
	&& curl -fsSL -o blood.tar.gz "https://github.com/anomalyco/blood/releases/download/v0.0.25/blood-0.0.25-$name.tar.gz" \
	&& echo "$sum  blood.tar.gz" | sha256sum -c && mkdir /opt/blood && tar xzf blood.tar.gz -C /opt/blood && rm blood.tar.gz

# HOME: the user of "docker run -u" has no home directory.
ENV PATH=/opt/blood:$PATH HOME=/tmp GEOS=/usr/local CC=/usr/local/bin/gcc CXX=/usr/local/bin/g++
WORKDIR /w/blood-geo
