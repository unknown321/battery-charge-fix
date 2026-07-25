#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/kprobes.h>
#include <asm/cacheflush.h>

#define EXPECTED_BATTERY_STATUS_ADDR 0xc05863d4
#define BATTERY_PATCH_ADDR 0xc0586514

static const char BATTERY_PATCH_EXPECTED[4] = {0x2d, 0x00,0x00, 0x0a};
static const char BATTERY_PATCH_NEW[4] = {0x2d, 0x00,0x00, 0x1a};

static int __init bcf_init(void) {
    printk(KERN_INFO "[BCF] Battery charge fix init\n");

    int ret = 0;

    ret = kallsyms_lookup_name("bq24262_wmport_status_read");
    if (ret == 0) {
        printk(KERN_INFO "[BCF] symbol not found\n");
        return ret;
    }

    if (ret != EXPECTED_BATTERY_STATUS_ADDR) {
        printk(KERN_INFO "[BCF] looking for function addr, got %x, expected %x\n", ret, EXPECTED_BATTERY_STATUS_ADDR);
        return 1;
    }

    if (memcmp((void*)BATTERY_PATCH_ADDR, BATTERY_PATCH_EXPECTED, 4) != 0) {
        printk(KERN_INFO "[BCF] unexpected memory sequence, aborting patch\n");
        return 1;
    }

    set_memory_rw(BATTERY_PATCH_ADDR, 4);
    memcpy((void*)BATTERY_PATCH_ADDR, (void*)BATTERY_PATCH_NEW, 4);
    set_memory_ro(BATTERY_PATCH_ADDR, 4);

    printk(KERN_INFO "[BCF] patched!\n");
    return 0;
}

static void __exit bcf_exit(void)
{
    printk(KERN_INFO "[BCF] unloaded\n");
}

module_init(bcf_init)
module_exit(bcf_exit)
MODULE_LICENSE("GPL");