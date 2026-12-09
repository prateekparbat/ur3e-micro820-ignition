# UR3e + Micro820 Pick-and-Place Cell with Ignition SCADA and TimescaleDB

Course project, ASU MFG 598 (Industrial IoT). Author: Pratik Parbat.

## Project summary

**Objective.** Build a complete industrial-IoT stack around a small robot pick-and-place cell, from the field devices up to a cloud database, using standard industrial protocols.

**Problem solved.** Without a supervisory layer, a PLC-driven robot cell gives the operator no live view and leaves no record of what it did. Here the Micro820 PLC drives the UR3e over Modbus TCP with a handshake of cycle IDs, acknowledgements and a heartbeat, so a stalled or disconnected robot raises a fault instead of hanging silently. Ignition reads the PLC and shows state, part count and faults on a Perspective HMI (laptop and tablet), where an operator can enable the cell and reset faults. Every tag change and every cycle is logged to TimescaleDB on Tiger Cloud, which feeds a cloud dashboard of cycles per hour, current status and last fault.

**Result.** A working cell with documented registers, PLC code, tags and database schema that can be rebuilt from this repository.

> **Safety:** this is a teaching cell. The HMI is not a safety function. The robot e-stop stays hardwired. Test at 10% pendant speed with a hand on the e-stop. See [docs/safety.md](docs/safety.md).

## System overview

```mermaid
flowchart LR
    subgraph Cell
        UR["UR3e + Robotiq gripper<br/>Modbus server 192.168.1.30:502"]
        S["Reed sensors<br/>DI4 pick / DI5 place"]
    end
    PLC["Micro820 PLC<br/>192.168.1.20<br/>Structured Text"]
    GW["Ignition 8.3 Gateway<br/>Micro800 driver + Perspective"]
    DB[("TimescaleDB<br/>Tiger Cloud")]
    TAB["Tablet HMI<br/>(adb reverse, port 8088)"]

    PLC -- "Modbus TCP (PLC is client)" --> UR
    S -- "24 V digital inputs" --> PLC
    GW -- "EtherNet/IP (Micro800 driver)" --> PLC
    GW -- "JDBC, SSL" --> DB
    TAB -- "HTTP" --> GW
```

| Layer | Component | Role |
|---|---|---|
| Field | UR3e, Robotiq gripper (URCap), two magnetic reed switches | Pick/place motion; cube presence at pick (DI4) and place (DI5) |
| Control | Micro820 (2080-LC20-20QBB), CCW v23, Structured Text | Cycle state machine, Modbus handshake, part count, fault handling |
| Supervisory | Ignition 8.3 Gateway, Perspective | Tags, HMI, operator commands, history logging |
| Data | TimescaleDB on Tiger Cloud | Current values, cycle log, time-series history with compression and retention |

### How a cycle works

1. The operator sets `PP_Cmd_AutoEnable` from the HMI.
2. When a cube is at the pick spot (DI4), the place spot is empty (DI5) and no read request is pending, the PLC starts a cycle by writing a new cycle ID to UR register 128.
3. The UR program polls register 128, runs the pick/place moves and reports status through registers 129 to 133.
4. The PLC polls those registers with a second Modbus message. When the robot reports done, the PLC returns to idle. The part count goes up when the place sensor (DI5) goes from on to off.
5. A cube found at the place spot during a cycle raises fault 8. The PLC sends 32000 ("return home") and latches state 9 until `PP_Cmd_FaultReset`.

Details: [architecture](docs/architecture.md), [register map](docs/register-map.md), [PLC program](docs/plc-program.md), [PLC variables](docs/plc-variables.md), [robot program](docs/robot-program.md), [Ignition HMI](docs/ignition-hmi.md), [database](docs/database.md).

## Repository layout

```
.
├── CCWProjectFile/FinalCodeURcell/   CCW project (Micro820 controller, Structured Text)
├── URcell.ccwarc                     CCW archive of the same project
├── UR3eCellExport.zip                CCW "Export project" output
├── plc/src/Prog2.st                  Readable copy of the PLC program
├── ignition/tags/                    Ignition tag JSON (18 tags)
├── TimescaleDBDocs/                  Schema, sample data, dashboard screenshots
├── docs/                             Architecture, register map, setup, known issues, safety
└── UR3e_Modbus_IIoT_ASU (1).pptx     Project presentation
```

## How to run

Short version of [docs/setup-and-run.md](docs/setup-and-run.md), which has the detail and the acceptance test.

**You need:** UR3e with Robotiq gripper, Micro820 (2080-LC20-20QBB), two reed switches, an Ethernet switch, a PC with CCW v23 and Ignition 8.3, and a TimescaleDB service (Tiger Cloud works).

1. **Network.** Put the PC, the Micro820 (`192.168.1.20`) and the UR3e (`192.168.1.30`) on one `192.168.1.x` subnet.
2. **Wiring.** Pick-spot reed switch to PLC input DI4, place-spot reed switch to DI5. Keep the robot e-stop hardwired.
3. **UR3e.** Enable the Modbus server (port 502), install the Robotiq URCap, create the pick-and-place program described in [docs/robot-program.md](docs/robot-program.md) and teach the waypoints at 10% speed.
4. **PLC.** Open `CCWProjectFile/FinalCodeURcell/FinalCodeURcell.ccwsln` in CCW v23 (or restore `URcell.ccwarc`). The program is also in [`plc/src/Prog2.st`](plc/src/Prog2.st). Check the Project Values for the Modbus messages (write target 129, read target 130, IP `192.168.1.30`, port 502, unit ID 1), build, download with Project Values and choose Remote Run.
5. **Database.** In your TimescaleDB service run [`TimescaleDBDocs/schema.sql`](TimescaleDBDocs/schema.sql).
6. **Ignition.** Add the *Allen-Bradley Micro800* device named `Micro820` at `192.168.1.20`, import [`ignition/tags/UR3e_Cell_tags.json`](ignition/tags/UR3e_Cell_tags.json) through the Tag Browser, and add a PostgreSQL connection named `UR3eDB` (`sslmode=require`) with your own credentials. [docs/ignition-hmi.md](docs/ignition-hmi.md) and [docs/database.md](docs/database.md) describe the `UR3eCell` HMI view and the `UR3eToTimescale` Gateway script.
7. **Run it.** Put a cube on the pick spot with the place spot empty, open the HMI and set `PP_Cmd_AutoEnable`.

## Expected output

One cycle: the state goes 0 (idle) to 2 (running) and back to 0, the robot moves the cube from the pick spot to the place spot, and the part count goes up when the cube is lifted off the place spot. A cube put on the place spot during a cycle raises fault 8, the robot returns home and state 9 latches until `PP_Cmd_FaultReset`.

Each cycle adds a row to `cycle_log`; each logged tag change adds a row to `cell_history`. The Tiger Cloud dashboard built on these tables:

![Dashboard, top](TimescaleDBDocs/dashboard_top.jpg)
![Dashboard, bottom](TimescaleDBDocs/dashboard_bottom.jpg)

### Sample data

Real data logged from the cell on 2026-12-02 (UTC), in [`TimescaleDBDocs/`](TimescaleDBDocs/):

| File | Content |
|---|---|
| `cycle_log.csv` | 4 completed cycles, parts 0 to 4 |
| `cell_history_through_2026-12-02.csv` | 81 tag-change rows, 22:53 to 23:19 |
| `cell_current.csv` | Last snapshot of the 13 current tags |

To load them into your own database, run `schema.sql` and then `\copy cycle_log FROM 'cycle_log.csv' CSV HEADER` (same for the other two tables).

## Bill of materials and software

| Item | Version / model |
|---|---|
| Robot | Universal Robots UR3e, Robotiq gripper via URCap |
| PLC | Allen-Bradley Micro820, catalog 2080-LC20-20QBB |
| PLC software | Connected Components Workbench (CCW) v23 |
| SCADA | Inductive Automation Ignition 8.3.x, Perspective |
| Database | TimescaleDB (Tiger Cloud, PostgreSQL JDBC) |
| Tablet | Samsung Galaxy Tab S9 Ultra, Ignition Perspective app or Chrome |

## Status and known issues

The cell runs the full pick-and-place cycle with part counting, fault 8 detection and abort-to-home. Live cycles are logged to Tiger Cloud. Not yet in this repository: the Ignition `UR3eCell` project export and the UR3e pendant program. See [docs/known-issues.md](docs/known-issues.md) for open items.

## License

MIT, see [LICENSE](LICENSE).
