# Modbus register map

## Addressing rule

The PLC address in the `MSG_MODBUS2` target configuration is **one higher than the UR register number**.

| UR register | PLC `TarCFG.Addr` |
|---|---|
| 128 | 129 |
| 130 | 131 |

The UR Modbus server accepts reads starting at register **128 or higher**. A read starting at 126 returns an error because 126 and 127 are not readable.

## Registers (UR numbering, range 128 to 255)

| Register | Name | Writer | Description |
|---|---|---|---|
| 128 | Command / cycle ID | PLC | Cycle ID for a new cycle (1 to 30000). `32000` means return home. |
| 129 | Ack | Robot | The robot copies the cycle ID here when it starts the cycle. Tag `PP_Rob_Ack`. |
| 130 | Robot state | Robot | 0 not ready, 1 ready, 2 busy. Tag `PP_Rob_State`. |
| 131 | Done | Robot | The robot copies the cycle ID here when the cycle finishes. Tag `PP_Rob_Done`. |
| 132 | At place | Robot | 0 at the start of a cycle; 1 just before the final move to the place point. Tag `PP_Rob_AtPlace`. |
| 133 | Heartbeat | Robot | Counter incremented by the robot every 0.5 s. Tag `PP_Rob_Heartbeat`. |

The PLC cycle ID wraps from 30000 back to 1, so it never reaches the 32000 return-home value.

## Handshake

1. The PLC polls registers 129 to 133 every 200 ms.
2. For a new cycle the PLC increments the cycle ID and writes it to register 128 (state 1, then state 2 when the write completes).
3. The robot sees a nonzero command that differs from the last one it handled and is below 32000, sets register 132 to 0, sets register 130 to 2 (busy), and writes the cycle ID to register 129.
4. When the PLC sees register 129 equal to the cycle ID within 3 s, the cycle proceeds. Otherwise it raises fault 2.
5. When the robot finishes it writes the cycle ID to register 131 and sets register 130 back to 1 (ready). The PLC sees Done equal to the cycle ID and returns to idle.
6. The heartbeat in register 133 must change at least every 2 s, or the PLC clears `PP_Sts_HbOk` (and raises fault 6 if a cycle is running).
7. After a start or a reset the PLC copies register 131 into the cycle ID (resync), so the next cycle ID continues from what the robot last finished.

To abort, the PLC writes 32000 to register 128. The robot goes home, sets `last` to 32000 instead of the cycle ID, and reports ready.

## PLC message configuration

| Message | Function | Target address | Count | Direction |
|---|---|---|---|---|
| Write (`MsgWrite`) | Cmd 6, write single register | 129 (UR 128) | 1 | PLC to robot |
| Read (`MsgRead`) | Cmd 3, read holding registers | 130 (UR 129) | 5 | Robot to PLC, lands in `RdBuf` (registers 129 to 133) |

Common settings: robot IP `192.168.1.30`, port `502`, unit ID `1`, Channel `4` for the write message, timeouts `3000` ms. The `NodeAddress` field carries the IP address.

Each message sends on a FALSE to TRUE change of its request bit (`ReadReq`, `WriteReq`); it does not send while the bit stays TRUE.

## Pendant rules that make the handshake work

- `write_port_register(132, 0)` must be the **first line inside the main If**, and also once at the top of the program. Without it, register 132 keeps its old value 1 and the PLC ignores the place sensor (DI5).
- `write_port_register(132, 1)` must be the **first line inside the If that guards the move to the place point**.
- The robot checks the command register **between program blocks**, not during a move. An abort takes effect at the next block boundary.

## Bench checks

With the robot reachable at 192.168.1.30:502:

- PLC write of 50 to `TarCFG.Addr = 129` was read back as 50 from UR register 128 on a PC.
- A PC read of function 3, start 128, count 4 returns registers 128 to 131.
- A PC write (function 6) to register 129 returns the echo and the new value then holds.
- Error code 210 on a message block means the target configuration values are all zero. Set the **Project Value**, not only the Initial Value (see [setup-and-run.md](setup-and-run.md)).
