CONFIG ?= abacus-2.yaml
MEM ?= 4g
CPUS ?= 4
VOLUME ?= abacus-build
OUT ?= $(CURDIR)/out
BUILD ?= $(CURDIR)/rpi-image-gen/build
NETWORK ?= $(if $(filter Linux,$(shell uname -s)),--network host)
RUNUSER ?= $(if $(filter Darwin,$(shell uname -s)),--user root)

SECRETS := $(CURDIR)/rpi-image-gen/secrets
overrides = IGconf_ssh_host_keydir=$(1) IGconf_wifi_passfile=$(1)/wifi_pass

.PHONY: image native clean secrets

secrets:
	@bash scripts/secrets.sh $(SECRETS)

image: secrets
	docker build $(NETWORK) -t abacus-rig --build-arg UID=$(shell id -u) - < Dockerfile
	docker volume create $(VOLUME) >/dev/null
	docker run --rm -v $(VOLUME):/build debian:trixie chown $(shell id -u) /build
	docker run --rm --privileged $(RUNUSER) $(NETWORK) --memory=$(MEM) --memory-swap=$(MEM) --cpus=$(CPUS) \
		-v $(CURDIR)/rpi-image-gen:/src:ro -v $(VOLUME):/build \
		abacus-rig build -S /src -c $(CONFIG) -B /build -- $(call overrides,/src/secrets)
	mkdir -p $(OUT)
	docker run --rm -v $(VOLUME):/build -v $(OUT):/out debian:trixie \
		sh -c 'cp "$$(ls -dt /build/deploy-* | head -1)"/*.img.zst /out/ && chown $(shell id -u) /out/*.img.zst'
	ls -lh $(OUT)/*.img.zst

native: secrets
	mkdir -p $(BUILD)
	rpi-image-gen build -S $(CURDIR)/rpi-image-gen -c $(CONFIG) -B $(BUILD) -- $(call overrides,$(SECRETS))
	ls -lh $(BUILD)/deploy-*/*.img.zst

clean:
	docker volume rm -f $(VOLUME)
	if [ -d $(BUILD) ]; then docker run --rm -v $(BUILD):/w debian:trixie find /w -mindepth 1 -delete; fi
	rm -rf $(BUILD)
