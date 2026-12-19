.PHONY: all droidspaces_defconfig
all: droidspaces_defconfig
droidspaces_defconfig:
	OUT_DIR="$(O)" bash ./build.sh
