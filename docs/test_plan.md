# Integrated tests

Each completed March sweep issues ten memory operations per word. A successful boot uses 20 spare operations, 2540 raw operations and 2540 verification operations. These counts exclude control and compare cycles.

| Mode | Physical fault | Expected |
| --- | --- | --- |
| 0 | None | Ready, empty map |
| 1 | Word 5, bit 0 stuck low | 5 maps to 254 |
| 2 | Also word 70, bit 1 stuck high | 70 maps to 254 and 5 to 255 |
| 3 | Also word 140, bit 2 stuck low | Overflow, host blocked, 2560 operations |
| 4 | Word 5 stuck low and spare 254 bit 3 stuck high | Skip 254 and remap 5 to 255 |
| 5 | Word 9 bit 0 stuck low during verification only | Verification failure, host blocked |

A stuck-high bit fails the first zero read before a stuck-low bit fails the ones read. Allocation follows discovery order. The last clean run checks restart. Five usable runs each write and read 254 locations and check both reserved addresses. The test also checks bank enables and retained data after 55 idle clocks. These cases do not establish exhaustive fault coverage or power savings.
