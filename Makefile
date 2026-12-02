# BeebAsm is not part of this repository: use a local build in
# tools/beebasm/build if there is one, else beebasm on the PATH.
# Override with: make BEEBASM=/path/to/beebasm
LOCAL_BEEBASM := tools/beebasm/build/beebasm
BEEBASM ?= $(if $(wildcard $(LOCAL_BEEBASM)),$(LOCAL_BEEBASM),beebasm)
PYTHON  := python3

all: build/notulous.ssd

# never leave a half-built disc behind for 'make disc' to copy
.DELETE_ON_ERROR:

build/gfx.stamp: tools/mkgfx.py
	mkdir -p build
	$(PYTHON) tools/mkgfx.py build
	touch $@

build/notulous.ssd: src/notulous.asm build/gfx.stamp
	$(BEEBASM) -i src/notulous.asm -do $@ -opt 3 -boot NOTUL -title NOTULOUS -v > build/notulous.lst

# copy the build to the disc image kept in the repository
disc: build/notulous.ssd
	mkdir -p disc
	cp build/notulous.ssd disc/notulous.ssd

# regenerate README.md (icons, a jsbeeb screenshot) from the template
readme: disc
	$(PYTHON) tools/gen_readme.py

clean:
	rm -rf build

.PHONY: all disc readme clean
