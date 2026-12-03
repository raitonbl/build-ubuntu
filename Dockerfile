FROM ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd

ARG GO_VERSION=1.27.4
ARG GO_SHA256=7226736c2339719cda28fbf3a54d71aa63bcefe376e98cef00034268dab24840
ARG GOLANGCI_LINT_VERSION=2.14.0
ARG TRIVY_VERSION=0.76.2
ARG TRIVY_SHA256=bc0fc726e017b8927a62b2d3531d7a84ee01769daf5c99ed866dced54089fdbf
ARG BUN_VERSION=1.4.5
ARG BUN_SHA256=94559b3b528995a49452f9f2404cec74f2efd7d06e0a000a8cd214b02c3666eb
ARG GH_VERSION=2.106.0
ARG GH_SHA256=a476449fa9625413c54a3734eded62e9e480e49f421ff08e7f3b3879c059a033
ARG ZOLA_VERSION=0.23.6
ARG ZOLA_SHA256=8f5132b3522412d04e395e0b25f6d68613ad272a873e54a2b3ebf664873024a4

# gcc and libc6-dev: `go test -race` needs cgo. python3: the docs checks, standard library only.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl gcc git libc6-dev make python3 unzip \
 && rm -rf /var/lib/apt/lists/*

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]
WORKDIR /tmp/tools
RUN fetch() { curl -fsSLo "$1" "$2" && echo "$3  $1" | sha256sum -c -; }; \
    fetch go.tgz "https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz" "$GO_SHA256"; \
    tar -C /usr/local -xzf go.tgz; \
    # Built from source: the release binary embeds an older Go stdlib with fixed HIGH CVEs. Modules are verified by sum.golang.org.
    GOTOOLCHAIN=local CGO_ENABLED=0 GOBIN=/usr/local/bin GOMODCACHE=/tmp/tools/mod GOCACHE=/tmp/tools/cache \
      /usr/local/go/bin/go install "github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v${GOLANGCI_LINT_VERSION}"; \
    fetch trivy.tgz "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-64bit.tar.gz" "$TRIVY_SHA256"; \
    tar -xzf trivy.tgz -C /usr/local/bin trivy; \
    fetch bun.zip "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-x64.zip" "$BUN_SHA256"; \
    unzip -j bun.zip bun-linux-x64/bun -d /usr/local/bin; \
    # bunx is bun under another name; bun's own installer makes the same link.
    ln -s bun /usr/local/bin/bunx; \
    fetch zola.tgz "https://github.com/getzola/zola/releases/download/v${ZOLA_VERSION}/zola-v${ZOLA_VERSION}-x86_64-unknown-linux-gnu.tar.gz" "$ZOLA_SHA256"; \
    tar -xzf zola.tgz -C /usr/local/bin zola; \
    fetch gh.tgz "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_amd64.tar.gz" "$GH_SHA256"; \
    tar -xzf gh.tgz --strip-components=2 -C /usr/local/bin "gh_${GH_VERSION}_linux_amd64/bin/gh"; \
    rm -rf /tmp/tools
WORKDIR /

# GOTOOLCHAIN=local: a go.mod asking for a newer Go fails instead of downloading an unpinned toolchain.
ENV PATH=/usr/local/go/bin:/root/go/bin:$PATH \
    GOTOOLCHAIN=local

RUN go version && golangci-lint version && trivy --version && bun --version && bunx --version && python3 --version && zola --version && gh --version

LABEL org.opencontainers.image.source="https://github.com/raitonbl/build-ubuntu" \
      org.opencontainers.image.description="CI image bzxdc on Ubuntu 26.04 with Go, golangci-lint, trivy, bun, zola and gh"
