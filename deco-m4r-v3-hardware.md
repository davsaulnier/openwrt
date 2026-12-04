# TP-Link Deco M4R V3 — Hardware

The M4R V3 is a Qualcomm IPQ4019 board: Deco M5 v3 hardware in an M4R case. It is a completely different
design from the M4R V1 and V2, which use a MIPS QCA9563.

---

## 1. Core hardware

| Component | Details |
|---|---|
| **SoC** | Qualcomm IPQ4019, 4× ARMv7 Cortex-A7 (`ARMv7 Processor rev 5 (v7l)`) |
| **RAM** | 256 MB DDR |
| **Flash** | 32 MB SPI NOR (on `spi@78b5000`, chip select GPIO 12), no NAND |
| **Wi-Fi 2.4 GHz** | IPQ4019 internal radio (`a000000.wifi`), QCA4019 hw1.0, 2×2, channels 1–11 |
| **Wi-Fi 5 GHz** | IPQ4019 internal radio (`a800000.wifi`), QCA4019 hw1.0, 2×2, channels 36–177 |
| **Ethernet** | IPQ4019 internal switch + EDMA (one CPU port), Qualcomm QCA8072 dual gigabit PHY over PSGMII |
| **Ports** | 2× gigabit RJ45 (`lan`, `wan`) |
| **USB** | USB controllers exist in the SoC but no port is fitted |
| **LED** | One RGB LED on GPIOs |
| **Button** | Reset |

### Flash chip variants

The 32 MB NOR chip differs between units. All three are 256 Mbit:

| Chip | Vendor | JEDEC ID |
|---|---|---|
| `XM25QH256` | XMC | `20 60 19` |
| `GD25Q256` | GigaDevice | |
| `EN25QH256` | EON | |

### Ethernet

| Port | PHY | MDIO address |
|---|---|---|
| `lan` | QCA8072 port | 3 |
| `wan` | QCA8072 port | 4 |

- The switch (`c000000.switch`) connects to the SoC's EDMA controller (`c080000.ethernet`, `eth0`) internally
  at 1 Gbit/s.
- U-Boot reports the PHY as `PHY ID1: 0x4d`, `PHY ID2: 0xd0b2` (QCA8072).

### GPIOs

| Function | GPIO | Polarity |
|---|---|---|
| LED red | 28 | active low |
| LED green | 32 | active low |
| LED blue | 35 | active low |
| Reset button | 18 | active low |
| SPI flash chip select | 12 | — |

- The LEDs are driven directly by GPIOs. The lp5521 LED controller described for the Deco M5
  (I2C `0-0032`) is not present on this board.
- LED behaviour with stock firmware: green fast flash during U-Boot, green slow flash during kernel boot,
  yellow flash in recovery mode.

### MAC addresses and calibration

| Data | Location |
|---|---|
| Base MAC address | `OPAQUE` + `0x8` (6 bytes), i.e. flash `0x180008` (`default-mac`) |
| `lan` / `wan` MAC | base / base + 1 |
| 2.4 GHz pre-calibration | `0:ART` + `0x1000`, `0x2f20` bytes |
| 5 GHz pre-calibration | `0:ART` + `0x5000`, `0x2f20` bytes |

---

## 2. Serial console (UART)

| Item | Details |
|---|---|
| Serial ports | `ttyMSM0` at `0x78af000` (GPIO 16/17), `ttyMSM1` at `0x78b0000` (GPIO 8–11) |
| Console | `ttyMSM0`, 115200 8N1 |
| Voltage | 3.3 V (likely) |
| Wires needed | TXD, RXD, GND. **Never connect VCC.** |
| Stop autoboot | Type `tpl` repeatedly during boot |

The pad layout on the V3 board is not confirmed.

---

## 3. Boot chain

| Item | Details |
|---|---|
| SBL1 | `QC_IMAGE_VERSION_STRING=BOOT.BF.3.1.1-00103` |
| U-Boot | TP-Link `U-Boot 2012.07 [Chaos Calmer 15.05.1]`, `bootcmd=bootipq` |
| U-Boot prompt | `(IPQ40xx) #` |
| U-Boot copies | `0:APPSBL` (`0x0f0000`) and `0:APPSBL_1` (`0x0fa0000`); the two copies differ |
| Load address | `0x84000000` |
| Kernel format | FIT image, read from the start of the active `HLOS` slot |
| U-Boot environment | `0:APPSBLENV`, empty (erased) |
| Signature check | Enforced by the stock firmware upgrade and by recovery mode |

- The `MIBIB` lists `1:HLOS` as `0x320000` bytes, but a 4.7 MB FIT kernel at `0x1020000` boots.
  The exact amount U-Boot reads for the kernel is not known.
- **Do not modify `0:MIBIB`:** an edited MIBIB makes SBL1 stop with `Boot error ocuured!. Error code: 302a`.
- **Recovery mode:** hold reset while powering on until the LED flashes yellow, then open
  `http://192.168.0.1` (set a static IP in `192.168.0.0/24`). It only accepts TP-Link signed images.

---

## 4. Flash layout

TP-Link stores a text partition table in flash (`partition-table@0` at `0x230000`, `partition-table@1` at
`0xf90000`). The stock layout uses two firmware slots (A/B):

| Partition | Start | Size | Content |
|---|---|---|---|
| `SBL1` | `0x0000000` | `0x030000` | Qualcomm secondary bootloader |
| `boot-config_0` | `0x0030000` | `0x010000` | |
| `MIBIB` | `0x0040000` | `0x010000` | Qualcomm partition table. **Do not modify** |
| `boot-config_1` | `0x0050000` | `0x010000` | |
| `QSEE` | `0x0060000` | `0x060000` | TrustZone |
| `CDT` | `0x00c0000` | `0x010000` | Config data table |
| `DDRPARAMS` | `0x00d0000` | `0x010000` | |
| `uboot-env` | `0x00e0000` | `0x010000` | U-Boot environment |
| `fs-uboot@0` | `0x00f0000` | `0x080000` | U-Boot |
| `radio` | `0x0170000` | `0x010000` | Wi-Fi calibration (ART) |
| `default-mac` | `0x0180000` | `0x001000` | Base MAC address |
| `device-id` | `0x0182000` | `0x001000` | |
| `product-info` | `0x0183000` | `0x005000` | |
| `support-list` | `0x0190000` | `0x010000` | Supported `product_name:M4R,product_ver:3.0.0` IDs |
| `user-config` | `0x0200000` | `0x010000` | |
| `device-config` | `0x0210000` | `0x010000` | |
| `group-info` | `0x0220000` | `0x010000` | |
| `partition-table@0` | `0x0230000` | `0x002000` | TP-Link partition table |
| `os-image@0` | `0x0240000` | `0x320000` | Kernel, slot A |
| `file-system@0` | `0x0560000` | `0xa00000` | Rootfs, slot A |
| `soft-version@0` | `0x0f60000` | `0x010000` | |
| `profile@0` | `0x0f70000` | `0x010000` | |
| `default-config@0` | `0x0f80000` | `0x010000` | |
| `partition-table@1` | `0x0f90000` | `0x002000` | TP-Link partition table (copy) |
| `fs-uboot@1` | `0x0fa0000` | `0x080000` | U-Boot (backup) |
| `os-image@1` | `0x1020000` | `0x320000` | Kernel, slot B |
| `file-system@1` | `0x1340000` | `0xc40000` | Rootfs, slot B |
| `soft-version@1` | `0x1fc0000` | `0x010000` | |
| `profile@1` | `0x1fd0000` | `0x010000` | |
| `default-config@1` | `0x1fe0000` | `0x010000` | |
| `url-sig` | `0x1ff0000` | `0x010000` | |

- `0x0180000`–`0x0240000` (`default-mac` to `partition-table@0`) is the `OPAQUE` area of the Qualcomm
  partition table.
- Slot B (`os-image@1` + `file-system@1`) spans `0x1020000`–`0x1fc0000` (15.625 MB). The split between kernel
  and rootfs inside it can be changed; the TP-Link data after `0x1fc0000` must be kept.

### Qualcomm partition names

The same flash as seen through the MIBIB:

| Name | Start | Size |
|---|---|---|
| `0:SBL1` | `0x0000000` | `0x030000` |
| `0:BOOTCONFIG` | `0x0030000` | `0x010000` |
| `0:MIBIB` | `0x0040000` | `0x010000` |
| `0:BOOTCONFIG1` | `0x0050000` | `0x010000` |
| `0:QSEE` | `0x0060000` | `0x060000` |
| `0:CDT` | `0x00c0000` | `0x010000` |
| `0:DDRPARAMS` | `0x00d0000` | `0x010000` |
| `0:APPSBLENV` | `0x00e0000` | `0x010000` |
| `0:APPSBL` | `0x00f0000` | `0x080000` |
| `0:ART` | `0x0170000` | `0x010000` |
| `OPAQUE` | `0x0180000` | `0x0c0000` |
| `0:HLOS` | `0x0240000` | `0x320000` |
| `0:rootfs` | `0x0560000` | `0xa40000` |
| `0:APPSBL_1` | `0x0fa0000` | `0x080000` |
| `1:HLOS` | `0x1020000` | `0x320000` |
| `1:rootfs` | `0x1340000` | `0xcc0000` |

`0:rootfs` covers `file-system@0` up to `partition-table@1`. `1:rootfs` runs to the end of the flash and
therefore also covers the TP-Link data at `0x1fc0000`–`0x2000000`.

---

## 5. Differences from V1 / V2

| | V1 / V2 | V3 |
|---|---|---|
| SoC | QCA9563 (MIPS, 775 MHz) | IPQ4019 (ARM, 4 cores) |
| RAM | 128 MB | 256 MB |
| Flash | 16 MB | 32 MB |
| Ethernet | QCA8337N switch chip | IPQ4019 internal switch + QCA8072 PHY |
| Wi-Fi 5 GHz | QCA9886 | IPQ4019 internal |
| Bootloader | U-Boot 1.1.4 | U-Boot 2012.07 |
| Closest relative | Archer C6 V2 | Deco M5 v3 |

- **Never flash V1/V2 firmware on a V3**: it can brick the unit.
- The retail box may say "M4" while the unit label says "M4R". The plain Deco M4 is a different device.
- The V3 has no FCC ID.
