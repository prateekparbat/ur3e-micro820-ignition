# Safety

This is a bench-scale teaching cell, not a certified safety system.

- The HMI and the Ignition commands are **not** safety functions. Nothing on the HMI replaces the robot's emergency stop.
- The e-stop is hardwired and independent of the PLC, Ignition and the network.
- Run all first tests at **10%** pendant speed with a hand on the e-stop.
- Keep hands out of the work area while `PP_Cmd_AutoEnable` is on.
- Restrict the command buttons (auto enable, fault reset, system reset) to an Operator role.
- A fault latches (state 9) and the robot returns home; it must be cleared deliberately with `PP_Cmd_FaultReset`.
- The robot checks for an abort only between program blocks, so a move in progress completes first.
- Do not reuse these programs on another cell without a risk assessment.
