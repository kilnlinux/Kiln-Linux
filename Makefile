# Project commands. `make help` lists them.
GO ?= go
.PHONY: help doctor build test test-boot packages keygen publish iso run run-disk clean

help:
	@echo "doctor  check build tools"
	@echo "build   build bin/kilnctl"
	@echo "test    installer, publisher, Go tests and lint"
	@echo "test-boot boot latest ISO offline in UEFI and BIOS"
	@echo "packages build packages/* in a clean chroot into repo/ (sudo make packages)"
	@echo "keygen  create the package signing key (once; asks for a passphrase)"
	@echo "publish sign repo/ and upload it as the online [kiln] repository"
	@echo "iso     build the live ISO into out/ (needs root: sudo make iso)"
	@echo "run     boot the newest ISO in QEMU (UEFI, disposable disk)"
	@echo "run-disk boot the VM disk (after installing to it)"
	@echo "clean   remove build/, out/, bin/ (needs root if an ISO was built)"

doctor:
	@for t in $(GO) mkarchiso rsvg-convert qemu-system-x86_64 qemu-img gpg gh; do \
	  command -v $$t >/dev/null && echo "ok      $$t" || echo "MISSING $$t"; done
	@test -r /usr/share/edk2/x64/OVMF_CODE.4m.fd && echo "ok      OVMF" || echo "MISSING OVMF (edk2-ovmf)"
	@command -v shellcheck >/dev/null && echo "ok      shellcheck" || echo "optional shellcheck (lint skipped)"

build:
	CGO_ENABLED=0 $(GO) build -trimpath -o bin/kilnctl ./cmd/kilnctl

test:
	python3 scripts/test-installer.py
	bash scripts/test-publish.sh
	$(GO) vet ./cmd/... ./internal/...
	$(GO) test ./cmd/... ./internal/...
	@if command -v shellcheck >/dev/null; then shellcheck scripts/*.sh archiso/profiledef.sh; fi

test-boot:
	bash scripts/test-boot.sh

packages:
	./scripts/build-packages.sh

keygen:
	./scripts/repo-key.sh

publish:
	./scripts/publish-repo.sh

iso:
	./scripts/build-iso.sh

run:
	./scripts/run-vm.sh

run-disk:
	BOOT=disk ./scripts/run-vm.sh

clean:
	rm -rf build out bin repo
