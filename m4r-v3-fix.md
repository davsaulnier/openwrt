## TP-Link Deco M4R v3: fixing settings lost on reboot

This fork adds TP-Link Deco M4R v3 support (`tplink_deco-m4r-v3`, target
`ipq40xx/generic`). It fixes a bug in the community 24.10 build where every
setting is lost on reboot or power loss. Hardware details and the flash layout
are in [deco-m4r-v3-hardware.md](deco-m4r-v3-hardware.md).

The V3 is an IPQ4019 board (Deco M5 hardware in an M4R case). It is a different
device from the M4R v1/v2 (ath79): never flash a v1/v2 image on it.

### Do you have this problem?

Run these on the router:

```
mount | grep overlay
logread | grep mount_root
```

You are affected if the overlay is on `tmpfs` (for example
`overlayfs:/tmp/root on / type overlay`) and the log shows
`mount_root: failed - mount -t jffs2 /dev/loop0 ...` followed by
`using temporary tmpfs overlay`.

The affected build reports `OpenWrt 24.10-SNAPSHOT r28660-33a3fc9134`. It comes
from caeklol's `openwrt-24.10` branch, now at
[github.com/abunchofdroppedapples/openwrt](https://github.com/abunchofdroppedapples/openwrt).

### Cause

- That build splits the active firmware slot into two plain partitions,
  `1:HLOS` (kernel) and `1:rootfs` (squashfs). Nothing creates a `rootfs_data`
  partition, so OpenWrt falls back to a loop device. jffs2 cannot mount on a
  loop device, so the overlay ends up in RAM.
- The same build marks every flash partition read-only. As a result,
  `sysupgrade` and `mtd write` cannot work from it.

### The fix

The support in this repository uses one `firmware` partition marked
`compatible = "denx,fit"`, like the upstream Deco M5. At boot, OpenWrt splits it
into `kernel`, `rootfs` and `rootfs_data` (writable jffs2, about 6.8 MB). The
flash map follows the TP-Link partition tables read from the device:

- `firmware` covers `0x1020000`–`0x1fc0000` (`os-image@1` + `file-system@1`).
- The TP-Link data at `0x1fc0000`–`0x2000000` (soft-version, profile,
  default-config, url-sig) stays read-only.
- The kernel slot is `0x4c0000`, the same as the community build, so the boot
  loader loads the kernel from the same place. The build fails if the kernel is
  bigger.

Files:

- `target/linux/ipq40xx/dts/qcom-ipq4019-deco-m4r-v3.dts`: device tree (Deco M5
  base, M4R v3 partitions, GPIO LEDs 28/32/35, reset on GPIO 18).
- `target/linux/ipq40xx/image/generic-tp-link.mk`: image recipe.
- `target/linux/ipq40xx/base-files/etc/board.d/02_network`: `lan` and `wan`
  ports.
- `tools/firmware-utils/patches/001-tplink-safeloader-add-Deco-M4R-v3.patch`:
  `DECO-M4R-V3` layout for `tplink-safeloader`.

### Building

```
cat > .config <<'EOF'
CONFIG_TARGET_ipq40xx=y
CONFIG_TARGET_ipq40xx_generic=y
CONFIG_TARGET_ipq40xx_generic_DEVICE_tplink_deco-m4r-v3=y
EOF
make defconfig
make -j$(nproc)
```

The image is
`bin/targets/ipq40xx/generic/openwrt-ipq40xx-generic-tplink_deco-m4r-v3-squashfs-sysupgrade.bin`.
A first build takes about an hour.

### Installing from the affected 24.10 build

> **Warning:** this writes the boot flash directly. If the new image does not
> boot, the only recovery is a serial console (the V3 pads are not confirmed).
> The TP-Link recovery page (`192.168.0.1`) rejects OpenWrt images, so it is not
> a fallback. Proceed at your own risk.

**1. Build a module that unlocks the flash.** Because the 24.10 build has a
non-standard kernel config, the official `kmod-mtd-rw` packages do not load.
Build `mtd-rw` from the exact same source:

```
git worktree add ../openwrt-24.10-fork 33a3fc9134   # after fetching the fork's openwrt-24.10 branch
cd ../openwrt-24.10-fork
./scripts/feeds update packages && ./scripts/feeds install kmod-mtd-rw
cat > .config <<'EOF'
CONFIG_TARGET_ipq40xx=y
CONFIG_TARGET_ipq40xx_generic=y
CONFIG_TARGET_ipq40xx_generic_DEVICE_tplink_deco-m4r-v3=y
CONFIG_PACKAGE_kmod-mtd-rw=m
EOF
make defconfig
make -j$(nproc) tools/install toolchain/install
make -j$(nproc) target/linux/compile
make package/feeds/packages/mtd-rw/compile
find build_dir -name mtd-rw.ko -path '*ipkg*'
```

**2. Remove the metadata from the sysupgrade image** on your PC. Keep everything
up to and including the `deadc0de` end-of-filesystem marker:

```
f=openwrt-ipq40xx-generic-tplink_deco-m4r-v3-squashfs-sysupgrade.bin
off=$(grep -obUaP '\xde\xad\xc0\xde' "$f" | cut -d: -f1 | awk '$1 % 65536 == 0' | tail -1)
head -c $((off + 4)) "$f" > fw.bin
```

**3. Copy both files to the router** (`scp -O mtd-rw.ko fw.bin root@192.168.1.1:/tmp/`),
then run on the router:

```
insmod /tmp/mtd-rw.ko i_want_a_brick=1
cat /proc/mtd    # check: mtd14 = "1:HLOS" (0x4c0000), mtd15 = "1:rootfs"
cat /sys/class/mtd/mtd14/flags /sys/class/mtd/mtd15/flags   # must be 0xc00 (writable)

dd if=/tmp/fw.bin bs=64k skip=76 > /tmp/rootfs.part
dd if=/tmp/fw.bin bs=64k count=76 > /tmp/hlos.part
mtd erase /dev/mtd15
mtd write /tmp/rootfs.part /dev/mtd15
mtd write /tmp/hlos.part /dev/mtd14
cmp /tmp/hlos.part /dev/mtd14 && echo kernel OK
reboot
```

Use the `/dev/mtdN` paths: the `mtd` tool treats `:` in a name such as
`1:rootfs` as a separator and fails. The order (rootfs first, kernel last) keeps
the old kernel in place until the very end. `76` blocks of 64 KB equals the
`0x4c0000` kernel slot.

**4. Check after the reboot:**

```
grep rootfs_data /proc/mtd         # the partition exists
mount | grep ' /overlay '          # /dev/mtdblock17 on /overlay type jffs2
```

Then change a setting, reboot and check that it is still there. The router's
SSH host key changes once after the upgrade; after that it is kept.

From then on, upgrades are a normal `sysupgrade` with the `sysupgrade.bin`
image.

### Optional: web interface (LuCI)

The image built above has no LuCI. To install it from the snapshot package
servers (userspace only, about 1 MB):

```
cat >> /etc/apk/repositories.d/customfeeds.list <<'EOF'
https://downloads.openwrt.org/snapshots/packages/arm_cortex-a7_neon-vfpv4/luci/packages.adb
https://downloads.openwrt.org/snapshots/packages/arm_cortex-a7_neon-vfpv4/packages/packages.adb
EOF
apk update && apk add luci
```

Installed packages are lost on `sysupgrade`; run `apk update && apk add luci`
again afterwards.

### Limits

- Tested on one unit (EU, XMC XM25QH256 flash). The GigaDevice and EON flash
  variants are expected to work but are not tested.
- `sysupgrade` from this build to a newer one has not been tested yet.
- The procedure below (installing from stock TP-Link firmware) was **not**
  performed on the test unit, which already ran OpenWrt. It is assembled from the
  community sources cited and is the riskiest path here.
