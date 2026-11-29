--  Smoke test: controller scenarios plus one stand-in simulator run.
--  Expected last line: "smoke: N ok".
with Ada.Text_IO;              use Ada.Text_IO;
with Rainpocket.Types;         use Rainpocket.Types;
with Rainpocket.Battery;       use Rainpocket.Battery;
with Rainpocket.Motor_Control; use Rainpocket.Motor_Control;
with Rainpocket_Sim_Model;
with Rainpocket.Autonomy;
with Rainpocket.Field;
with Rainpocket.Drive;
with Rainpocket.API;
with Rainpocket_Field_Run;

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


   --  v0.2 autonomy: safety layers, keep-out refusal, low battery return, pack swap
   declare
      package A renames Rainpocket.Autonomy;
      package F renames Rainpocket.Field;
      use type A.Phase;
      use type F.Pit_Count;
      use type F.Mm;
      use type A.Pit_Status;
      Small : constant A.Config :=
        (Plot => (Area => 100, others => <>), Soil => Rainpocket.Drive.Crusted,
         Pack => LFP_100Ah, Seed => 3);
      W     : A.World;
      Go    : constant A.Inputs := (others => False);
      Ticks : Natural;

      procedure Until_Phase (P : A.Phase; Max : Natural := 100_000) is
      begin
         Ticks := 0;
         while W.Ph /= P and then Ticks < Max loop
            A.Step (W, Go);
            Ticks := Ticks + 1;
         end loop;
      end Until_Phase;
   begin
      --  chemistry profiles
      Check (Profile (Lead_Acid_4x12V_60Ah).Usable_Wh = 1_440, "lead-acid usable 50 %");
      Check (Profile (LFP_100Ah).Usable_Wh > Profile (LFP_50Ah).Usable_Wh, "LFP 100 > 50 Ah");
      Check (Classify ((Open_Circuit (Profile (Lead_Acid_4x12V_60Ah), 100), 0, 250),
                       Profile (Lead_Acid_4x12V_60Ah).Lim) = Low, "lead-acid low at 10 %");
      Check (Classify ((Open_Circuit (Profile (LFP_100Ah), 0), 0, 250),
                       Profile (LFP_100Ah).Lim) = Empty, "LFP empty at 0 %");

      --  v0.3 cycle order: settle -> align -> lower -> drill -> lift -> ready -> next pit
      A.Reset (W, Small);
      A.Step (W, (Run => True, others => False));
      Until_Phase (A.Aligning);
      Check (W.Ph = A.Aligning and then W.Speed = 0 and then W.Lift > 0,
             "aligns standing still with the auger up");
      Until_Phase (A.Lowering, 1_000);
      Check (W.Ph = A.Lowering and then W.Align_Um = 0, "aligned before lowering");
      Until_Phase (A.Ready);
      Check (W.Ph = A.Ready and then W.Rpm = 0 and then W.Lift = A.Lift_Clear_Mm
             and then W.Done_Pits = 1, "ready check: auger up and stopped after one pit");
      Until_Phase (A.Driving, 1_000);
      Check (W.Ph = A.Driving, "drives on after the ready check");

      --  stop button while drilling: everything off, latched, resumes by lifting and redrilling
      A.Reset (W, Small);
      A.Step (W, (Run => True, others => False));
      Until_Phase (A.Drilling);
      A.Step (W, Go);
      A.Step (W, Go);
      declare
         T : constant F.Pit_Count := W.Target;
      begin
         A.Step (W, (Stop_Button => True, others => False));
         Check (W.Ph = A.Stopped and then W.Speed = 0 and then W.Ctl.Command = 0
                and then W.Rpm = 0, "stop button halts drilling");
         for K in 1 .. 50 loop
            A.Step (W, Go);
         end loop;
         Check (W.Ph = A.Stopped, "stop is latched until reset");
         A.Step (W, (Reset => True, others => False));
         Check (W.Ph = A.Lifting, "reset after stop lifts the auger first");
         Until_Phase (A.Driving);
         Check (W.Status (T) = A.Drilled and then W.Done_Pits = 1, "interrupted pit is redrilled");
      end;

      --  bumper while driving: stop, then resume 2 s after it clears
      A.Step (W, (Bumper => True, others => False));
      Check (W.Ph = A.Obstacle and then W.Speed = 0, "bumper stops the wheels");
      for K in 1 .. 150 loop
         A.Step (W, Go);
      end loop;
      Check (W.Ph = A.Obstacle, "waits while clearing");
      for K in 1 .. 60 loop
         A.Step (W, Go);
      end loop;
      Check (W.Ph in A.Driving | A.Approach | A.Settling, "resumes after 2 s clear");

      --  low battery return and pack swap
      Until_Phase (A.Settling);
      A.Drain_For_Test (W, 60);
      Until_Phase (A.Returning);
      Check (W.Ph = A.Returning, "low battery: returns to the swap point");
      Until_Phase (A.Swapping);
      Check (W.X = A.Swap_X and then W.Y = A.Swap_Y, "arrives at the swap point");
      Until_Phase (A.Resuming);
      Check (W.Swaps = 1 and then A.Left_Permille (W) >= 999, "pack swapped, full");
      declare
         Before : constant F.Pit_Count := W.Done_Pits;
      begin
         Until_Phase (A.Lifting);
         Check (W.Done_Pits = Before + 1, "drills again after the swap");
      end;

      --  drip keep-out: pits too close to the lateral are all refused
      A.Reset (W, (Small with delta Plot => (Small.Plot with delta Drip => True, Pit_Offset => 50)));
      Rainpocket_Field_Run.Run_Field (W);
      Check (W.Ph = A.Done and then W.Done_Pits = 0 and then W.Refused = W.Lay.Count,
             "keep-out violation: every pit refused");

      --  default drip layout: header column refused, no drilled pit inside a keep-out
      A.Reset (W, (Small with delta Plot => (Small.Plot with delta Drip => True)));
      Rainpocket_Field_Run.Run_Field (W);
      declare
         Clean : Boolean := True;
      begin
         for I in 1 .. W.Lay.Count loop
            if W.Status (I) = A.Drilled and then
              F.In_Keep_Out (W.Cfg.Plot, W.Lay, F.Pit_X (W.Cfg.Plot, W.Lay, I),
                             F.Pit_Y (W.Cfg.Plot, W.Lay, I))
            then
               Clean := False;
            end if;
         end loop;
         Check (Clean and then W.Refused > 0 and then W.Done_Pits + W.Refused = W.Lay.Count,
                "drip field: header pits refused, none drilled in keep-out");
      end;

      --  host interface (wasm ABI) once natively
      Rainpocket.API.Rp_Init;
      Check (Rainpocket.API.Rp_Configure (100, 700, 1, 1_000, 1, 0, 3) = 1, "api configure");
      Check (Rainpocket.API.Rp_Configure (5, 700, 1, 1_000, 1, 0, 3) = 0, "api rejects bad area");
      Rainpocket.API.Rp_Start;
      Check (Rainpocket.API.Rp_Advance (60_000) > 0 and then Rainpocket.API.Rp_Get (20) >= 1,
             "api advances and drills");
      Check (Rainpocket.API.Rp_Pit (1, 2) in 0 .. 2 and then Rainpocket.API.Rp_Pit (0, 0) = -1,
             "api pit query");
      Check (Rainpocket.API.Rp_Get (999) = -1, "api unknown key");
   end;

   if Failed = 0 then
      Put_Line ("smoke:" & Passed'Image & " ok");
   else
      Put_Line ("smoke:" & Failed'Image & " FAILED of" & Natural'Image (Passed + Failed));
      raise Program_Error with "smoke failed";
   end if;
end Smoke;
