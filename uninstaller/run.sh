#!/bin/sh
VENDOR=/system/vendor/unknown321/
BINARY=bcf.ko
user=system
group=system

CP="/xbin/busybox cp"
RM="/xbin/busybox rm"
MKDIR="/xbin/busybox mkdir"
CHMOD="/xbin/busybox chmod"
CHOWN="/xbin/busybox chown"
LN="/xbin/busybox ln"
GREP="/xbin/busybox grep"
TAR="/xbin/busybox tar"
SED="/xbin/busybox sed"
MD5="/xbin/busybox md5sum"
AWK="/xbin/busybox awk"
PRINTF="/xbin/busybox printf"
DD="/xbin/busybox dd"

LOG_FILE=/contents/upgrade.log

log()
{
        oldIFS=$IFS
        IFS="
"
        for line in $(echo "${1}"); do
                echo "$(date) ${line}" >> $LOG_FILE
        done
        IFS=$oldIFS
}


uninstall() {
  log "removing ${BINARY}"
  ${RM} -f ${VENDOR}/modules/${BINARY}

  log "removing ${BINARY} service"
  ${GREP} -q "init.${BINARY}.rc" "${INITRD_UNPACKED}/init.rc"
  if test $? -eq 0; then
    log "removing service"
    ${SED} -i "/import init.${BINARY}.rc/d" ${INITRD_UNPACKED}/init.rc
  fi
  ${RM} -f ${INITRD_UNPACKED}/init.${BINARY}.rc
}

log "uninstalling $(cat product_info)"

mount -t ext4 -o rw /emmc@android /system

uninstall

sync
umount /system