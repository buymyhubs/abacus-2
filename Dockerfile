FROM debian:trixie
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates sudo \
 && git clone --depth 1 --branch v2.9.0 https://github.com/raspberrypi/rpi-image-gen.git /opt/rpi-image-gen \
 && /opt/rpi-image-gen/install_deps.sh \
 && rm -rf /var/lib/apt/lists/*
ARG UID=1000
RUN useradd -m -u "$UID" builder
USER builder
WORKDIR /work
ENTRYPOINT ["/opt/rpi-image-gen/rpi-image-gen"]
