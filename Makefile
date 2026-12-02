# BeebAsm is not part of this repository: use a local build in
# tools/beebasm/build if there is one, else beebasm on the PATH.
# Override with: make BEEBASM=/path/to/beebasm
LOCAL_BEEBASM := tools/beebasm/build/beebasm
BEEBASM ?= $(if $(wildcard $(LOCAL_BEEBASM)),$(LOCAL_BEEBASM),beebasm)
PYTHON  := python3

all: build/notulous.ssd

build/gfx.stamp: tools/mkgfx.py
	mkdir -p build
	$(PYTHON) tools/mkgfx.py build
	touch $@

build/notulous.ssd: src/notulous.asm build/gfx.stamp
	$(BEEBASM) -i src/notulous.asm -do $@ -opt 3 -boot NOTUL -title NOTULOUS -v > build/notulous.lst

clean:
	rm -rf build

.PHONY: all clean
