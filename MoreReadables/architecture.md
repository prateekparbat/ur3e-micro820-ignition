# Architecture

## Overview

Four layers, each with one job:

1. **Robot (UR3e)** executes motion only. It exposes a Modbus server and runs a pendant program that waits for a command register to change.
2. **PLC (Micro820)** owns the cycle logic. It is the Modbus client: it writes commands to the robot and polls robot status.
3. **Ignition Gateway** reads PLC variables as tags, shows them on a Perspective HMI, sends three operator commands back, and logs changes to a database.
4. **TimescaleDB** stores the latest values, a cycle log and time-series history.

## Communication paths

| Path | Protocol | Notes |
|---|---|---|
| PLC to UR3e | Modbus TCP, port 502, unit ID 1 | `MSG_MODBUS2` blocks in the PLC; 3000 ms timeouts |
| Sensors to PLC | 24 V digital inputs | DI4 cube at pick, DI5 cube at place (reed switches wired +24 V to the input) |
| Ignition to PLC | EtherNet/IP via the Allen-Bradley Micro800 driver | Device name `Micro820`, host 192.168.1.20; tags use `ns=1;s=[Micro820]<Variable>` |
| Ignition to database | JDBC (PostgreSQL), SSL required | Gateway connection `UR3eDB` |
| Tablet to Gateway | HTTP over USB (`adb reverse tcp:8088 tcp:8088`) | PLC link stays on the laptop Ethernet |

The PLC and UR3e talk over Modbus only. Physical I/O between them is limited to the two sensors.

## Modbus roles

The UR controller runs the Modbus server. The PLC is the client: it sends `MSG_MODBUS2` write and read messages to the robot.

## Cycle state machine (PLC)

| State | Meaning |
|---|---|
| 0 | Idle, waiting for a start condition |
| 1 | Cycle ID being written to the robot |
| 2 | Cycle running |
| 5 | Return home (command 32000 sent) |
| 9 | Fault latched; cleared by `PP_Cmd_FaultReset` or `PP_Cmd_SystemReset` |

The state variable is `PP_Sts_State`. See [plc-program.md](plc-program.md) for the transitions and fault codes, and [register-map.md](register-map.md) for the robot side.

## Data flow to the database

```mermaid
flowchart LR
    T["Tags [default]UR3e/*"] -->|"Gateway tag-change script<br/>UR3eToTimescale (Good quality only)"| H[("cell_history<br/>hypertable")]
    T --> C[("cell_current")]
    T --> L[("cycle_log")]
    H --> A[("cell_history_1min<br/>continuous aggregate")]
    A --> D["Tiger Data View dashboard"]
    L --> D
```

History is written by a custom Gateway tag-change script, not by the Ignition SQL Historian. The dashboard runs in Tiger Cloud's Data View, so it can be viewed without Ignition. Details in [database.md](database.md).

## Design decisions

- **Structured Text** for the PLC program, chosen over ladder because it is easier to read and maintain. An earlier 28-rung ladder plan was dropped.
- **Hand-written PLC and robot code** to understand the handshake end to end.
- **Perspective, not Vision**, because the tablet client cannot run the Java-based Vision client.
- **TimescaleDB on Tiger Cloud**, after a local TimescaleDB install on Windows proved impractical. Local PostgreSQL was kept separately.
- **Own tag-change script** for history instead of the Ignition SQL Historian; it filters to 15 named tags and writes only Good-quality values.
