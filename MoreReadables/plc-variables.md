# PLC variables

All variables in `Prog2` are Global. Types for the Ignition-facing tags come from the tag export (`Int2` is a 16-bit INT); the rest are read from how `Prog2.st` uses them. Confirm declared types in CCW or in a fresh Export > Variables before relying on them.

## Operator commands (Ignition writes)

| Variable | Type | Purpose |
|---|---|---|
| `PP_Cmd_AutoEnable` | BOOL | Enable automatic cycling |
| `PP_Cmd_FaultReset` | BOOL | Clear a latched fault; the PLC clears it after use |
| `PP_Cmd_SystemReset` | BOOL | Reset state, fault, part count and auto mode; the PLC clears it after use |

## Status (PLC writes, Ignition reads)

| Variable | Type | Purpose |
|---|---|---|
| `PP_Sts_State` | INT | 0 idle, 1 writing, 2 running, 5 return home, 9 fault |
| `PP_Sts_FaultCode` | INT | See [plc-program.md](plc-program.md) |
| `PP_Sts_CycleId` | INT | Current cycle ID, 1 to 30000 |
| `PP_Sts_PartCount` | INT | Parts counted at the place spot |
| `PP_Sts_HbOk` | BOOL | Robot heartbeat is changing |
| `PP_Sts_Synced` | BOOL | Cycle ID has been resynchronised with the robot |
| `PP_Sts_SysReady` | BOOL | Heartbeat OK, synced, robot ready, no fault |
| `PP_Sts_PlaceBlocked` | BOOL | Pick filled, place still occupied, idle |

## Robot mirror (UR registers 129 to 133)

| Variable | Type | UR register |
|---|---|---|
| `PP_Rob_Ack` | INT | 129 |
| `PP_Rob_State` | INT | 130 |
| `PP_Rob_Done` | INT | 131 |
| `PP_Rob_AtPlace` | INT | 132 |
| `PP_Rob_Heartbeat` | INT | 133 |

## Inputs

| Variable | Type | Source |
|---|---|---|
| `PP_In_PartSensor` | BOOL | Copy of `_IO_EM_DI_04` (cube at pick) |
| `PP_In_PlaceSensor` | BOOL | Copy of `_IO_EM_DI_05` (cube at place) |

## Internal

| Variable | Type | Purpose |
|---|---|---|
| `ReadReq`, `WriteReq` | BOOL | Trigger for `MsgRead` and `MsgWrite` |
| `ReadSent`, `WriteSent` | BOOL | Previous-scan copy of the request |
| `CancelReq` | BOOL | Cancel input, held FALSE |
| `StartReq`, `RobotReady` | BOOL | Start and readiness conditions |
| `HbChanged`, `HbSeen` | BOOL | Heartbeat watchdog |
| `LastHb` | INT | Previous heartbeat value |
| `PlacePrev` | BOOL | Previous place-sensor value for the part counter |
| `TmrPoll`, `TmrHb`, `TmrAck`, `TmrDone` | TON | 200 ms poll, 2 s heartbeat, 3 s ack, 120 s done |
| `MsgWrite`, `MsgRead` | `MSG_MODBUS2` | Modbus write (UR register 128) and read (registers 129 to 133) |
| `WrLocCFG`, `WrTarCFG` | Modbus config structures | Local and target configuration for the write |
| `RdLocCFGR`, `RdTarCFGR` | Modbus config structures | Local and target configuration for the read |
| `WrBuf`, `RdBuf` | WORD arrays | Message buffers (`WrBuf[1]` holds the cycle ID; `RdBuf[1..5]` hold registers 129 to 133) |
| `WrErrID`, `RdErrId` | UINT | Last nonzero error ID from each message |

Message configuration values (target address, IP, port, unit ID, timeouts) are listed in [register-map.md](register-map.md).
