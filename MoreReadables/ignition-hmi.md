# Ignition: tags and Perspective HMI

Ignition 8.3 Gateway on a Windows laptop (`http://localhost:8088`), project `UR3eCell`. The Designer runs in trial mode, so a session lasts 30 minutes; relaunch and log in again.

## Device connection

Gateway > Config > Connections > Devices > Create Device Connection > **Allen-Bradley Micro800 Driver** (EtherNet/IP, supports the Micro820 and browsing global variables).

| Setting | Value |
|---|---|
| Device name | `Micro820` |
| Hostname | `192.168.1.20` |

The device name must match the name in the tag item paths (`ns=1;s=[Micro820]<VariableName>`). If you name the device differently, edit the paths in the tag JSON before importing. Some later Gateway notes refer to the device as `Micro`; if your Gateway uses that name, the tag paths must say `[Micro]` instead.

## Tags

`ignition/tags/UR3e_Cell_tags.json` holds 18 OPC tags in folder `[default]UR3e` (OPC server `Ignition OPC UA Server`, item paths `ns=1;s=[Micro820]<Variable>`). Import via Tag Browser > options menu > Import Tags. Three are writable operator commands; the other 15 are read-only.

| Writable commands | Purpose |
|---|---|
| `PP_Cmd_AutoEnable` | Enables automatic cycling |
| `PP_Cmd_FaultReset` | Clears a latched fault. The HMI pulses it true for 0.5 s, then false; the PLC also clears it after use. |
| `PP_Cmd_SystemReset` | Resets state, fault, part count and auto mode. The HMI pulses it for 0.5 s; it needs two taps. |

Limit writes to an Operator role.

Read-only tags: `PP_Sts_State`, `PP_Sts_FaultCode`, `PP_Sts_CycleId`, `PP_Sts_PartCount`, `PP_Sts_HbOk`, `PP_Sts_Synced`, `PP_Sts_SysReady`, `PP_Sts_PlaceBlocked`, `PP_Rob_Ack`, `PP_Rob_State`, `PP_Rob_Done`, `PP_Rob_AtPlace`, `PP_Rob_Heartbeat`, `PP_In_PartSensor`, `PP_In_PlaceSensor`.

The 15 tags logged to the database are all of the above except `PP_Rob_Ack`, `PP_Cmd_FaultReset` and `PP_Cmd_SystemReset`.

## State and fault codes

| State | Meaning |
|---|---|
| 0 | Idle |
| 1 | Writing the cycle ID to the robot |
| 2 | Cycle running |
| 5 | Return home |
| 9 | Fault latched |

| Fault | Meaning |
|---|---|
| 1 | Modbus write error |
| 2 | Robot did not acknowledge the cycle within 3 s |
| 3 | Robot did not finish within 120 s |
| 5 | Modbus read error |
| 6 | Heartbeat lost during a cycle |
| 8 | Cube at the place spot during a cycle |

## Perspective view `UR3eCell`

- Size 1480 x 925. View parameter `src` selects the tag folder; indirect tag bindings use `[default]{src}/<Tag>`. Set `src` to `UR3e` for the real PLC tags.
- Overview of state, fault text, part count, robot status and heartbeat, the pick and place sensors, and the three command buttons.
- Animated arm: a four-link chain (shoulder, elbow, wrist, gripper with two fingers and a carried cube). The four links are the four segments of the UR3e arm. Links are nested coordinate containers pivoting at their bottom, with a CSS rotate and a 0.9 s transition. All angles come from a pose index `custom.pose` (0 to 9) through nested `if()` expressions.
- Pose sequence: 0 home, 1 hover above pick, 2 lower at pick (fingers open), 3 grip, 4 lift, 5 carry, 6 hover above place, 7 lower at place, 8 release, 9 retract.
- The PLC does not publish an arm pose. The animation pose is a view-side value.

## Tablet access

The Vision client cannot run on the Galaxy Tab S9 Ultra, so the HMI is Perspective.

1. Enable USB debugging on the tablet. USB mode must be "Connected device / Transferring files". Samsung Auto Blocker can block the connection.
2. On the laptop, `adb devices` must show `device`, then run `adb reverse tcp:8088 tcp:8088`. Re-run it after every unplug.
3. In the Ignition Perspective app use Gateway `http://localhost:8088` and project `UR3eCell`. In Chrome open `http://localhost:8088/data/perspective/client/UR3eCell`.

Wi-Fi alternative: use `http://<laptop Wi-Fi IPv4>:8088` and add an inbound firewall rule for TCP 8088 on the Private profile.

## Designer notes

- `switch()` expressions did not match values of 2 or more in this Gateway (the arm stayed straight and labels showed UNKNOWN). Use nested `if()` instead.
- Ignition expressions use `!=`, not `<>`.
- Paste a view as JSON with Shift + right-click on the view in the Project Browser (Perspective > Views). Component-level paste from text does not work.
- A "Confirm Concurrent Edit" dialog caused by a stale lock is bypassed with Open.

## Files

