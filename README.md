# build-ubuntu

One CI image, on Ubuntu 26.04, with every tool the [raitonbl/sauron](https://github.com/raitonbl/sauron) pipeline needs.
Published as `ghcr.io/raitonbl/build-ubuntu`.

## What's inside

| Tool | Version |
|---|---|
| Go | 1.27.4 |
| golangci-lint | 2.14.0 |
| trivy | 0.76.2 |
| bun | 1.4.5 |
| zola | 0.23.6 |
| gh | 2.106.0 |

- **Base:** `ubuntu:26.04`, pinned by digest.
- **Packages:** `ca-certificates curl gcc git libc6-dev make python3 unzip`. `gcc` and `libc6-dev` are there because `go test -race` needs cgo; `python3` runs the docs checks.
- **`bunx`** is a link to `bun`, as bun's own installer makes it.
- **Checksums:** every download is checked against the SHA-256 from the tool's official release.
- **golangci-lint is built from source** with the image's Go, because the release binary embeds an older Go standard library with fixed HIGH CVEs. Its modules are verified by the Go checksum database (`sum.golang.org`). To bump it, change only `GOLANGCI_LINT_VERSION`.
- **`GOTOOLCHAIN=local`:** a `go.mod` asking for a newer Go fails instead of downloading a toolchain nobody pinned.
- **Platform:** `linux/amd64` only.

Not in the image, on purpose:

- the trivy vulnerability database, downloaded at run time so it never goes stale;
- the Go module cache, which belongs to the consuming pipeline;
- buf, which runs through `go run`;
- PlantUML, because Java would bloat every other job.

## Why one image, not one per language

A small team maintains this, so the deciding factor is maintenance, not image size.

A family of specialised images (a base, then `:golang-<v>`, `:bun-<v>`, and so on) means several images to build, scan, pin and bump.
A base bump rebuilds every child, and each consumer has to track which digest belongs to which job.
That is work with no payoff for us.

One image is enough because:

- **Nothing conflicts.** Go, bun, golangci-lint, trivy and zola are self-contained binaries. They share no runtimes or libraries, so they live side by side without trouble.
- **One digest to manage.** One image to build, one to scan, one digest to pin, one place to bump a version.
- **Size barely matters.** The runners are self-hosted: an image is pulled once and then cached, so its size costs almost nothing after the first pull.

What it costs:

- every job carries every tool, so each job has a larger attack surface than it strictly needs;
- bumping any one tool rebuilds the whole image.

Both are acceptable at our scale. If a tool ever conflicts with another, or the team and the number of pipelines grow, revisit this.
The full reasoning is in [ASSESSMENT.md](ASSESSMENT.md).

## Using it

Pin the digest, never a tag:

```yaml
jobs:
  test:
    runs-on: [Linux, X64]
    container: ghcr.io/raitonbl/build-ubuntu@sha256:<digest>
```

Each push to `main` writes the digest to pin into the workflow run summary.

Tags `26.04` and `26.04-<commit>` exist for humans; CI should not depend on them.

## Building locally

```sh
docker build -t build-ubuntu .
docker run --rm build-ubuntu go version
```

## Updating a tool

1. Change the version `ARG` in the [Dockerfile](Dockerfile).
2. Replace its `*_SHA256` with the checksum from the tool's official release.
3. Open a pull request. The pipeline builds the image and runs the scan.
4. After merge, take the new digest from the run summary and pin it in the consumers.

## Pipeline

[`.github/workflows/image.yaml`](.github/workflows/image.yaml):

- a pull request builds and scans;
- `main` builds, scans, pushes, and writes the digest to the run summary;
- the scan fails on any HIGH or CRITICAL vulnerability that has a fix (`--ignore-unfixed`).

## License

See [LICENSE](LICENSE).
