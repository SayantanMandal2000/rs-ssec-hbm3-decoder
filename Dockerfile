# Reproducible open-source VLSI toolchain for this repository:
#   OSS CAD Suite (Yosys, SymbiYosys, Yices/Boolector/Z3, Verilator, Icarus Verilog, GTKWave),
#   Verible, Python model + cocotb.
#
#   docker build -t rs-ssec-dev .                       # or: make docker
#   docker run --rm -v "$PWD":/work -w /work rs-ssec-dev make test oss cocotb
#
# Pin a release for bit-exact reproducibility:  --build-arg OSS_CAD_SUITE_DATE=2024-12-01
# Vivado is licensed and not included (sim-xsim, sim-sva, synth run on the host).
FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
ARG OSS_CAD_SUITE_DATE=latest
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl make git python3 python3-pip python3-venv xz-utils \
    && rm -rf /var/lib/apt/lists/*

# OSS CAD Suite (YosysHQ nightly builds)
RUN set -eux; \
    api=https://api.github.com/repos/YosysHQ/oss-cad-suite-build/releases; \
    if [ "$OSS_CAD_SUITE_DATE" = latest ]; then rel="$api/latest"; else rel="$api/tags/$OSS_CAD_SUITE_DATE"; fi; \
    url=$(curl -fsSL "$rel" | python3 -c "import json,sys; print(next(a['browser_download_url'] for a in json.load(sys.stdin)['assets'] if a['name'].startswith('oss-cad-suite-linux-x64') and a['name'].endswith('.tgz')))"); \
    curl -fsSL "$url" | tar xz -C /opt

# Verible
RUN set -eux; \
    url=$(curl -fsSL https://api.github.com/repos/chipsalliance/verible/releases/latest | python3 -c "import json,sys; print(next(a['browser_download_url'] for a in json.load(sys.stdin)['assets'] if a['name'].endswith('linux-static-x86_64.tar.gz')))"); \
    curl -fsSL "$url" | tar xz -C /opt; \
    ln -s /opt/verible-*/bin/verible-* /usr/local/bin/

# Python model, experiments, cocotb (venv first on PATH so its python3 wins)
ENV VIRTUAL_ENV=/opt/venv
RUN python3 -m venv $VIRTUAL_ENV
ENV PATH=$VIRTUAL_ENV/bin:$PATH:/opt/oss-cad-suite/bin
COPY pyproject.toml README.md /tmp/src/
COPY model /tmp/src/model
RUN pip install --no-cache-dir "/tmp/src[dev]" && rm -rf /tmp/src

WORKDIR /work
CMD ["make", "help"]
