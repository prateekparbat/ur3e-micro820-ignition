# Known issues and open items

## Robot

- **Abort opens the gripper.** On a fault-8 abort the robot returns home and opens the gripper, because Gripper Open and its Wait sit outside the If that guards the place-point move. Fix: move them inside that If, after the place move and its Wait. Also wrap the Done-reporting lines in If `read_port_register(128) != 32000`, with an Else that sets `global last = 32000` and writes `write_port_register(130, 1)`. See [robot-program.md](robot-program.md).
- **Abort latency.** The robot checks the command register between blocks, not during a move, so an abort waits for the current move to finish.

## PLC (`plc/src/Prog2.st`)

- **Obstruction cube counts as a part.** The part count increments when DI5 goes from on to off, so removing an obstruction cube from the place spot also counts.
- **Fault 8 needs a quiet scan.** The check requires that no read or write message is in flight. Detection is skipped on scans where a message is pending.
- **System reset does not command the robot.** It clears PLC state, fault, part count and auto mode, but sends nothing to the robot, so a cycle already running on the robot continues.
- **Stale comment.** The comment above the Done check reads "state 2 -> 3, count the part", but the code goes from state 2 to state 0 and counts the part at the place sensor.
- **Fault 5 seen in live use.** A Modbus read error (fault 5) appeared while the cell was being logged. The cause was not recorded.
- **Unused fault codes.** 4 and 7 are not raised by the program.

## Ignition

- **Designer trial.** Sessions last 30 minutes; relaunch and log in again.
- **`switch()` expressions.** Did not match values of 2 or more in this Gateway. All were replaced with nested `if()`.
- **System Reset needs two taps** on the HMI.
- **Operator role.** The three command buttons should be restricted to an Operator role.
- **Tablet.** `adb reverse` must be re-run after every unplug. Animation on the tablet may need angle tuning if the gripper misses the pads.
- **Device name.** The tag JSON assumes the Gateway device is named `Micro820`. Some Gateway notes used `Micro`; keep the device name and the tag paths identical.
- **Real-mode animation.** The PLC publishes no arm pose, so the animation relies on a view-side pose index.

## Database

- **PLC link down means no rows.** The logging script writes only Good-quality values.
- **Dashboard refresh.** The Tiger Data View dashboard does not update by itself; reload it.
- **Housekeeping.** Delete the unused empty library script `UR3eDBLogger`, set the project default datasource to `UR3eDB`, and rotate the database password.

## Safety

- The HMI is not a safety function. See [safety.md](safety.md).
