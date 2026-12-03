FROM ubuntu:24.04

ARG RUNNER_VERSION=2.338.2
ENV RUNNER_MANUALLY_TRAP_SIG=1

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl git tar gzip python3 libgmp10 libffi8 zlib1g \
 && rm -rf /var/lib/apt/lists/*

RUN useradd -m runner
WORKDIR /home/runner/actions-runner
RUN curl -fsSL "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz" \
      | tar -xz \
 && ./bin/installdependencies.sh \
 && mkdir -p /home/runner/state \
 && chown -R runner:runner /home/runner

COPY --chmod=755 entrypoint.sh /entrypoint.sh
USER runner
ENTRYPOINT ["/entrypoint.sh"]
