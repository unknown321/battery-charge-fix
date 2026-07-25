# any image with arm-linux-gnueabihf will do
# run make DOCKER= to build on host
IMAGE=192.168.10.102:5000/unknown/wampy-builder:431e19f2ebb6
DOCKER=docker run -it --rm -v `pwd`:`pwd` -w `pwd` $(IMAGE)

PRODUCT=battery-charge-fix
DEVICES=A50=1 A30=0 A40=0 A50Z=0 WM1AZ=0 ZX300=0 DMPZ1=0 A40MOD_ONLY=0 A30MOD_ONLY=0

KERNEL_FILE=linux-kernel-3.10.26.tar.gz
KERNEL_URL=https://prodgpl.blob.core.windows.net/download/Audio/NW-A57/$(KERNEL_FILE)

$(KERNEL_FILE):
	wget $(KERNEL_URL)

kernel/build.sh: | $(KERNEL_FILE)
	mkdir -p kernel
	tar -C kernel/ -xf $(KERNEL_FILE)

kernel/.config: kernel/build.sh
	make -C kernel CROSS_COMPILE=arm-linux-gnueabihf- olddefconfig BBDMP5_linux_debug_defconfig
	make -C kernel CROSS_COMPILE=arm-linux-gnueabihf- prepare
	make -C kernel CROSS_COMPILE=arm-linux-gnueabihf- scripts

src/bcf.ko: kernel/.config
	$(DOCKER) make -C src/ PWD=$(PWD)/src

product_info:
	echo -n "$(PRODUCT), version $(shell git describe --tags --abbrev=0)" > product_info

nw-installer/installer/userdata.tar.gz:
	cp product_info installer/
	cp src/bcf.ko installer/
	cat LICENSE.txt > nw-installer/installer/windows/LICENSE.txt.user
	tar -C installer -czf $@ \
		run.sh \
		product_info \
		init.bcf.ko.rc \
		bcf.ko

nw-installer/installer/userdata.uninstaller.tar.gz:
	cp product_info uninstaller
	tar -C uninstaller -czf $@ \
		product_info \
		run.sh

release-clean:
	$(MAKE) -C nw-installer OUTFILE=$(PRODUCT).exe APPNAME=$(PRODUCT) clean
	-rm -rf release
	-rm product_info

release: release-clean build
	$(MAKE) -C nw-installer OUTFILE=$(PRODUCT).uninstaller.exe APPNAME=$(PRODUCT)-uninstaller $(DEVICES) USERDATA_FILENAME=userdata.uninstaller.tar.gz build
	mkdir -p release/uninstaller
	cd nw-installer/installer/nw-a50/ && tar -czvf ../../../release/uninstaller/nw-a50.uninstaller.tar.gz NW_WM_FW.UPG && rm NW_WM_FW.UPG

	mkdir -p release/installer
	$(MAKE) -C nw-installer OUTFILE=$(PRODUCT).exe APPNAME=$(PRODUCT) build $(DEVICES) win
	cd nw-installer/installer/nw-a50/ && tar -czvf ../../../release/installer/nw-a50.tar.gz NW_WM_FW.UPG
	mv nw-installer/installer/windows/$(PRODUCT).exe release/installer/$(PRODUCT).$(shell date --iso).$(shell git describe --tags --abbrev=0).exe


build: src/bcf.ko product_info nw-installer/installer/userdata.tar.gz nw-installer/installer/userdata.uninstaller.tar.gz

clean:
	make -C src/ PWD=$(PWD)/src clean
	$(MAKE) -C nw-installer clean
	rm -rf release

.DEFAULT_GOAL := release

.PHONY: release clean build