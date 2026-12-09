PROGRAM Prog2
(* ============================================================ *)
(*  Pick and place - Micro820 commanding a UR3e over Modbus TCP *)
(*  One ST program, runs every scan, rungs of the ladder plan   *)
(*  in the same order. All variables are Global.                *)
(* ============================================================ *)

(* ---- Input copy: Ignition sees PP_In_PartSensor ---- *)
PP_In_PartSensor := _IO_EM_DI_04;
PP_In_PlaceSensor := _IO_EM_DI_05;

(* ---- A. Read loop: poll the robot every 200 ms ---- *)
TmrPoll(NOT TmrPoll.Q, T#200ms);

IF TmrPoll.Q AND NOT ReadReq AND NOT WriteReq THEN
    ReadReq := TRUE;
END_IF;

(* ReadSent is TRUE only from the scan after the block saw the trigger *)
IF ReadReq AND ReadSent AND MsgRead.Q THEN
    ReadReq := FALSE;
    PP_Rob_Ack       := ANY_TO_INT(RdBuf[1]);
    PP_Rob_State     := ANY_TO_INT(RdBuf[2]);
    PP_Rob_Done      := ANY_TO_INT(RdBuf[3]);
    PP_Rob_AtPlace    := ANY_TO_INT(RdBuf[4]);
    PP_Rob_Heartbeat := ANY_TO_INT(RdBuf[5]);
ELSIF ReadReq AND ReadSent AND MsgRead.Error THEN
    ReadReq := FALSE;
    PP_Sts_FaultCode := 5;
    PP_Sts_State := 9;
END_IF;

(* ---- B. Heartbeat watchdog ---- *)
HbChanged := (PP_Rob_Heartbeat <> LastHb);
IF HbChanged THEN
    LastHb := PP_Rob_Heartbeat;
    HbSeen := TRUE;
END_IF;
TmrHb(NOT HbChanged, T#2s);
PP_Sts_HbOk := HbSeen AND NOT TmrHb.Q;

(* ---- C. Resync the cycle counter once after start or fault reset ---- *)
IF NOT PP_Sts_Synced AND PP_Sts_HbOk THEN
    PP_Sts_CycleId := PP_Rob_Done;
    PP_Sts_Synced := TRUE;
END_IF;

(* ---- D. Part sensor and start conditions ---- *)
StartReq := PP_Cmd_AutoEnable AND PP_In_PartSensor AND NOT PP_In_PlaceSensor AND NOT ReadReq;
PP_Sts_PlaceBlocked := PP_Cmd_AutoEnable AND PP_In_PartSensor AND PP_In_PlaceSensor AND PP_Sts_State = 0;
RobotReady := (PP_Rob_State = 1) AND (PP_Sts_FaultCode = 0);
PP_Sts_SysReady := PP_Sts_HbOk AND PP_Sts_Synced AND RobotReady;

(* ---- E. Sequence ---- *)

(* state 0 -> 1: new cycle ID, request the write *)
IF PP_Sts_State = 0 AND StartReq AND PP_Sts_SysReady THEN
    IF PP_Sts_CycleId >= 30000 THEN
        PP_Sts_CycleId := 1;
    ELSE
        PP_Sts_CycleId := PP_Sts_CycleId + 1;
    END_IF;
    PP_Sts_State := 1;
    WriteReq := TRUE;
    
END_IF;

(* state 1: buffer holds the cycle ID, wait for the write result *)
IF PP_Sts_State = 1 THEN
    WrBuf[1] := ANY_TO_WORD(PP_Sts_CycleId);
    IF WriteReq AND WriteSent AND MsgWrite.Q THEN
        WriteReq := FALSE;
        PP_Sts_State := 2;
    ELSIF WriteReq AND WriteSent AND MsgWrite.Error THEN
        WriteReq := FALSE;
        PP_Sts_FaultCode := 1;
        PP_Sts_State := 9;
    END_IF;
END_IF;
(* abort: something is on the place spot while the robot is still on its way *)
IF PP_Sts_State = 2 AND PP_In_PlaceSensor AND PP_Rob_AtPlace = 0 AND NOT ReadReq AND NOT WriteReq THEN
PP_Sts_FaultCode := 8;
PP_Sts_State := 5;
WriteReq := TRUE;
END_IF;

(* state 5: send the return-home command (32000), then latch the fault *)
IF PP_Sts_State = 5 THEN
WrBuf[1] := 16#7D00;
IF WriteReq AND WriteSent AND MsgWrite.Q THEN
WriteReq := FALSE;
PP_Sts_State := 9;
ELSIF WriteReq AND WriteSent AND MsgWrite.Error THEN
WriteReq := FALSE;
PP_Sts_State := 9;
END_IF;
END_IF;

(* state 2 -> 3: robot reports Done for this cycle, count the part *)
IF PP_Sts_State = 2 AND PP_Rob_Done = PP_Sts_CycleId THEN
        PP_Sts_State := 0;
END_IF;

(* count the part when it is removed from the place position *)
IF PlacePrev AND NOT PP_In_PlaceSensor THEN
PP_Sts_PartCount := PP_Sts_PartCount + 1;
END_IF;
PlacePrev := PP_In_PlaceSensor;



(* ---- F. Timeouts and faults while waiting for the robot ---- *)
TmrAck(PP_Sts_State = 2, T#3s);
TmrDone(PP_Sts_State = 2, T#120s);

IF PP_Sts_State = 2 THEN
    IF TmrAck.Q AND PP_Rob_Ack <> PP_Sts_CycleId THEN
        PP_Sts_FaultCode := 2;
        PP_Sts_State := 9;
    ELSIF TmrDone.Q THEN
        PP_Sts_FaultCode := 3;
        PP_Sts_State := 9;
    ELSIF NOT PP_Sts_HbOk THEN
        PP_Sts_FaultCode := 6;
        PP_Sts_State := 9;
    END_IF;
END_IF;

(* ---- G. Fault reset: clears faults and requests, forces a resync ---- *)
IF PP_Sts_State = 9 AND PP_Cmd_FaultReset THEN
    PP_Sts_FaultCode := 0;
    PP_Sts_State := 0;
    PP_Sts_Synced := FALSE;
    WriteReq := FALSE;
    ReadReq := FALSE;
    PP_Cmd_FaultReset := FALSE;
END_IF;
(* ---- G2. System reset: works in any state, also stops auto mode ---- *)
IF PP_Cmd_SystemReset THEN
PP_Cmd_AutoEnable := FALSE;
PP_Sts_PartCount := 0;
PP_Sts_FaultCode := 0;
PP_Sts_State := 0;
PP_Sts_Synced := FALSE;
WriteReq := FALSE;
ReadReq := FALSE;
PP_Cmd_FaultReset := FALSE;
PP_Cmd_SystemReset := FALSE;
END_IF;

CancelReq := FALSE;

(* ---- H. Modbus message blocks, called every scan, keep at the end ---- *)
MsgWrite(WriteReq, CancelReq, WrLocCFG, WrTarCFG, WrBuf);
MsgRead(ReadReq, CancelReq, RdLocCFGR, RdTarCFGR, RdBuf);

IF MsgWrite.ErrorID <> 0 THEN WrErrID := MsgWrite.ErrorID; END_IF;
IF MsgRead.ErrorID <> 0 THEN RdErrId := MsgRead.ErrorID; END_IF;

(* remember that the block has now seen the trigger *)
WriteSent := WriteReq;
ReadSent := ReadReq;
END_PROGRAM