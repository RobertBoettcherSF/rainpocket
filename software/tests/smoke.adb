--  Smoke test: controller scenarios plus one stand-in simulator run.
--  Expected last line: "smoke: N ok".
with Ada.Text_IO;              use Ada.Text_IO;
with Rainpocket.Types;         use Rainpocket.Types;
with Rainpocket.Battery;       use Rainpocket.Battery;
with Rainpocket.Motor_Control; use Rainpocket.Motor_Control;
with Rainpocket_Sim_Model;

procedure Smoke is
   Passed : Natural := 0;
   Failed : Natural := 0;

   procedure Check (Cond : Boolean; Name : String) is
   begin
      if Cond then
         Passed := Passed + 1;
      else
         Failed := Failed + 1;
         Put_Line ("FAIL: " & Name);
      end if;
   end Check;

   C    : constant Config := Default_Config;
   Held : constant Inputs := (Dead_Man => True, others => <>);
   S    : State;

   procedure Steps (I : Inputs; N : Positive) is
   begin
      for K in 1 .. N loop
         Step (S, I, C);
      end loop;
   end Steps;
begin
   --  battery classification
   Check (Classify ((52_000, 10_000, 250), Default_Limits) = Ok, "battery ok");
   Check (Classify ((47_000, 10_000, 250), Default_Limits) = Low, "battery low");
   Check (Classify ((44_000, 10_000, 250), Default_Limits) = Empty, "battery empty");
   Check (Classify ((52_000, 90_000, 250), Default_Limits) = Over_Current, "over current");
   Check (Classify ((52_000, 10_000, 700), Default_Limits) = Over_Temperature, "over temp");

   --  normal hole: arm, drill, depth reached -> counted, back to idle
   Steps (Held, 1);
   Check (S.Current_Mode = Armed, "arms with dead-man and trigger released");
   Steps ((Held with delta Trigger => True), 1);
   Check (S.Current_Mode = Drilling and then S.Command = C.Drill_Duty, "drills on trigger");
   Steps ((Held with delta Trigger => True, Depth_Reached => True), 1);
   Check (S.Holes = 1 and then S.Current_Mode = Idle and then S.Command = 0, "hole counted");
   Steps ((Held with delta Trigger => True), 5);
   Check (S.Current_Mode = Idle, "no re-arm while trigger still held");

   --  dead-man release stops immediately
   Steps (Held, 1);
   Steps ((Held with delta Trigger => True), 1);
   Steps ((Dead_Man => False, Trigger => True, others => <>), 1);
   Check (S.Current_Mode = Idle and then S.Command = 0 and then S.Holes = 1, "dead-man stop");

   --  stall -> reverse -> retry drilling
   Steps (Held, 1);
   Steps ((Held with delta Trigger => True), 1);
   Steps ((Held with delta Trigger => True, Motor_Current => 55_000, Auger_Speed => 0),
          Positive (C.Stall_Ticks));
   Check (S.Current_Mode = Reversing and then S.Command = -C.Reverse_Duty, "stall reverses");
   Steps ((Held with delta Trigger => True), Positive (C.Reverse_Ticks) + 1);
   Check (S.Current_Mode = Drilling, "retries after reverse");

   --  persistent stall -> fault after Max_Retries, reset needs dead-man released
   for K in 0 .. C.Max_Retries loop
      Steps ((Held with delta Trigger => True, Motor_Current => 55_000, Auger_Speed => 0),
             Positive (C.Stall_Ticks));
      Steps ((Held with delta Trigger => True), Positive (C.Reverse_Ticks) + 1);
   end loop;
   Check (S.Current_Mode = Fault and then S.Fault_Reason = Stall_Retries_Exceeded, "stall fault");
   Steps ((Held with delta Reset => True), 1);
   Check (S.Current_Mode = Fault, "no reset while dead-man held");
   Steps ((Reset => True, others => <>), 1);
   Check (S.Current_Mode = Idle and then S.Fault_Reason = None, "reset clears fault");

   --  low battery -> limp duty; empty battery -> fault
   Steps ((Held with delta Battery => Low), 1);
   Steps ((Held with delta Trigger => True, Battery => Low), 1);
   Check (S.Limp and then S.Command = C.Limp_Duty, "limp mode duty");
   Steps ((Held with delta Trigger => True, Battery => Empty), 1);
   Check (S.Current_Mode = Fault and then S.Fault_Reason = Battery_Fault, "battery fault");

   --  stand-in simulator: 20 holes in crusted soil, one stone on hole 2
   declare
      use Rainpocket_Sim_Model;
      Rock : constant Soil := (Crusted with delta Rock_Torque_Nm => 200.0, Rock_Depth_Mm => 100.0);
      R    : constant Result := Run (20, Rock, Default_Machine);
   begin
      Check (R.Holes = 20 and then R.Final_Fault = Rainpocket.Motor_Control.None, "sim 20 holes");
      Check (R.Reversals >= 1, "sim stone triggers a reversal");
      Check (R.Energy_Wh > 0.0, "sim energy positive");
   end;

   if Failed = 0 then
      Put_Line ("smoke:" & Passed'Image & " ok");
   else
      Put_Line ("smoke:" & Failed'Image & " FAILED of" & Natural'Image (Passed + Failed));
      raise Program_Error with "smoke failed";
   end if;
end Smoke;
