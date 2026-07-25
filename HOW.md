How?
===

After 7 years my NW-A50 battery started to fail: 2 hours of music drained ~50%. Time to replace it!

The part number is `LIS1623HNPC`; easy to find on any online Chinese market. So I got one for about $20 and soldered it
instead of old one. Unfortunately, it was a knock-off part, so it reported both temperature and charge wrong. Device was
working, but charging indicator was flashing with temperature icon, urging to cool it down. In fact, charging was
working too, but it was discovered much later.

This problem has been known for a while; NW-A50 owners had to play the lottery by buying batteries from random
manufacturers and see if it works. Obviously, this is undesirable, so I decided to resolder old battery controller to
the new battery. It was a failure and I think that all parts (batteries and controllers) were damaged beyond repair
during that procedure: device refused to boot even with `new battery`-`new controller` combo, showing only "low charge"
image. I decided to play the game and bought another one from another manufacturer.

<img src="images/battery.png" width="50%">

Store page stated A35/A45/A55, but the label says otherwise. It, too, gave me temperature icon despite being room
temperature. Some sources mentioned that it might be caused by wrong choice of resistors, which are different for A55
and older models; I am not good with electronic parts that small, so this path was closed.

At that point another battery looked like a bad investment, so I turned to source code.

### The code

From kernel logs it seemed that battery is controlled by `bq24262_wmport` built-in module.

Let's grab kernel source [here, linux-kernel-3.10.26.tar.gz][1].

Source file is `./drivers/power/bq24262_wmport/bq24262_wmport.c` and it has a `DEBUG_IGNORE_BATTERY_TEMP_ENABLE`
variable used in `bq24262_wmport_status_read`, which forces the driver to ignore all temperature-related issues and
reports it as "Good":

```c++
if ((DEBUG_IGNORE_BATTERY_TEMP_ENABLE == 0) || ((bq24262_wmport_debug&DEBUG_FLAG_IGNORE_BATTERY_TEMP) == 0)) {
  if (bc->config_ptr!=NULL && bc->config_ptr->notify_health){
      switch (battery_temp_state) {
      case BQ24262_WMPORT_BATTERY_TEMP_STATE_NORMAL:
          ...
  } else {
      battery_temp_state = BQ24262_WMPORT_BATTERY_TEMP_STATE_NORMAL;
  }
```

Unfortunately, this variable is set to 0 in production build and there is no user-friendly way to control it in the
runtime.

### Rebuild the module?

Since we have source code, we can try to just rebuild it as a standalone module and load it over the built-in one. It
didn't work, rebuilt module had issues with missing symbols, refusing to load. Even if it did load, I had some doubts if
it will work over the built-in one (unlikely).

Rebuilding whole kernel is not possible; there are some missing files from vendor. Last time I made stubs for those, and
it failed to boot.

### Patch the runtime?

What if we just patch the function in the runtime? We have root access anyway, so we are free to do anything.

#### Kprobes

There is a nice mechanism called [kprobes][2], which allows us to attach to any point in the kernel code and modify
memory / instructions / registers. Kprobes were enabled during compilation:

```shell
CONFIG_KPROBES=y
CONFIG_KRETPROBES=y
CONFIG_HAVE_KPROBES=y
CONFIG_HAVE_KRETPROBES=y
# CONFIG_KPROBES_SANITY_TEST is not set
# CONFIG_KPROBE_EVENT is not set
# CONFIG_PROBE_EVENTS is not set
# CONFIG_ARM_KPROBES_TEST is not set
```

However, every time I tried to register the probe, a hang occurred. It seems that ARM has its own kprobes
implementation, which has to be turned on explicitly (it was not).

#### Just patch the memory

Let's take the most straightforward way - just patch it online using `memcpy`. But what and where?

First, we need a kernel image. You can extract it from firmware file, but I decided to dump it from the device.

```shell
# on device
bash-3.2# cat /proc/dumchar_info | grep bootimg
bootimg      0x0000000001000000   0x0000000002180000   2   /dev/block/mmcblk0p8

bash-3.2# dd if=/dev/block/mmcblk0p8 of=/contents_ext/kernel_ramfs.img

# pc
$ adb pull /contents_ext/kernel_ramfs.img
$ abootimg -x kernel_ramfs.img
$ dd if=zImage of=zimage skip=1 bs=512
$ binwalk -e zimage
# produces _zimage.extracted/3D14
```

At this point we can load `_zimage.extracted/3D14` into Ghidra. However, there are no symbols and all addresses are
wrong - strings are never referenced. The base address is wrong, let's find it:

```shell
# on device
bash-3.2# head -1 /proc/kallsyms 
c0008000 T stext

bash-3.2# grep bq24262_wmport_status_read /proc/kallsyms      
c05863d4 T bq24262_wmport_status_read
```

In Ghidra, go to `Window` -> `Memory map` -> `Home icon`, change image base to `0xc0008000`. Now strings are resolved
correctly, and we can navigate right to `0xc05863d4` where our function lives. I decided to invert the condition at
`0xc0586514` so it will count `DEBUG_IGNORE_BATTERY_TEMP_ENABLE` as true and set battery health to "Good".

Compile, push, `insmod` and reattach USB cable - it just works.

```shell
cat /sys/devices/platform/mt-i2c.2/i2c-2/2-006b/power_supply/battery/uevent

POWER_SUPPLY_NAME=battery
POWER_SUPPLY_STATUS=Charging
POWER_SUPPLY_HEALTH=Good
POWER_SUPPLY_ONLINE=1
POWER_SUPPLY_PRESENT=1
POWER_SUPPLY_VOLTAGE_NOW=4017919
POWER_SUPPLY_CAPACITY=85
```

### Issues

Of course, this is not an ideal solution. Now battery shows charging animation, but it never finishes - values are still
reported wrong. It also might cause some issues, like turning off even though indicator shows that it still has some
juice left. I also have no idea what happens on controller-battery level when it is fully charged - should there be some
action from software like "okay, you are charged, stop accepting the current for some time" command?

### Notes

- kernel module was not tested with Walkman One or other firmware versions
- adb was enabled with [wampy][3]

[1]: https://oss.sony.net/Products/Linux/Audio/NW-A57.html
[2]: https://docs.kernel.org/trace/kprobes.html
[3]: https://github.com/unknown321/wampy