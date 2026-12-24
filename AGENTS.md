# Repository Guidelines

## Project Structure

This repository is an Android common Linux kernel tree. Architecture code is under `arch/`, device drivers under `drivers/`, shared interfaces under `include/`, and documentation under `Documentation/`. `out-pipa/` is a build-and-packaging Git submodule. Its `external-drivers/` directory is a nested Git submodule for camera, codec, and display integrations. Related KernelSU modules are sibling repositories such as `../pipa-hdr/`, `../pipa-powerhal/`, and `../pipa-video/`. Each repository requires its own commits. For nested submodule changes, commit from the innermost repository outward, then update the parent's pinned revision. Keep generated files and images in ignored output directories.

## Build and Validation

- `source out-pipa/env.sh` selects the ARM64 LLVM toolchain and Pipa DTB.
- `make O=out-pipa/dev olddefconfig` resolves the configured kernel options.
- `bash out-pipa/build.sh` is the one-command Pipa build and packaging entry point. It builds the kernel, DTB, and modules, then verifies and packages the boot images. Use `GPU_PROFILE=konabess bash out-pipa/build.sh` for the optional KonaBess profile. The script regenerates build configuration and replaces the selected profile's distribution directory.
- `make O=out-pipa/dev -j"$(nproc)" Image.gz qcom/sm8250-xiaomi-pipa.dtb modules` builds the stock Pipa kernel, DTB, and modules without running the full packaging pipeline.
- `bash out-pipa/package.sh` verifies and packages existing build outputs. Required host tools and setup are documented in `out-pipa/README.md`.
- Run `scripts/checkpatch.pl --no-tree` on patches and `git diff --check` before committing. For module changes, build the affected targets first. Kernel and device testing remain necessary for runtime or power-management changes.

## Coding Style

Follow Linux kernel conventions and nearby code. C uses kernel formatting, tabs for indentation, and descriptive function and structure names. Use `scripts/checkpatch.pl` for patch guidance. Keep changes focused, update relevant documentation, and do not commit generated images, keys, or build outputs.

## Tests

This tree has no single project-wide test command. Use relevant KUnit or selftests where available, build the affected configuration, and validate Pipa-specific changes on the target device. Record which build and device checks were run. `out-pipa/package.sh` verifies image contents, module signatures, symbol requirements, and SHA-256 manifests.

## Commits and Pull Requests

Recent commits use a short, scoped subject such as `pipa: fix ...`, `ath11k: ...`, or an upstream subsystem prefix. Explain the reason and behavior in the commit body. Keep commits focused. Pull requests should summarize the change, list build and runtime checks, identify device or configuration details, and include logs for kernel, suspend, or Wi-Fi fixes. Never include private signing material or device-specific secrets.
