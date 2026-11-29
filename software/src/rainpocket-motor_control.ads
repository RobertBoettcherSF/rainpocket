--  Auger motor controller: one pure Step per control tick (10 ms nominal).
--
--  Idle --(dead-man held, trigger released)--> Armed --(trigger)--> Drilling
--  Drilling --(depth reached)--> Idle, hole counted (trigger must be released to re-arm)
--  Drilling --(trigger released)--> Armed, no hole counted
--  Drilling --(stall: high current + low speed for Stall_Ticks)--> Reversing
--  Reversing --(Reverse_Ticks elapsed)--> Drilling (retry)
--  too many stall retries / drill timeout / fatal battery --> Fault (motor off)
--  Fault --(Reset, dead-man released, battery usable)--> Idle
--  Dead-man released in any running mode --> Idle, motor off, immediately.
--  Battery Low --> limp mode: Limp_Duty instead of Drill_Duty (keeps working, slower).
with Rainpocket.Types;   use Rainpocket.Types;
with Rainpocket.Battery; use Rainpocket.Battery;

package Rainpocket.Motor_Control with Pure is

   type Mode is (Idle, Armed, Drilling, Reversing, Fault);
   subtype Stopped_Mode is Mode with Static_Predicate => Stopped_Mode in Idle | Armed | Fault;

   type Fault_Code is (None, Battery_Fault, Stall_Retries_Exceeded, Drill_Timeout);

   type Config is record
      Drill_Duty      : Positive_Duty;
      Limp_Duty       : Positive_Duty;
      Reverse_Duty    : Positive_Duty;
      Stall_Current   : Milliamps;
      Stall_Speed     : Rpm;
      Stall_Ticks     : Tick_Count;
      Reverse_Ticks   : Tick_Count;
      Max_Retries     : Retry_Count;
      Max_Drill_Ticks : Tick_Count;
   end record
     with Dynamic_Predicate =>
       Config.Limp_Duty <= Config.Drill_Duty
       and then Config.Stall_Current > 0
       and then Config.Stall_Speed >= 0
       and then Config.Stall_Ticks > 0
       and then Config.Reverse_Ticks > 0
       and then Config.Max_Drill_Ticks > Config.Stall_Ticks;

   --  ESTIMATES for a 48 V brushless motor at 10 ms ticks; tune on the bench.
   Default_Config : constant Config :=
     (Drill_Duty      => 90,
      Limp_Duty       => 50,
      Reverse_Duty    => 40,
      Stall_Current   => 50_000,
      Stall_Speed     => 30,
      Stall_Ticks     => 30,
      Reverse_Ticks   => 50,
      Max_Retries     => 3,
      Max_Drill_Ticks => 1_500);

   type Inputs is record
      Dead_Man      : Boolean        := False;
      Trigger       : Boolean        := False;
      Reset         : Boolean        := False;
      Depth_Reached : Boolean        := False;
      Motor_Current : Milliamps      := 0;
      Auger_Speed   : Rpm            := 0;
      Battery       : Battery_Status := Ok;
   end record;

   type State is record
      Current_Mode : Mode        := Idle;
      Fault_Reason : Fault_Code  := None;
      Command      : Duty_Percent := 0;
      Timer        : Tick_Count  := 0;
      Stall_Timer  : Tick_Count  := 0;
      Retries      : Retry_Count := 0;
      Holes        : Hole_Count  := 0;
      Limp         : Boolean     := False;
   end record
     with Dynamic_Predicate =>
       (if State.Current_Mode in Stopped_Mode then State.Command = 0)
       and then (State.Current_Mode = Fault) = (State.Fault_Reason /= None);

   procedure Step (S : in out State; I : Inputs; C : Config)
     with Pre  => S.Holes < Hole_Count'Last,
          Post =>
            S.Holes in S'Old.Holes .. S'Old.Holes + 1
            and then (if not I.Dead_Man then S.Command = 0)
            and then (if Is_Fatal (I.Battery) then
                        S.Current_Mode = Fault and then S.Command = 0)
            and then (if S.Holes = S'Old.Holes + 1 then
                        S'Old.Current_Mode = Drilling and then I.Depth_Reached)
            and then (if S.Command > 0 then
                        S.Command = (if S.Limp then C.Limp_Duty else C.Drill_Duty))
            and then (if S.Command < 0 then S.Command = -C.Reverse_Duty);

end Rainpocket.Motor_Control;
