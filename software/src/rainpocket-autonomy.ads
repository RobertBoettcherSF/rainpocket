--  Self-driving cycle (v0.3): drive -> slow approach -> stop on the pit grid
--  (wheel encoders) -> align (the auger carriage corrects the encoder error)
--  -> lower auger (electric lift) -> drill -> lift -> ready check -> drive.
--  The operator walks alongside as supervisor with a stop button.
--
--  Safety layers, highest first, checked every 10 ms tick:
--    1. Stop button / remote stop: everything off, latched until Reset.
--    2. Fatal battery state: Fault, everything off.
--    3. Bumper / obstacle: wheels stop; resumes 2 s after the bumper clears.
--    4. Drip keep-out: a pit too close to a pipe is refused, never drilled.
--    5. Auger stall: Motor_Control reverses and retries, then faults.
--    6. Battery Low: limp mode (half drive speed, reduced auger power).
--    7. Low-battery return: before each pit, if the pack cannot cover the trip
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
with Rainpocket.Types; use Rainpocket.Types;

package Rainpocket.Autonomy with Pure is

   Tick_Ms : constant := 10;

   type Phase is
     (Waiting, Driving, Approach, Settling, Lowering, Drilling, Lifting,
      Turning, Returning, Swapping, Resuming, Stopped, Obstacle, Fault, Done,
      Aligning, Ready);
   --  Aligning and Ready were added in v0.3 at the end so the earlier
   --  Phase'Pos numbers (used by the web page) stay the same.
   subtype Moving_Phase is Phase
     with Static_Predicate => Moving_Phase in Driving | Approach | Turning | Returning | Resuming;
   subtype Auger_In_Ground is Phase
     with Static_Predicate => Auger_In_Ground in Lowering | Drilling;

   type Pit_Status is (Pending, Drilled, Refused);
   type Pit_Array is array (Pit_Index) of Pit_Status;

   type Config is record
      Plot : Rainpocket.Field.Config;
      Soil : Soil_Kind := Crusted;
      Pack : Chemistry := LFP_100Ah;
      Seed : Interfaces.Unsigned_32 := 1;
   end record;

   type Inputs is record
      Run         : Boolean := False;   --  start from Waiting
      Stop_Button : Boolean := False;   --  supervisor stop / remote stop
      Bumper      : Boolean := False;
      Reset       : Boolean := False;   --  clear Stop / Fault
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
            and then (if W.Ph = Obstacle then W.Speed = 0);

   function Usable_Left (W : World) return Energy_MJ;
   function Left_Permille (W : World) return Permille;
   function Remaining_Pits (W : World) return Pit_Count;
   function Mass_Kg (W : World) return Positive is (Machine_Mass_Kg + W.Prof.Mass_Kg);

   procedure Drain_For_Test (W : in out World; Leave_Wh : Natural);
   --  Test hook: pretend the pack has only Leave_Wh usable left.

end Rainpocket.Autonomy;
