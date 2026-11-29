CONFIG ?= abacus-2.yaml
MEM ?= 4g
CPUS ?= 4
BUILD ?= $(CURDIR)/rpi-image-gen/build

.PHONY: image native clean

image:
	docker build --network host -t abacus-rig --build-arg UID=$(shell id -u) - < Dockerfile
	mkdir -p $(BUILD)
	docker run --rm --privileged --network host --memory=$(MEM) --memory-swap=$(MEM) --cpus=$(CPUS) \
		-v $(CURDIR)/rpi-image-gen:/src:ro -v $(BUILD):/build \
		abacus-rig build -S /src -c $(CONFIG) -B /build
	ls -lh $(BUILD)/deploy-*/*.img.zst

native:
	mkdir -p $(BUILD)
	rpi-image-gen build -S $(CURDIR)/rpi-image-gen -c $(CONFIG) -B $(BUILD)
	ls -lh $(BUILD)/deploy-*/*.img.zst

clean:
	docker run --rm -v $(BUILD):/w debian:trixie sh -c 'rm -rf /w/*'
