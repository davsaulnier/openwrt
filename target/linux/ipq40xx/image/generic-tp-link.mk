DEVICE_VARS += TPLINK_BOARD_ID

define Device/tplink-deco-m5-common
	$(call Device/FitzImage)
	DEVICE_VENDOR := TP-Link
	SOC := qcom-ipq4019
	IMAGES += factory.bin
	IMAGE/factory.bin := append-rootfs | tplink-safeloader factory
	IMAGE/sysupgrade.bin := append-rootfs | tplink-safeloader sysupgrade | append-metadata
	DEVICE_PACKAGES += ipq-wifi-tplink_deco-m5 kmod-leds-lp5521
endef

define Device/tplink_deco-m4r-v3
	$(call Device/FitzImage)
	DEVICE_VENDOR := TP-Link
	DEVICE_MODEL := Deco M4R
	DEVICE_VARIANT := v3
	SOC := qcom-ipq4019
	TPLINK_BOARD_ID := DECO-M4R-V3
	# os-image@1 (0x4c0000) + file-system@1 (0xae0000)
	KERNEL_SIZE := 4864k
	IMAGE_SIZE := 16000k
	IMAGES += factory.bin
	IMAGE/factory.bin := append-rootfs | tplink-safeloader factory
	IMAGE/sysupgrade.bin := append-rootfs | tplink-safeloader sysupgrade | append-metadata
endef
TARGET_DEVICES += tplink_deco-m4r-v3

define Device/tplink_deco-m5-v1
	$(call Device/tplink-deco-m5-common)
	DEVICE_MODEL := Deco-M5
	DEVICE_VARIANT := v1
	TPLINK_BOARD_ID := DECO-M5
	KERNEL_SIZE := 4096k
	IMAGE_SIZE := 16640k
endef
TARGET_DEVICES += tplink_deco-m5-v1

define Device/tplink_deco-m5-v2
	$(call Device/tplink-deco-m5-common)
	DEVICE_MODEL := Deco-M5
	DEVICE_VARIANT := v2
	TPLINK_BOARD_ID := DECO-M5
	KERNEL_SIZE := 4096k
	IMAGE_SIZE := 16640k
endef
TARGET_DEVICES += tplink_deco-m5-v2

define Device/tplink_deco-m5-v3
	$(call Device/tplink-deco-m5-common)
	DEVICE_MODEL := Deco-M5
	DEVICE_VARIANT := v3
	TPLINK_BOARD_ID := DECO-M5
	KERNEL_SIZE := 4096k
	IMAGE_SIZE := 16640k
endef
TARGET_DEVICES += tplink_deco-m5-v3
