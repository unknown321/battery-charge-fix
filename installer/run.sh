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


install() {
  log "installing ${BINARY}"
  ${MKDIR} -p ${VENDOR}/modules
  ${CP} ${BINARY} ${VENDOR}/modules

  log "installing ${BINARY} service"
  ${CP} "init.${BINARY}.rc" ${INITRD_UNPACKED}/
  ${CHMOD} 0600 "${INITRD_UNPACKED}/init.${BINARY}.rc"
  ${GREP} -q "init.${BINARY}.rc" "${INITRD_UNPACKED}/init.rc"
  if test $? -ne 0; then
    log "adding service to init.rc"
    echo -e "import init.${BINARY}.rc\n$(cat ${INITRD_UNPACKED}/init.rc)" > "${INITRD_UNPACKED}/init.rc"
  fi
}

log "installing $(cat product_info)"

mount -t ext4 -o rw /emmc@android /system

install

sync
umount /system