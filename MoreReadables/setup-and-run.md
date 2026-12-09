# Setup and run

## 1. Network

| Device | Address |
|---|---|
| Micro820 | 192.168.1.20 |
| UR3e (Modbus server, port 502) | 192.168.1.30 |
| Laptop (Ignition Gateway) | 192.168.1.x on the same subnet, wired Ethernet to the switch |

Connect all three through the Ethernet switch. The tablet reaches the Gateway over USB (see [ignition-hmi.md](ignition-hmi.md)), so the PLC link stays on the laptop Ethernet.

## 2. Wiring

- Reed switch at the pick spot: +24 V to PLC input DI4 (`_IO_EM_DI_04`).
- Reed switch at the place spot: +24 V to PLC input DI5.
- Robot e-stop is hardwired and independent of the PLC and HMI.

## 3. UR3e

1. Enable the Modbus server (port 502). Registers 128 to 255 are the general-purpose range used here. Reads must start at 128 or higher.
2. Install the Robotiq URCap and confirm open and close by position.
3. Load the pick-and-place program and teach the waypoints. Set speed to 10% for the first runs.
4. Check that register 132 is written first inside the main If and the place-point If (see [register-map.md](register-map.md)).

Optional bench check from a PC: a Modbus read of function 3, start 128, count 4 should answer. A write of function 6 to register 129 echoes the value.

## 4. PLC (CCW v23)

1. Open the project (`CCWProjectFile/FinalCodeURcell/FinalCodeURcell.ccwsln`, or restore `URcell.ccwarc`) and make sure program `Prog2` holds the code in `plc/src/Prog2.st` (paste it into a Structured Text program and run only that program in the cyclic task).
2. Check the **Project Value** column for the message configuration variables. Target address 129 (write) and 130 (read), IP 192.168.1.30, port 502, unit ID 1, timeouts 3000 ms. `NodeAddress` is the IP. See [plc-program.md](plc-program.md) and [plc-variables.md](plc-variables.md).
3. While **Disconnected**, edit if needed, then Build.
4. Download with **Project Values**, choose **Yes** for Remote Run.
5. Re-tick `PP_Cmd_AutoEnable`.

Bring-up order that worked: write path first (robot register 128 shows the value), then the read path (the read buffer shows the robot values), then the cycle logic, then Ignition.

## 5. Ignition

1. Install Ignition 8.3 (the Gateway ran as 8.3.10 in the final build). The Designer trial lasts 30 minutes per session.
2. Gateway > Config > Devices: add **Allen-Bradley Micro800 Driver**, name `Micro820`, host 192.168.1.20.
3. Import `ignition/tags/UR3e_Cell_tags.json` through the Tag Browser.
4. Open or import the `UR3eCell` Perspective project (not yet in this repository) and check the `UR3eCell` view with `src = UR3e`.
5. Confirm the tags read Good quality.

## 6. Database

1. Create a TimescaleDB service (Tiger Cloud or a self-hosted instance).
2. Run `TimescaleDBDocs/schema.sql`.
3. Gateway > Config > Databases > Connections: add a PostgreSQL connection named `UR3eDB` with `sslmode=require`.
4. Create the Gateway Tag Change script `UR3eToTimescale` (path `[default]UR3e/*`, trigger Value only).
5. Check that rows appear in `cell_current` and `cell_history` once the tags are Good.
6. Build the Data View dashboard in the Tiger console from SQL over `cycle_log`, `cell_history` and `cell_history_1min` (cycles per hour, current status, last fault).

## 7. Acceptance test

1. Place a cube at the pick spot. Place spot empty. Tick `PP_Cmd_AutoEnable`. The robot should run one cycle, the state should return to 0, and the part count should increase when the cube is removed from the place spot (DI5 on to off).
2. During a cycle, put a cube on the place spot by hand. Expect fault 8, the robot returns home, state 9 latches. Clear with `PP_Cmd_FaultReset`.
3. Confirm the HMI values match the PLC and, if the database is up, that the change rows are logged.
