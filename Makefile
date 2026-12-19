# vite-plus-termux — Termux-only build. See README.md / docs/architecture.md.
SHELL := /bin/bash

.PHONY: build package test fetch patch clean

build: ## fetch + patch + cross-compile + verify (needs NDK)
	bash ./scripts/build.sh

package: ## .deb + pacman pkg + npm tarballs + SHA256SUMS under dist/
	bash ./scripts/package.sh

fetch: ## clone pinned vite-plus/rolldown/oxc-node/vite-task trees
	bash ./scripts/fetch-upstream.sh

patch: fetch ## apply Termux transforms (fail loud on drift)
	bash ./scripts/apply-patches.sh

test: ## shell unit tests (no upstream tree needed)
	bash ./tests/run.sh

clean: ## remove build/ and dist/ (keeps nothing generated)
	rm -rf build dist
