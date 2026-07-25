obj-m += bcf.o
ccflags-y := -DDEBUG -O2 -std=gnu99 -Wno-declaration-after-statement -Werror

all:
	make -C ../kernel M=$(PWD) ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- modules
	arm-linux-gnueabihf-strip -g bcf.ko

clean:
	make -C ../kernel M=$(PWD) ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- clean