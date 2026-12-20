# Project commands. `make help` lists them.
GO ?= go
.PHONY: help doctor build test packages iso run run-disk clean

help:
	@echo "doctor  check build tools"
	@echo "build   build bin/distroctl"
	@echo "test    go vet + go test + module definition check"
	@echo "packages build packages/* in a clean chroot into repo/ (sudo make packages)"
	@echo "iso     build the live ISO into out/ (needs root: sudo make iso)"
	@echo "run     boot the newest ISO in QEMU (UEFI, disposable disk)"
	@echo "run-disk boot the VM disk (after installing to it)"
	@echo "clean   remove build/, out/, bin/ (needs root if an ISO was built)"

doctor:
	@for t in $(GO) mkarchiso rsvg-convert qemu-system-x86_64 qemu-img; do \
	  command -v $$t >/dev/null && echo "ok      $$t" || echo "MISSING $$t"; done
	@test -r /usr/share/edk2/x64/OVMF_CODE.4m.fd && echo "ok      OVMF" || echo "MISSING OVMF (edk2-ovmf)"
	@command -v shellcheck >/dev/null && echo "ok      shellcheck" || echo "optional shellcheck (lint skipped)"

build:
	CGO_ENABLED=0 $(GO) build -trimpath -o bin/distroctl ./cmd/distroctl

test:
	$(GO) vet ./cmd/... ./internal/...
	$(GO) test ./cmd/... ./internal/...
	@if command -v shellcheck >/dev/null; then shellcheck scripts/*.sh archiso/profiledef.sh; fi

packages:
	./scripts/build-packages.sh

iso:
	./scripts/build-iso.sh

run:
	./scripts/run-vm.sh

run-disk:
	BOOT=disk ./scripts/run-vm.sh

clean:
	rm -rf build out bin repo
