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
with Rainpocket.Terrain;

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
         Pack => LFP_100Ah, Seed => 3, others => <>);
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


   --  v0.4: terrain, stability, stones, ejection interlock, positioning, soil
   declare
      package A renames Rainpocket.Autonomy;
      package F renames Rainpocket.Field;
      package TR renames Rainpocket.Terrain;
      use type A.Phase;
      use type A.Pit_Status;
      use type A.Pit_Note;
      use type F.Pit_Count;
      use type F.Mm;
      use type TR.Stab_State;
      use type TR.Patch;
      Base  : constant A.Config :=
        (Plot => (Area => 100, others => <>), Soil => Rainpocket.Drive.Crusted,
         Pack => LFP_100Ah, Seed => 3, others => <>);
      W     : A.World;
      Go    : constant A.Inputs := (others => False);

      procedure Until_Phase (P : A.Phase; Max : Natural := 200_000; I : A.Inputs := Go) is
         Ticks : Natural := 0;
      begin
         while W.Ph /= P and then Ticks < Max loop
            A.Step (W, I);
            Ticks := Ticks + 1;
         end loop;
      end Until_Phase;

      procedure Until_Done (T : F.Pit_Count; Max : Natural := 400_000) is
         Ticks : Natural := 0;
      begin
         while (W.Target <= T and then W.Ph /= A.Done) and then Ticks < Max loop
            A.Step (W, Go);
            Ticks := Ticks + 1;
         end loop;
      end Until_Done;

      Seed  : constant TR.Seed_Type := 99;
      Max_S : Natural := 0;
      Same  : Boolean := True;
      Flat  : Boolean := True;
   begin
      --  terrain: deterministic, flat when off, slopes bounded (sampled over the 620 mm wheelbase)
      for K in 0 .. 3_000 loop
         declare
            X  : constant F.Mm := F.Mm (K * 37 mod 45_000);
            Y  : constant F.Mm := F.Mm (K * 113 mod 45_000);
            H0 : constant Integer := TR.Height (Seed, 3, X, Y);
            H1 : constant Integer := TR.Height (Seed, 3, X + 620, Y);
            H2 : constant Integer := TR.Height (Seed, 3, X, Y + 620);
         begin
            Same := Same and then H0 = TR.Height (Seed, 3, X, Y);
            Flat := Flat and then TR.Height (Seed, 0, X, Y) = 0;
            Max_S := Natural'Max (Max_S, Natural'Max (abs (H1 - H0), abs (H2 - H0)) * 1_000 / 620);
         end;
      end loop;
      Check (Same and then Flat, "terrain deterministic, flat when off");
      Check (Max_S > 60 and then Max_S <= 180, "steep terrain slopes 3.4 .. 10.2 deg over the wheelbase:" & Max_S'Image & " permille");

      --  stability: flat is stable; nose-down slope cuts the margin; light pack + 8 deg -> slow; 14 deg -> refuse
      declare
         Lvl  : constant TR.Stab_Result := TR.Stability ((Track => 1_000, Auger_Z => 350, Pack_Kg => 45, others => <>));
         Down : constant TR.Stab_Result := TR.Stability ((H_Caster => 87, Track => 1_000, Auger_Z => 350, Pack_Kg => 45, others => <>));
         Lt8  : constant TR.Stab_Result := TR.Stability ((H_Caster => 87, Track => 1_000, Auger_Z => 350, Pack_Kg => 25, others => <>));
         Up   : constant TR.Stab_Result := TR.Stability ((H_Caster => -87, Track => 1_000, Auger_Z => 350, Pack_Kg => 25, others => <>));
         St14 : constant TR.Stab_Result := TR.Stability ((H_Caster => 155, Track => 1_000, Auger_Z => 350, Pack_Kg => 25, others => <>));
         Side : constant TR.Stab_Result := TR.Stability ((H_Left => -140, Track => 1_000, Auger_Z => 350, Pack_Kg => 45, others => <>));
         High : constant TR.Stab_Result := TR.Stability ((H_Caster => 87, Track => 1_000, Auger_Z => 350, Pack_Kg => 45, Lift => 300, others => <>));
      begin
         Check (Lvl.State = TR.Stable and then Lvl.Margin > 100 and then Lvl.Pitch_Pm = 0, "level ground: stable, margin > 100 mm");
         Check (Down.Margin < Lvl.Margin and then Down.Pitch_Pm > 130, "8 deg nose-down slope reduces the margin");
         Check (Lt8.State in TR.Slow | TR.Refuse, "light pack on 8 deg nose-down: slow or refuse");
         Check (Up.Margin > Lt8.Margin, "nose-up slope is safer than nose-down");
         Check (St14.State = TR.Refuse, "14 deg nose-down: refuse");
         Check (Side.Roll_Pm > 0 and then Side.Margin < Lvl.Margin, "side slope reduces the margin");
         Check (High.Margin < Down.Margin, "raised auger lifts the centre of gravity");
      end;

      --  stones (Actions demo layout): small stone -> reverse + freed; big -> shift; big all round -> skip
      A.Reset (W, (Base with delta Demo_Rocks => True, Skirt => False));
      A.Step (W, (Run => True, others => False));
      Until_Done (4);
      Check (W.Status (1) = A.Drilled and then W.Note (1) = A.Plain, "demo pit 1 plain");
      Check (W.Status (2) = A.Drilled and then W.Note (2) = A.Stone_Out and then W.Reversals >= 1,
             "small stone: reverse and retry frees it, pit drilled");
      Check (W.Ejections = 1 and then W.Eject_Range + 100 < A.Danger_No_Skirt_Mm,
             "freed stone thrown without skirt, inside the danger zone:" & W.Eject_Range'Image & " mm");
      Check (W.Status (3) = A.Drilled and then W.Note (3) = A.Shifted_Pit and then W.Shifted = 2
             and then abs (Integer (W.Off_X (3)) - 100) <= 40, "big stone: pit shifted ~100 mm and drilled");
      Check (W.Status (4) = A.Refused and then W.Note (4) = A.Stone_Skip and then W.Skipped = 1,
             "big stone at both positions: shifted once, then skipped");
      Check (W.Rocks_Hit = 4, "rocks hit counted per attempt (2 + 1 + 1 ... ):" & W.Rocks_Hit'Image);
      Check (W.Ph /= A.Fault, "stones never leave the machine in Fault");

      --  ejection statistics: hard stony soil, no skirt vs skirt
      declare
         No_Skirt_Thrown, Skirt_Thrown, Skirt_Held : Natural;
         Max_No : Natural;
      begin
         A.Reset (W, (Base with delta Plot => (Area => 600, others => <>), Soil => Rainpocket.Drive.Laterite,
                      Skirt => False));
         Rainpocket_Field_Run.Run_Field (W);
         No_Skirt_Thrown := W.Ejections;
         Max_No := W.Eject_Max;
         A.Reset (W, (Base with delta Plot => (Area => 600, others => <>), Soil => Rainpocket.Drive.Laterite,
                      Skirt => True));
         Rainpocket_Field_Run.Run_Field (W);
         Skirt_Thrown := W.Ejections;
         Skirt_Held := W.Contained;
         Check (No_Skirt_Thrown > 0 and then Max_No + 100 < A.Danger_No_Skirt_Mm,
                "no skirt: every throw lands inside the 1.35 m zone (max" & Max_No'Image & " mm)");
         Check (Skirt_Held > Skirt_Thrown and then W.Eject_Max + 100 < A.Danger_Skirt_Mm,
                "skirt holds most stones; the rest land inside 0.6 m");
         Check (W.Ph = A.Done, "stony laterite field finishes without Fault");
      end;

      --  ejection interlock: supervisor walks in while drilling -> auger stops, resumes when clear
      A.Reset (W, Base);
      A.Step (W, (Run => True, others => False));
      Until_Phase (A.Drilling);
      declare
         T     : constant F.Pit_Count := W.Target;
         D0    : Natural;
         In_I  : constant A.Inputs := (Sup_In => True, others => False);
         Ticks : Natural := 0;
      begin
         while W.Ph /= A.Interlock and then Ticks < 2_000 loop
            A.Step (W, In_I);
            Ticks := Ticks + 1;
         end loop;
         Check (W.Ph = A.Interlock and then W.Rpm = 0 and then W.Ctl.Command = 0 and then W.Interlocks = 1,
                "supervisor in the danger zone: auger stopped (interlock)");
         D0 := W.Depth_Um;
         for K in 1 .. 300 loop
            A.Step (W, In_I);
         end loop;
         Check (W.Ph = A.Interlock and then W.Depth_Um = D0, "stays stopped while the supervisor is inside");
         Until_Phase (A.Drilling, 2_000);
         Check (W.Ph = A.Drilling and then not W.Sup_Inside, "resumes 1 s after the supervisor has left");
         Until_Phase (A.Lifting, 2_000);
         Check (W.Status (T) = A.Drilled, "pit finished after the interlock");
      end;

      --  positioning: RTK keeps pits within a few cm; encoders only drift along the row
      declare
         Rtk_Max, Enc_Max : Natural;
      begin
         A.Reset (W, (Base with delta Plot => (Area => 400, others => <>), Soil => Rainpocket.Drive.Sandy));
         Rainpocket_Field_Run.Run_Field (W);
         Rtk_Max := W.Pos_Max;
         A.Reset (W, (Base with delta Plot => (Area => 400, others => <>), Soil => Rainpocket.Drive.Sandy,
                      Gnss => False));
         Rainpocket_Field_Run.Run_Field (W);
         Enc_Max := W.Pos_Max;
         Check (Rtk_Max <= 40 and then W.Sp_N > 0, "RTK: every pit within 40 mm:" & Rtk_Max'Image);
         Check (Enc_Max > 2 * Rtk_Max, "encoders only: error grows along the row:" & Enc_Max'Image);
      end;

      --  soil variability
      declare
         S0 : constant Rainpocket.Drive.Soil_Params := Rainpocket.Drive.Soil (Rainpocket.Drive.Crusted);
         Wt : constant Rainpocket.Drive.Soil_Params := Rainpocket.Drive.Local_Soil (S0, TR.Wet, TR.Medium, 100);
         Hd : constant Rainpocket.Drive.Soil_Params := Rainpocket.Drive.Local_Soil (S0, TR.Dry, TR.Hard, 100);
         Ls : constant Rainpocket.Drive.Soil_Params := Rainpocket.Drive.Local_Soil (S0, TR.Dry, TR.Hard, 49);
      begin
         Check (Wt.Base_Torque < S0.Base_Torque and then Wt.Crr_Permille > S0.Crr_Permille
                and then Wt.Slip_Permille > S0.Slip_Permille, "wet: easier drilling, more rolling resistance and slip");
         Check (Hd.Base_Torque + Hd.Crust_Torque > S0.Base_Torque + S0.Crust_Torque, "dry hard patch: more torque");
         Check (Ls.Crust_Torque < Hd.Crust_Torque, "reversals loosen the crust");
      end;
      declare
         Seen : array (TR.Patch) of Boolean := [others => False];
      begin
         for K in 0 .. 400 loop
            Seen (TR.Patch_At (5, F.Mm (K * 211 mod 60_000), F.Mm (K * 97 mod 60_000))) := True;
         end loop;
         Check (Seen (TR.Soft) and then Seen (TR.Medium) and then Seen (TR.Hard), "soft, medium and hard patches all occur");
      end;

      --  rough steep ground with the light pack: near-tip events, never a drilled slope-skip pit
      A.Reset (W, (Base with delta Plot => (Area => 2_023, Drip => True, others => <>), Pack => LFP_50Ah,
                   Rough => 3, Seed => 7));
      Rainpocket_Field_Run.Run_Field (W);
      declare
         Bad : Boolean := False;
      begin
         for I in 1 .. W.Lay.Count loop
            Bad := Bad or else (W.Status (I) = A.Drilled and then W.Note (I) = A.Slope_Skip);
         end loop;
         Check (W.Ph = A.Done and then W.Near_Tip > 0 and then not Bad,
                "steep ground, light pack: near-tip events (" & W.Near_Tip'Image & "), field completes");
      end;

      --  host interface v0.4
      Rainpocket.API.Rp_Init;
      Check (Rainpocket.API.Rp_Set_Option (0, 2) = 1 and then Rainpocket.API.Rp_Set_Option (0, 9) = 0
             and then Rainpocket.API.Rp_Set_Option (7, 1) = 0, "api options validated");
      Check (Rainpocket.API.Rp_Configure (300, 700, 1, 1_000, 1, 0, 11) = 1
             and then Rainpocket.API.Rp_Get (87) = 2, "api roughness applied at configure");
      Check (Rainpocket.API.Rp_Stone (0, 0, 0) in 0 .. 1 and then Rainpocket.API.Rp_Stone (9_999, 0, 0) = -1,
             "api stone query");
      Check (Rainpocket.API.Rp_Get (76) = A.Danger_Skirt_Mm and then Rainpocket.API.Rp_Set_Option (3, 0) = 1
             and then Rainpocket.API.Rp_Get (76) = A.Danger_No_Skirt_Mm
             and then Rainpocket.API.Rp_Get (76) > Rainpocket.API.Rp_Get (76) / 2 + A.Danger_Skirt_Mm / 2,
             "api skirt is live; the skirt shrinks the danger zone");
   end;

   if Failed = 0 then
      Put_Line ("smoke:" & Passed'Image & " ok");
   else
      Put_Line ("smoke:" & Failed'Image & " FAILED of" & Natural'Image (Passed + Failed));
      raise Program_Error with "smoke failed";
   end if;
end Smoke;
