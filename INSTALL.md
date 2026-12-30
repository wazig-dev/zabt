# Installing Zabt

Pre-built binaries are published to [GitHub Releases](https://github.com/wazig-dev/zabt/releases).

## ghr (recommended)

[ghr](https://cataggar.github.io/ghr/) is an installer for GitHub releases. It downloads the right binary for your platform, places it on `PATH`, and can upgrade it later.

```sh
ghr install wazig-dev/zabt
```

To install a specific version:

```sh
ghr install wazig-dev/zabt@v1.0.0-beta.3
```

`ghr` checks downloads against their GitHub build attestations. To check a downloaded archive yourself:

```sh
gh attestation verify <archive> --repo wazig-dev/zabt
```

Each archive is a tar file compressed with zstd, named after the platform, such as `zabt-windows-x64.tzst`. To extract one without `ghr`:

```sh
zstd -dc zabt-windows-x64.tzst | tar -xf -
```

The names have no version, so a link such as <https://github.com/wazig-dev/zabt/releases/latest/download/zabt-linux-x64.tzst> always gets the latest release. Releases up to `v1.0.0-beta.2` have the version in each name, and use `.tar.gz`.

## Upgrading from wabt

Zabt was published as `wabt` from `cataggar/wabt` until version 3.0.0-dev.21. Its versions start again at 1.0.0-beta.1, so 1.0.0-beta.1 is newer than every `wabt` release.

Install Zabt as above, then remove the old tool:

```sh
ghr uninstall cataggar/wabt
```

There is no `wabt` alias. If you use the tool in scripts or as a library:

- Run `zabt` instead of `wabt`. The subjects, verbs and options are the same.
- In Zig, the package in `build.zig.zon` and its artifacts are named `zabt`. If your `build.zig` creates a module from `src/root.zig`, you choose its import name.
- The `schema` field in OCI JSON output is `zabt.oci.*` instead of `wabt.oci.*`.

The `wabt-bin` package on PyPI is no longer updated.

## From source

Requires [Zig](https://ziglang.org/) 0.17. No other dependencies.

```sh
git clone --recursive https://github.com/wazig-dev/zabt
cd zabt
zig build -Doptimize=safe
```

Binaries are written to `zig-out/bin/`.
