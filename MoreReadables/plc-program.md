# PLC program (Micro820, CCW v23)

Source: [`plc/src/Prog2.st`](../plc/src/Prog2.st), the Structured Text of program `Prog2` (CCW project `test3_readwrie block`, file `Prog2.stf`). It runs every scan, and every variable it uses is a Global. Only this program should run in the cyclic task; `Prog1` is an older program that still references removed variable names.

Variable list: [plc-variables.md](plc-variables.md). Register meanings: [register-map.md](register-map.md).

## Scan structure

| Section | What it does |
|---|---|
| Input copy | `PP_In_PartSensor := _IO_EM_DI_04` and `PP_In_PlaceSensor := _IO_EM_DI_05`, so Ignition sees plain BOOLs |
| A. Read loop | A 200 ms timer (`TmrPoll`) raises `ReadReq`. When `MsgRead` completes, registers 129 to 133 land in `PP_Rob_Ack`, `PP_Rob_State`, `PP_Rob_Done`, `PP_Rob_AtPlace`, `PP_Rob_Heartbeat`. A read error sets fault 5 and state 9. |
| B. Heartbeat watchdog | `HbChanged` is true when the heartbeat differs from `LastHb`. `PP_Sts_HbOk` is true once a change has been seen (`HbSeen`) and false after 2 s with no change (`TmrHb`). |
| C. Resync | After start or a reset, when `PP_Sts_HbOk` is true and `PP_Sts_Synced` is false, the PLC copies `PP_Rob_Done` into `PP_Sts_CycleId` so the cycle counter continues from what the robot last finished. |
| D. Start conditions | `StartReq`, `PP_Sts_PlaceBlocked`, `RobotReady`, `PP_Sts_SysReady` (below) |
| E. Sequence | State transitions 0, 1, 2, 5, 9 (below) |
| F. Timeouts | Ack timeout, done timeout, heartbeat lost |
| G, G2. Resets | Fault reset and system reset |
| H. Message blocks | `MsgWrite` and `MsgRead` are called every scan at the end of the program |

## Start conditions

```
StartReq    := PP_Cmd_AutoEnable AND PP_In_PartSensor AND NOT PP_In_PlaceSensor AND NOT ReadReq;
RobotReady  := (PP_Rob_State = 1) AND (PP_Sts_FaultCode = 0);
PP_Sts_SysReady := PP_Sts_HbOk AND PP_Sts_Synced AND RobotReady;
PP_Sts_PlaceBlocked := PP_Cmd_AutoEnable AND PP_In_PartSensor AND PP_In_PlaceSensor AND PP_Sts_State = 0;
```

A cycle starts only when auto mode is on, a cube is at the pick spot, the place spot is empty, the robot is ready and the heartbeat is healthy. There is no timeout while waiting for a part. `PP_Sts_PlaceBlocked` is a non-latching flag that shows when the pick spot is filled but the place spot is still occupied.

## State machine (`PP_Sts_State`)

| State | Meaning | Leaves when |
|---|---|---|
| 0 | Idle | `StartReq` and `PP_Sts_SysReady`: the cycle ID increments (wrapping from 30000 to 1), `WriteReq` is set, state goes to 1 |
| 1 | Writing the cycle ID | `MsgWrite` completes: state 2. Write error: fault 1, state 9 |
| 2 | Cycle running | Robot Done equals the cycle ID: state 0. Fault 8 abort: state 5. A timeout or lost heartbeat: state 9 |
| 5 | Return home | The PLC writes `16#7D00` (32000) to register 128; when the message finishes or errors: state 9 |
| 9 | Fault latched | `PP_Cmd_FaultReset` or `PP_Cmd_SystemReset`: state 0 |

## Fault codes (`PP_Sts_FaultCode`)

| Code | Cause |
|---|---|
| 1 | Modbus write error while sending the cycle ID |
| 2 | No Ack: 3 s after the cycle started, `PP_Rob_Ack` still differs from the cycle ID |
| 3 | Done timeout: 120 s in state 2 without a Done |
| 5 | Modbus read error while polling the robot |
| 6 | Heartbeat lost during a cycle (`PP_Sts_HbOk` false) |
| 8 | A cube appeared on the place spot while the robot was still on its way (see below) |

Codes 4 and 7 are not used in the program.

## Fault 8: cube at the place spot during a cycle

Condition: state 2, place sensor (DI5) on, `PP_Rob_AtPlace` = 0, and no read or write message in flight.

The PLC sets fault code 8, enters state 5, sends 32000 to register 128 and then latches state 9. The robot goes home and stops. Clear with `PP_Cmd_FaultReset`. Because the condition requires `PP_Rob_AtPlace` = 0, a cube arriving while the robot reports it is at the place point (register 132 = 1) is not a fault.

## Part counting

`PP_Sts_PartCount` increments when DI5 goes from on to off (`PlacePrev` holds the previous value). Removing a cube from the place spot is what counts a part, so removing an obstruction cube also counts. System reset clears the count.

## Resets

- **Fault reset** (state 9 only): clears the fault code, returns to state 0, clears `PP_Sts_Synced` (forcing a resync), clears both requests and clears `PP_Cmd_FaultReset`.
- **System reset** (any state): clears auto enable, the part count, the fault code and the state, forces a resync, clears both requests and clears `PP_Cmd_SystemReset`. It does not send a command to the robot.

## Message handling

`MsgWrite` and `MsgRead` are `MSG_MODBUS2` blocks called with positional arguments (trigger, cancel, local configuration, target configuration, buffer). `ReadSent` and `WriteSent` hold the previous scan's request, so a completion is accepted only from the scan after the block saw its trigger. `WrErrID` and `RdErrId` keep the last nonzero error ID. `CancelReq` is set to FALSE each scan and never used to cancel a message.

## Download procedure

1. Edit only while **Disconnected**.
2. Build.
3. Download with **Project Values**.
4. Choose **Yes** for Remote Run.
5. Re-tick `PP_Cmd_AutoEnable`.

## Project Value pitfall

CCW downloads the **Project Value** column, not the Initial Value. After any copy, rename or paste of structure variables (message configuration), re-export the variables and check that the Project Values match the Initial Values. A copy to Global once left these wrong:

- `WrTarCFG` and `RdTarCFGR` all zero (Addr, IP, port, unit ID, timeouts)
- `RdLocCFGR` with Cmd 6 and ElementCnt 1 instead of 3 and 5
- `WrErrID` and `RdErrId` at 210

Error 210 comes from an all-zero target configuration.

Export format: Export > Variables, opened in Excel. Twelve columns: Name, Comment, Data Type, Alias, Attribute, Dimension, String Size, Initial Value, Direction, Retained, Project Value, Version=2. Structure fields are separate rows such as `WrTarCFG.Addr` and `WrTarCFG.NodeAddress[0]`.

## Files

