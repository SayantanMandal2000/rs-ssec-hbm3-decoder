# Reproducible open-source toolchain for this repository.
#   docker build -t rs-ssec-dev .
#   docker run --rm -v "$PWD":/work -w /work rs-ssec-dev make test sim cocotb experiments-quick
# Vivado is not included (licensed); use it from the host for sim-xsim, sim-sva, synth.
FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        iverilog verilator make git python3 python3-pip python3-venv ca-certificates \
    && rm -rf /var/lib/apt/lists/*

ENV VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH
RUN python3 -m venv $VIRTUAL_ENV
COPY pyproject.toml README.md /tmp/src/
COPY model /tmp/src/model
RUN pip install --no-cache-dir "/tmp/src[dev]" && rm -rf /tmp/src

WORKDIR /work
CMD ["make", "help"]
