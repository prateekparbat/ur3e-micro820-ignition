# Robot program (UR3e, PolyScope)

The program was typed on the pendant, so it lives on the robot rather than in a file here. This page records its structure and the rules the PLC depends on. Save the program from the pendant to a USB stick and add it under `robot/`.

## Setup

- Robot IP `192.168.1.30`, Modbus server on port `502`.
- Gripper: Robotiq, installed as a URCap; open and close are by gripper position.
- Pick and place points: Home1, AbovePick, PickPoint, AbovePlace, PlacePoint. The points were first taught with `MoveJ`; a switch to `MoveL` with the same points was planned on 2026-11-26. Check which the final program uses.
- Run tests at **10% speed** with a hand on the e-stop. Photos from commissioning show 50%, which is too fast for first tests.

## Program structure (as of 2026-11-25)

This is the **intended** tree, reconstructed from pendant photos during commissioning plus the planned edits. Two of those edits were still open on 2026-11-25: moving Gripper Open and its Wait inside the place-point If, and wrapping the Done reporting in the If/Else shown at the end. See Abort handling below. The lines above `Home1` were not visible in the photos and are assumed. Verify against the robot.

```
Robot Program
    Script: global hb = 0
    Script: global last = read_port_register(128)
    Script: global seq = 0
    Script: write_port_register(132, 0)
    Script: write_port_register(130, 1)
    Loop (always)
        Script: global seq = read_port_register(128)
        If  seq != 0 and seq != last and seq < 32000
            Script: write_port_register(132, 0)
            Script: write_port_register(130, 2)
            Script: write_port_register(129, seq)
            MoveJ Home1
            If read_port_register(128) != 32000
                MoveJ AbovePick, Wait 1.0
            If read_port_register(128) != 32000
                MoveJ PickPoint, Wait 1.0
            Gripper close (55%), Wait 1.0
            If read_port_register(128) != 32000
                MoveJ AbovePick, Wait 1.0
            MoveJ Home1
            If read_port_register(128) != 32000
                MoveJ AbovePlace, Wait 1.0
            If read_port_register(128) != 32000
                Script: write_port_register(132, 1)
                MoveJ PlacePoint, Wait 1.0
                Gripper open, Wait 1.0
            If read_port_register(128) != 32000
                MoveJ AbovePlace, Wait 1.0
            MoveJ Home1
            If read_port_register(128) != 32000
                Wait 1.0
                Script: write_port_register(131, seq)
                Script: write_port_register(130, 1)
                Script: global last = seq
            Else
                Script: global last = 32000
                Script: write_port_register(130, 1)
        Wait 0.5
    Thread_1
        Loop (always)
            Script: global hb = hb + 1
            Script: write_port_register(133, hb)
            Wait 0.5
```

## Rules the PLC depends on

1. `write_port_register(132, 0)` is the first line inside the main If, and also appears once at the top of the program. Without it, register 132 keeps its old value 1 and the PLC ignores the place sensor.
2. `write_port_register(132, 1)` is the first line inside the If that guards the move to the place point.
3. The robot checks for the abort command only between blocks, not during a move.
4. A command is handled only when it is nonzero, differs from the last one handled and is below 32000.
5. The heartbeat thread runs in parallel and writes register 133 every 0.5 s.

## Abort handling (command 32000)

On `32000` the guarded blocks are skipped. The robot goes home (the unguarded `Home1` moves still run), sets `last` to 32000 and reports ready.

**Known issue:** on the robot as tested, an abort sent the robot home and **opened the gripper**, because Gripper Open and its Wait were outside the If that guards the place point. The structure above shows the fix: move them inside that If, after `PlacePoint` and its Wait. The Done lines (`write_port_register(131, seq)` and the ready write) likewise belong inside an If `read_port_register(128) != 32000` with the Else shown. See [known-issues.md](known-issues.md).

## Files

