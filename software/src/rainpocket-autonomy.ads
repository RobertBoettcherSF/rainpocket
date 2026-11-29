--  Self-driving cycle (v0.3/v0.4): drive -> slow approach -> stop on the pit grid
--  (wheel encoders) -> align (the auger carriage corrects the encoder error)
--  -> lower auger (electric lift) -> drill -> lift -> ready check -> drive.
--  The operator walks alongside as supervisor with a stop button.
--
--  Safety layers, highest first, checked every 10 ms tick:
--    1. Stop button / remote stop: everything off, latched until Reset.
--    2. Fatal battery state: Fault, everything off.
--    3. Bumper / obstacle: wheels stop; resumes 2 s after the bumper clears.
--    4. Ejection interlock (v0.4): the supervisor's tag is tracked; while the
--       auger is lowering or drilling and the tag is inside the danger zone
--       (stone ejection range), the auger stops until the tag has been out 1 s.
--    5. Tip-over (v0.4): static stability margin on the local slope; warn,
--       slow to half / quarter speed, refuse to drill below the thresholds.
--    6. Drip keep-out: a pit too close to a pipe is refused, never drilled.
--    7. Stones (v0.4): stall -> reverse + retry; a stone that stays -> lift,
--       shift the pit 100 mm along the row, retry; stuck again -> skip the pit.
--       Soil too hard (stall retries or timeout without a stone) -> skip.
--    8. Battery Low: limp mode (half drive speed, reduced auger power).
--    9. Low-battery return: before each pit, if the pack cannot cover the trip
--       back to the swap point plus a reserve, drive there and swap.
--
--  This package holds the controller AND a stand-in plant (soil, wheels, pack)
--  so the same Ada runs the native simulator and the browser page. The plant
--  numbers are estimates, not measurements. Web-safe: no heap, no I/O.
with Interfaces;
with Rainpocket.Battery;       use Rainpocket.Battery;
with Rainpocket.Drive;         use Rainpocket.Drive;
with Rainpocket.Field;         use Rainpocket.Field;
with Rainpocket.Motor_Control;
with Rainpocket.Terrain; use Rainpocket.Terrain;
with Rainpocket.Types; use Rainpocket.Types;

package Rainpocket.Autonomy with Pure is

   Tick_Ms : constant := 10;

   type Phase is
     (Waiting, Driving, Approach, Settling, Lowering, Drilling, Lifting,
      Turning, Returning, Swapping, Resuming, Stopped, Obstacle, Fault, Done,
      Aligning, Ready, Interlock, Shifting);
   --  New phases are added at the end so the earlier Phase'Pos numbers (used
   --  by the web page) stay the same: Aligning/Ready v0.3, Interlock/Shifting v0.4.
   subtype Moving_Phase is Phase
     with Static_Predicate => Moving_Phase in Driving | Approach | Turning | Returning | Resuming | Shifting;
   subtype Auger_In_Ground is Phase
     with Static_Predicate => Auger_In_Ground in Lowering | Drilling;

   type Pit_Status is (Pending, Drilled, Refused);
   type Pit_Array is array (Pit_Index) of Pit_Status;
   --  what happened at a pit (v0.4), for the page and the tests
   type Pit_Note is (Plain, Stone_Out, Shifted_Pit, Stone_Skip, Slope_Skip, Reach_Skip, Hard_Skip);
   type Note_Array is array (Pit_Index) of Pit_Note;
   type Off_Mm is range -30_000 .. 30_000;
   type Off_Array is array (Pit_Index) of Off_Mm;   --  drilled centre minus grid point

   type Config is record
      Plot : Rainpocket.Field.Config;
      Soil : Soil_Kind := Crusted;
      Pack : Chemistry := LFP_100Ah;
      Seed : Interfaces.Unsigned_32 := 1;
      Rough      : Roughness := 0;      --  v0.4 ground
      Moist      : Moisture := Normal;
      Gnss       : Boolean := True;     --  RTK GNSS fixes (1 Hz) on top of the wheel encoders
      Skirt      : Boolean := True;     --  rubber skirt on the shroud (contains most thrown stones)
      Demo_Rocks : Boolean := False;    --  Actions view: no random stones; small stone at pit 2, big one at pit 3 (shift), big ones all round pit 4 (skip)
   end record;

   type Inputs is record
      Run         : Boolean := False;   --  start from Waiting
      Stop_Button : Boolean := False;   --  supervisor stop / remote stop
      Bumper      : Boolean := False;
      Reset       : Boolean := False;   --  clear Stop / Fault
      Sup_In      : Boolean := False;   --  supervisor walks up to the auger (test / demo)
   end record;

   Cruise_Mm_S   : constant := 600;
   Approach_Mm_S : constant := 150;
   Approach_Zone : constant := 100;   --  mm before the pit
   Turn_Mm_S     : constant := 300;
   Lift_Clear_Mm : constant := 150;   --  auger tip above ground when raised
   Lower_Mm_S    : constant := 300;
   Raise_Mm_S    : constant := 400;
   Settle_Ms     : constant := 200;
   Align_Max_Mm  : constant := 20;     --  stand-in encoder error after stopping (0 .. 20 mm)
   Align_Mm_S    : constant := 100;    --  auger carriage jog speed on the outrigger
   Align_Min_Ms  : constant := 100;    --  measure, then jog
   Ready_Ms      : constant := 100;    --  interlock check: auger up, rpm 0, lift sensor confirms
   Clear_Ms      : constant := 2_000;  --  bumper clear time before resuming
   Swap_X        : constant := 0;
   Swap_Y        : constant := -1_500;
   --  v0.4
   Shift_Mm      : constant := 100;    --  pit shift along the row after a stone that stays
   Shift_After   : constant := 2;      --  reversals on a big stone before shifting / skipping
   Gap_Max_Mm    : constant := 150;    --  ground this far below the frame plane is still reached (500 mm stroke)
   Gap_Min_Mm    : constant := -120;   --  a bump closer than 30 mm to the raised tip: skip
   Eject_Depth   : constant := 150;    --  stones freed above this depth can be thrown
   Danger_Skirt_Mm    : constant := 600;    --  > 0.5 * tip speed at free rpm, range + shroud radius
   Danger_No_Skirt_Mm : constant := 1_350;  --  v^2/g at 320 rpm, 0.1 m radius (1.15 m) + 0.19 m shroud
   Sup_Mm_Per_Tick    : constant := 12;     --  supervisor walks up to 1.2 m/s
   Inspect_Permille   : constant := 10;     --  chance per pit that the supervisor steps in to look
   Inspect_Ms         : constant := 5_000;
   Inspect_Mm         : constant := 500;    --  distance from the auger when looking
   Interlock_Clear_Ms : constant := 1_000;
   Gnss_Noise_Mm      : constant := 15;     --  RTK fix noise, uniform +- per axis
   Gnss_Period_Ms     : constant := 1_000;

   subtype Energy_MJ is Long_Long_Integer range 0 .. 2 ** 60;

   type World is record
      Cfg       : Config;
      Lay       : Layout;
      Prof      : Pack_Profile := Profile (LFP_100Ah);
      Ground    : Soil_Params := Soil (Crusted);
      Ph        : Phase := Waiting;
      Saved     : Phase := Waiting;    --  phase to return to after Stop / Obstacle
      Target    : Pit_Count := 0;      --  pit being approached or drilled
      X, Y      : Mm := 0;             --  auger position
      Heading   : Integer range -360 .. 360 := 0;  --  degrees, 0 = +X
      Speed     : Natural := 0;        --  mm/s
      Lift      : Integer range -1_000 .. 1_000 := Lift_Clear_Mm;  --  tip height; < 0 in ground
      Depth_Um  : Natural := 0;        --  drilled depth, micrometres
      Rpm       : Integer range -1_000 .. 1_000 := 0;
      Torque    : Natural := 0;        --  dNm at the auger
      Power_W   : Natural := 0;        --  total electrical power this tick
      Current   : Integer := 0;        --  pack current, mA
      Timer_Ms  : Natural := 0;
      Align_Um  : Natural := 0;        --  remaining alignment error, micrometres
      Clear_Ms  : Natural := 0;
      Turn_From : Mm := 0;
      Go_X      : Mm := 0;
      Go_Y      : Mm := 0;
      Ctl       : Motor_Control.State;
      Rock      : Boolean := False;
      Rng       : Interfaces.Unsigned_32 := 1;
      Pack_Used : Energy_MJ := 0;      --  since the last swap
      Total     : Energy_MJ := 0;
      Drill_E   : Energy_MJ := 0;
      Drive_E   : Energy_MJ := 0;
      Aux_E     : Energy_MJ := 0;
      Time_Ms   : Long_Long_Integer range 0 .. 2 ** 50 := 0;
      Work_Ms   : Long_Long_Integer range 0 .. 2 ** 50 := 0;  --  excluding swaps and stops
      Done_Pits : Pit_Count := 0;
      Refused   : Pit_Count := 0;
      Swaps     : Natural := 0;
      Reversals : Natural := 0;
      Batt      : Battery_Status := Ok;
      Limp      : Boolean := False;
      Status    : Pit_Array := [others => Pending];
      --  v0.4: ground and stability (evaluated when the machine has moved 50 mm)
      Note      : Note_Array := [others => Plain];
      Off_X     : Off_Array := [others => 0];
      Off_Y     : Off_Array := [others => 0];
      Stab      : Stab_Result;
      H_Auger   : Integer := 0;        --  ground under the auger, mm
      H_L, H_R, H_C : Integer := 0;    --  ground under the left / right wheel and the caster
      Gap       : Integer := 0;        --  frame plane minus ground at the auger
      Patch_Now : Patch := Medium;
      Evaluated : Boolean := False;
      Eval_X, Eval_Y : Mm := 0;
      Eval_Head : Integer := 0;
      Eval_Lift : Integer := 0;
      Near_Tip  : Natural := 0;        --  entries into Slow / Refuse
      Tip_Skips : Natural := 0;
      Reach_Skips : Natural := 0;
      Hard_Skips  : Natural := 0;
      --  stones
      Rock_Depth : Natural := 0;
      Rock_Big   : Boolean := False;
      Rock_Struck : Boolean := False;  --  counted for this attempt
      Pit_Rev    : Natural := 0;
      Loosen_Pc  : Natural := 100;
      Strike_Rpm : Natural := 0;
      Shift_Pending : Boolean := False;
      Shifted_Now   : Boolean := False;
      Rocks_Hit  : Natural := 0;
      Shifted    : Natural := 0;
      Skipped    : Natural := 0;       --  pits skipped for a stone
      Ejections  : Natural := 0;       --  stones thrown out of the shroud
      Contained  : Natural := 0;       --  stones stopped by the skirt
      Eject_Range, Eject_Dir, Eject_Angle, Eject_V : Natural := 0;   --  last throw: mm, deg, deg, mm/s
      Eject_X, Eject_Y : Mm := 0;
      Eject_Max  : Natural := 0;       --  longest throw so far, mm from the cutter edge
      --  supervisor (tracked tag) and the ejection interlock
      Sup_X, Sup_Y : Mm := 0;
      Inspect_Left : Natural := 0;
      Sup_Inside   : Boolean := False;
      Interlocks   : Natural := 0;
      IL_Saved     : Phase := Lowering;
      IL_Clear     : Natural := 0;
      --  positioning: wheel slip drift + GNSS noise
      Slip_Pm    : Natural := 0;
      Drift_X_Um, Drift_Y_Um : Integer := 0;
      Gnss_Ms    : Natural := 0;
      Gn_X, Gn_Y : Integer := 0;
      Err_X, Err_Y : Integer := 0;     --  true minus believed position, mm
      Pos_Sum    : Long_Long_Integer range 0 .. 2 ** 50 := 0;
      Pos_Max    : Natural := 0;
      Pos_N      : Natural := 0;
      Sp_Sum     : Long_Long_Integer range 0 .. 2 ** 50 := 0;
      Sp_Max     : Natural := 0;
      Sp_N       : Natural := 0;
   end record;

   procedure Reset (W : out World; C : Config)
     with Post => W.Ph = Waiting and then W.Done_Pits = 0 and then W.Pack_Used = 0;

   procedure Step (W : in out World; I : Inputs)
     with Pre  => W.Time_Ms < 2 ** 49 and then W.Done_Pits < W.Lay.Count + 1,
          Post =>
            --  safety layer 1: a pressed stop button always leaves everything off
            (if I.Stop_Button then
               W.Ph in Stopped | Fault | Done and then W.Speed = 0
               and then W.Ctl.Command = 0)
            --  a drilled pit is never inside a keep-out zone
            and then (if W.Done_Pits > W.Done_Pits'Old then
                        W.Target in 1 .. W.Lay.Count
                        and then not In_Keep_Out (W.Cfg.Plot, W.Lay,
                                                  Pit_X (W.Cfg.Plot, W.Lay, W.Target),
                                                  Pit_Y (W.Cfg.Plot, W.Lay, W.Target)))
            and then W.Done_Pits >= W.Done_Pits'Old
            and then (if W.Ph = Obstacle then W.Speed = 0)
            --  ejection interlock: the auger never turns while the supervisor is in the zone
            and then (if W.Ph = Interlock then W.Rpm = 0 and then W.Ctl.Command = 0)
            and then (if W.Sup_Inside and then W.Ph in Lowering | Drilling then W.Rpm = 0)
            --  tip-over: never drilling when the margin is below the refuse threshold at the pit
            and then (if W.Done_Pits > W.Done_Pits'Old then W.Note (W.Target) /= Slope_Skip);

   function Usable_Left (W : World) return Energy_MJ;
   function Left_Permille (W : World) return Permille;
   function Remaining_Pits (W : World) return Pit_Count;
   function Mass_Kg (W : World) return Positive is (Machine_Mass_Kg + W.Prof.Mass_Kg);
   function Danger_Mm (W : World) return Positive is
     (if W.Cfg.Skirt then Danger_Skirt_Mm else Danger_No_Skirt_Mm);
   function Side_Mm (W : World) return Natural is
     (if W.Cfg.Plot.Drip then Natural (W.Cfg.Plot.Pit_Offset) else 0);
   function Track_Mm (W : World) return Natural is
     (if W.Cfg.Plot.Drip then Natural (W.Cfg.Plot.Lateral_Spacing) else 600);
   function Stone_Permille (W : World) return Natural is
     (if W.Cfg.Demo_Rocks then 0 else Natural'Min (1_000, W.Ground.Rock_Permille));

   procedure Evaluate_Ground (W : in out World);
   --  Heights under the wheels, caster and auger; stability margin; local soil patch.

   procedure Drain_For_Test (W : in out World; Leave_Wh : Natural);
   --  Test hook: pretend the pack has only Leave_Wh usable left.

end Rainpocket.Autonomy;
