package body Rainpocket.Autonomy is

   use type Interfaces.Unsigned_32;
   use type Rainpocket.Motor_Control.Mode;
   use type Rainpocket.Motor_Control.Fault_Code;
   package MC renames Rainpocket.Motor_Control;

   MJ_Per_Wh : constant := 3_600_000;

   function Usable_Left (W : World) return Energy_MJ is
      Cap : constant Energy_MJ := Energy_MJ (W.Prof.Usable_Wh) * MJ_Per_Wh;
   begin
      return (if W.Pack_Used >= Cap then 0 else Cap - W.Pack_Used);
   end Usable_Left;

   function Left_Permille (W : World) return Permille is
     (Permille (Usable_Left (W) * 1_000 / (Energy_MJ (W.Prof.Usable_Wh) * MJ_Per_Wh)));

   function Remaining_Pits (W : World) return Pit_Count is
     (W.Lay.Count - W.Done_Pits - W.Refused);

   procedure Drain_For_Test (W : in out World; Leave_Wh : Natural) is
      Cap : constant Energy_MJ := Energy_MJ (W.Prof.Usable_Wh) * MJ_Per_Wh;
      Lv  : constant Energy_MJ := Energy_MJ'Min (Cap, Energy_MJ (Leave_Wh) * MJ_Per_Wh);
   begin
      W.Pack_Used := Cap - Lv;
   end Drain_For_Test;

   function Next_Random (S : in out Interfaces.Unsigned_32) return Natural is
   begin
      --  xorshift32
      S := S xor Interfaces.Shift_Left (S, 13);
      S := S xor Interfaces.Shift_Right (S, 17);
      S := S xor Interfaces.Shift_Left (S, 5);
      return Natural (S mod 1_000);
   end Next_Random;

   function Clamp (V, Lo, Hi : Integer) return Integer is (Integer'Max (Lo, Integer'Min (Hi, V)));

   --  Supervisor station: 0.6 m behind the machine centre, beside the outer wheel,
   --  on the side away from the auger.
   procedure Station (W : World; Gx, Gy : out Mm) is
      C  : constant Integer := Cos_Pm (W.Heading);
      S  : constant Integer := Sin_Pm (W.Heading);
      Lat : constant Integer := Track_Mm (W) / 2 + 600;
   begin
      Gx := W.X + Mm ((-(Auger_Fwd + 600) * C + Lat * S) / 1_000);
      Gy := W.Y + Mm ((-(Auger_Fwd + 600) * S - Lat * C) / 1_000) - Mm (Side_Mm (W));
   end Station;

   procedure Evaluate_Ground (W : in out World) is
      Seed : constant Interfaces.Unsigned_32 := W.Cfg.Seed;
      C    : constant Integer := Cos_Pm (W.Heading);
      S    : constant Integer := Sin_Pm (W.Heading);
      T2   : constant Integer := Track_Mm (W) / 2;
      Cx   : constant Integer := Integer (W.X) - Auger_Fwd * C / 1_000;
      Cy   : constant Integer := Integer (W.Y) - Auger_Fwd * S / 1_000 - Side_Mm (W);
      function H (X, Y : Integer) return Integer is
        (Height (Seed, W.Cfg.Rough, Mm (Clamp (X, -1_000_000, 1_000_000)), Mm (Clamp (Y, -1_000_000, 1_000_000))));
      Auger_Z : constant Integer := Side_Mm (W) * C / 1_000;   --  world +Y offset seen in the body frame
      Mid     : Integer;
      Plane   : Integer;
   begin
      W.H_L := H (Cx - T2 * S / 1_000, Cy + T2 * C / 1_000);
      W.H_R := H (Cx + T2 * S / 1_000, Cy - T2 * C / 1_000);
      W.H_C := H (Cx - Caster_Mm * C / 1_000, Cy - Caster_Mm * S / 1_000);
      W.H_Auger := H (Integer (W.X), Integer (W.Y));
      Mid := (W.H_L + W.H_R) / 2;
      Plane := Mid + Auger_Fwd * (Mid - W.H_C) / Caster_Mm + Auger_Z * (W.H_L - W.H_R) / Track_Mm (W);
      W.Gap := Clamp (Plane - W.H_Auger, -1_000, 1_000);
      declare
         Old : constant Stab_State := W.Stab.State;
      begin
         W.Stab := Stability ((H_Left => W.H_L, H_Right => W.H_R, H_Caster => W.H_C,
                               Track => Track_Mm (W), Auger_Z => Auger_Z,
                               Lift => Clamp (W.Lift, -1_000, 1_000), Pack_Kg => W.Prof.Mass_Kg));
         if W.Evaluated and then W.Stab.State in Slow | Refuse and then Old in Stable | Warn then
            W.Near_Tip := W.Near_Tip + 1;
         end if;
      end;
      W.Patch_Now := Patch_At (Seed, W.X, W.Y);
      W.Ground := Rainpocket.Drive.Local_Soil (Soil (W.Cfg.Soil), W.Cfg.Moist, W.Patch_Now, W.Loosen_Pc);
      W.Slip_Pm := W.Ground.Slip_Permille + abs W.Stab.Pitch_Pm / 4;
      W.Eval_X := W.X;
      W.Eval_Y := W.Y;
      W.Eval_Head := W.Heading;
      W.Eval_Lift := W.Lift;
      W.Evaluated := True;
   end Evaluate_Ground;

   procedure Reset (W : out World; C : Config) is
      L : constant Layout := Make_Layout (C.Plot);
   begin
      --  field by field (no whole-record temporary: the world holds ~360 kB of pit arrays)
      W.Cfg := C;
      W.Lay := L;
      W.Prof := Profile (C.Pack);
      W.Ground := Soil (C.Soil);
      W.Ph := Waiting;
      W.Saved := Waiting;
      W.Target := 0;
      W.X := Pit_X (C.Plot, L, 1) - Mm (C.Plot.Pit_Spacing);
      W.Y := Pit_Y (C.Plot, L, 1);
      W.Heading := 0;
      W.Speed := 0;
      W.Lift := Lift_Clear_Mm;
      W.Depth_Um := 0;
      W.Rpm := 0;
      W.Torque := 0;
      W.Power_W := 0;
      W.Current := 0;
      W.Timer_Ms := 0;
      W.Align_Um := 0;
      W.Clear_Ms := 0;
      W.Turn_From := 0;
      W.Go_X := 0;
      W.Go_Y := 0;
      W.Ctl := (others => <>);
      W.Rock := False;
      W.Rng := (if C.Seed = 0 then 1 else C.Seed);
      W.Pack_Used := 0;
      W.Total := 0;
      W.Drill_E := 0;
      W.Drive_E := 0;
      W.Aux_E := 0;
      W.Time_Ms := 0;
      W.Work_Ms := 0;
      W.Done_Pits := 0;
      W.Refused := 0;
      W.Swaps := 0;
      W.Reversals := 0;
      W.Batt := Ok;
      W.Limp := False;
      W.Status := [others => Pending];
      W.Note := [others => Plain];
      W.Off_X := [others => 0];
      W.Off_Y := [others => 0];
      W.Stab := (others => <>);
      W.H_Auger := 0;
      W.H_L := 0;
      W.H_R := 0;
      W.H_C := 0;
      W.Gap := 0;
      W.Patch_Now := Medium;
      W.Evaluated := False;
      W.Eval_X := 0;
      W.Eval_Y := 0;
      W.Eval_Head := 0;
      W.Eval_Lift := 0;
      W.Near_Tip := 0;
      W.Tip_Skips := 0;
      W.Reach_Skips := 0;
      W.Hard_Skips := 0;
      W.Rock_Depth := 0;
      W.Rock_Big := False;
      W.Rock_Struck := False;
      W.Pit_Rev := 0;
      W.Loosen_Pc := 100;
      W.Strike_Rpm := 0;
      W.Shift_Pending := False;
      W.Shifted_Now := False;
      W.Rocks_Hit := 0;
      W.Shifted := 0;
      W.Skipped := 0;
      W.Ejections := 0;
      W.Contained := 0;
      W.Eject_Range := 0;
      W.Eject_Dir := 0;
      W.Eject_Angle := 0;
      W.Eject_V := 0;
      W.Eject_X := 0;
      W.Eject_Y := 0;
      W.Eject_Max := 0;
      W.Inspect_Left := 0;
      W.Sup_Inside := False;
      W.Interlocks := 0;
      W.IL_Saved := Lowering;
      W.IL_Clear := 0;
      W.Slip_Pm := 0;
      W.Drift_X_Um := 0;
      W.Drift_Y_Um := 0;
      W.Gnss_Ms := 0;
      W.Gn_X := 0;
      W.Gn_Y := 0;
      W.Err_X := 0;
      W.Err_Y := 0;
      W.Pos_Sum := 0;
      W.Pos_Max := 0;
      W.Pos_N := 0;
      W.Sp_Sum := 0;
      W.Sp_Max := 0;
      W.Sp_N := 0;
      declare
         Gx, Gy : Mm;
      begin
         Station (W, Gx, Gy);
         W.Sup_X := Gx;
         W.Sup_Y := Gy;
      end;
      Evaluate_Ground (W);
   end Reset;

   --  Energy (mJ) to drive one mm at cruise speed.
   function Drive_MJ_Per_Mm (W : World) return Energy_MJ is
     (Energy_MJ (Drive_Power (Mass_Kg (W), W.Ground.Crr_Permille, Cruise_Mm_S))
      * 1_000 / Cruise_Mm_S + 1);

   function Need_Return (W : World; Tx, Ty : Mm) return Boolean is
      Trip    : constant Energy_MJ :=
        Energy_MJ (abs (Tx - Swap_X) + abs (Ty - Swap_Y)
                   + abs (W.X - Swap_X) + abs (W.Y - Swap_Y));
      Reserve : constant Energy_MJ :=
        Trip * Drive_MJ_Per_Mm (W) + 3 * MJ_Per_Wh
        + Energy_MJ (W.Prof.Usable_Wh) * MJ_Per_Wh / 50;   --  one pit + 2 %
   begin
      return Usable_Left (W) < Reserve;
   end Need_Return;

   --  Pick the next pending pit (refusing keep-out pits), or finish.
   procedure Next_Pit (W : in out World) is
      C   : Rainpocket.Field.Config renames W.Cfg.Plot;
      Old : constant Pit_Count := W.Target;
      N   : Pit_Count := Old;
   begin
      W.Timer_Ms := 0;
      W.Shifted_Now := False;
      W.Shift_Pending := False;
      W.Pit_Rev := 0;
      loop
         if N >= W.Lay.Count then
            W.Ph := Done;
            W.Speed := 0;
            return;
         end if;
         N := N + 1;
         exit when W.Status (N) = Pending
           and then not In_Keep_Out (C, W.Lay, Pit_X (C, W.Lay, N), Pit_Y (C, W.Lay, N));
         if W.Status (N) = Pending then
            W.Status (N) := Refused;
            W.Refused := W.Refused + 1;
         end if;
      end loop;
      W.Target := N;
      if Need_Return (W, Pit_X (C, W.Lay, N), Pit_Y (C, W.Lay, N)) then
         W.Ph := Returning;
         W.Go_X := Swap_X;
         W.Go_Y := Swap_Y;
      elsif Old > 0 and then Row_Of (W.Lay, N) /= Row_Of (W.Lay, Old) then
         W.Ph := Turning;
         W.Turn_From := W.Y;
      else
         W.Ph := Driving;
      end if;
   end Next_Pit;

   --  Move toward (Tx, Ty) at speed V, X first (or Y first); True on arrival.
   function Travel (W : in out World; Tx, Ty : Mm; V : Natural; Y_First : Boolean) return Boolean is
      Stp : constant Mm := Mm'Max (1, Mm (V * Tick_Ms / 1_000));
      procedure Axis (P : in out Mm; T : Mm; Pos_Deg, Neg_Deg : Integer) is
      begin
         if abs (T - P) <= Stp then
            P := T;
         elsif T > P then
            P := P + Stp;
            W.Heading := Pos_Deg;
         else
            P := P - Stp;
            W.Heading := Neg_Deg;
         end if;
      end Axis;
   begin
      W.Speed := V;
      if Y_First and then W.Y /= Ty then
         Axis (W.Y, Ty, 90, -90);
      elsif W.X /= Tx then
         Axis (W.X, Tx, 0, 180);
      elsif W.Y /= Ty then
         Axis (W.Y, Ty, 90, -90);
      end if;
      return W.X = Tx and then W.Y = Ty;
   end Travel;

   procedure Halt (W : in out World) is
   begin
      W.Speed := 0;
      W.Rpm := 0;
      W.Torque := 0;
      W.Ctl := (W.Ctl with delta Current_Mode => MC.Idle, Command => 0, Fault_Reason => MC.None,
                                 Timer => 0, Stall_Timer => 0);
   end Halt;

   --  Drive speed after limp mode and the tip-over margin.
   function Gate_Speed (W : World; V : Natural) return Natural is
      L : constant Natural := (if W.Limp then V / 2 else V);
   begin
      return (case W.Stab.State is
                 when Stable | Warn => L,
                 when Slow          => L / 2,
                 when Refuse        => L / 4);
   end Gate_Speed;

   --  Electrical power of the hub motors, plus climbing on an up-slope (no regeneration down-slope).
   function Drive_Watts (W : World; Extra_Pc : Natural := 100) return Natural is
      Flat  : constant Natural := Natural (Drive_Power (Mass_Kg (W), Natural'Min (1_000, W.Ground.Crr_Permille),
                                                        Natural'Min (5_000, W.Speed))) * Extra_Pc / 100;
      Climb : constant Long_Long_Integer :=
        (if W.Heading in 0 | 180 and then W.Stab.Pitch_Pm < 0
         then Long_Long_Integer (Mass_Kg (W)) * 981 * Long_Long_Integer (W.Speed)
              * Long_Long_Integer (-W.Stab.Pitch_Pm) / 70_000_000
         else 0);
   begin
      return Flat + Natural (Long_Long_Integer'Min (20_000, Climb));
   end Drive_Watts;

   --  Wheel-slip drift and GNSS: error between where the machine is and where it believes it is.
   procedure Track_Position (W : in out World; Moved_Mm : Natural) is
      Dir : constant Integer := (if W.Heading = 180 then -1 else 1);
   begin
      if Moved_Mm > 0 and then W.Heading in 0 | 180 then
         --  encoders over-read by the slip: the machine stops short of the grid point
         W.Drift_X_Um := Clamp (W.Drift_X_Um - Dir * Moved_Mm * W.Slip_Pm, -20_000_000, 20_000_000);
         --  side slope: it crabs downhill (+Roll = left, i.e. +Y at heading 0)
         W.Drift_Y_Um := Clamp (W.Drift_Y_Um + Dir * Moved_Mm * W.Stab.Roll_Pm / 20, -20_000_000, 20_000_000);
      end if;
      if W.Cfg.Gnss then
         W.Gnss_Ms := W.Gnss_Ms + Tick_Ms;
         if W.Gnss_Ms >= Gnss_Period_Ms then
            W.Gnss_Ms := 0;
            W.Drift_X_Um := 0;
            W.Drift_Y_Um := 0;
            W.Gn_X := Next_Random (W.Rng) * (2 * Gnss_Noise_Mm + 1) / 1_000 - Gnss_Noise_Mm;
            W.Gn_Y := Next_Random (W.Rng) * (2 * Gnss_Noise_Mm + 1) / 1_000 - Gnss_Noise_Mm;
         end if;
      else
         W.Gn_X := 0;
         W.Gn_Y := 0;
      end if;
      W.Err_X := Clamp (W.Gn_X + W.Drift_X_Um / 1_000, -29_000, 29_000);
      W.Err_Y := Clamp (W.Gn_Y + W.Drift_Y_Um / 1_000, -29_000, 29_000);
   end Track_Position;

   procedure Move_Supervisor (W : in out World; I : Inputs) is
      Gx, Gy : Mm;
      C : constant Integer := Cos_Pm (W.Heading);
      S : constant Integer := Sin_Pm (W.Heading);
      procedure Toward (P : in out Mm; G : Mm) is
      begin
         if abs (G - P) <= Sup_Mm_Per_Tick then
            P := G;
         elsif G > P then
            P := P + Sup_Mm_Per_Tick;
         else
            P := P - Sup_Mm_Per_Tick;
         end if;
      end Toward;
   begin
      if W.Inspect_Left > 0 then
         W.Inspect_Left := W.Inspect_Left - Integer'Min (W.Inspect_Left, Tick_Ms);
      end if;
      if I.Sup_In then
         Gx := W.X + Mm (300 * S / 1_000);
         Gy := W.Y - Mm (300 * C / 1_000);
      elsif W.Inspect_Left > 0 then
         Gx := W.X + Mm (Inspect_Mm * S / 1_000);
         Gy := W.Y - Mm (Inspect_Mm * C / 1_000);
      else
         Station (W, Gx, Gy);
      end if;
      Toward (W.Sup_X, Gx);
      Toward (W.Sup_Y, Gy);
      declare
         Dx : constant Long_Long_Integer := Long_Long_Integer (W.Sup_X - (W.X + Mm (W.Err_X)));
         Dy : constant Long_Long_Integer := Long_Long_Integer (W.Sup_Y - (W.Y + Mm (W.Err_Y)));
         R  : constant Long_Long_Integer := Long_Long_Integer (Danger_Mm (W));
      begin
         W.Sup_Inside := Dx * Dx + Dy * Dy < R * R;
      end;
   end Move_Supervisor;

   --  A small stone freed by the flights: thrown out of the shroud, or held by the skirt.
   procedure Eject (W : in out World) is
      V  : Natural := W.Strike_Rpm * 10_472 / 1_000;          --  tip speed, mm/s (0.1 m radius)
   begin
      V := V * (500 + Next_Random (W.Rng) / 2) / 1_000;        --  50 .. 100 % of tip speed
      if W.Cfg.Skirt then
         if Next_Random (W.Rng) < 750 then
            W.Contained := W.Contained + 1;
            return;
         end if;
         V := V / 2;                                           --  over the skirt, slowed
      end if;
      W.Eject_Angle := 10 + Next_Random (W.Rng) / 20;          --  10 .. 59 deg
      W.Eject_Range := Natural (Long_Long_Integer (V) * Long_Long_Integer (V) / 9_810
                                * Long_Long_Integer (Sin_Pm (2 * W.Eject_Angle)) / 1_000);
      W.Eject_Dir := Next_Random (W.Rng) * 360 / 1_000;
      W.Eject_V := V;
      W.Eject_X := W.X + Mm (W.Err_X);
      W.Eject_Y := W.Y + Mm (W.Err_Y);
      W.Ejections := W.Ejections + 1;
      W.Eject_Max := Natural'Max (W.Eject_Max, W.Eject_Range);
   end Eject;

   procedure Skip_Pit (W : in out World; Why : Pit_Note) is
   begin
      if W.Target > 0 and then W.Status (W.Target) = Pending then
         W.Status (W.Target) := Refused;
         W.Note (W.Target) := Why;
         W.Refused := W.Refused + 1;
      end if;
   end Skip_Pit;

   --  Bookkeeping when a pit is finished: position and spacing error.
   procedure Pit_Done (W : in out World) is
      C : Rainpocket.Field.Config renames W.Cfg.Plot;
      T : constant Pit_Index := W.Target;
      E : constant Natural := Natural (Isqrt (Long_Long_Integer (W.Off_X (T)) ** 2
                                              + Long_Long_Integer (W.Off_Y (T)) ** 2));
   begin
      if W.Note (T) /= Shifted_Pit then
         W.Pos_Sum := Long_Long_Integer'Min (2 ** 50, W.Pos_Sum + Long_Long_Integer (E));
         W.Pos_Max := Natural'Max (W.Pos_Max, E);
         W.Pos_N := W.Pos_N + 1;
         if T > 1 and then Row_Of (W.Lay, T) = Row_Of (W.Lay, T - 1)
           and then W.Status (T - 1) = Drilled and then W.Note (T - 1) /= Shifted_Pit
         then
            declare
               Dx : constant Long_Long_Integer :=
                 Long_Long_Integer (Pit_X (C, W.Lay, T)) + Long_Long_Integer (W.Off_X (T))
                 - Long_Long_Integer (Pit_X (C, W.Lay, T - 1)) - Long_Long_Integer (W.Off_X (T - 1));
               Dy : constant Long_Long_Integer :=
                 Long_Long_Integer (W.Off_Y (T)) - Long_Long_Integer (W.Off_Y (T - 1));
               D  : constant Long_Long_Integer := Isqrt (Dx * Dx + Dy * Dy);
               Se : constant Natural := Natural (Long_Long_Integer'Min (1_000_000, abs (D - Long_Long_Integer (C.Pit_Spacing))));
            begin
               W.Sp_Sum := Long_Long_Integer'Min (2 ** 50, W.Sp_Sum + Long_Long_Integer (Se));
               W.Sp_Max := Natural'Max (W.Sp_Max, Se);
               W.Sp_N := W.Sp_N + 1;
            end;
         end if;
      end if;
   end Pit_Done;

   procedure Step (W : in out World; I : Inputs) is
      C        : Rainpocket.Field.Config renames W.Cfg.Plot;
      Drive_W  : Natural := 0;
      Drill_W  : Natural := 0;
      Aux_W    : Natural := Idle_Power_W;
      Volts    : Millivolts;
      Arrived  : Boolean;
      Limit_W  : Natural;
      X0       : constant Mm := W.X;
      Y0       : constant Mm := W.Y;
   begin
      W.Time_Ms := W.Time_Ms + Tick_Ms;
      W.Speed := 0;
      W.Rpm := 0;
      W.Torque := 0;

      --  ground under the machine (re-evaluated after 50 mm, a turn or a lift change)
      if not W.Evaluated or else abs (W.X - W.Eval_X) + abs (W.Y - W.Eval_Y) >= 50
        or else W.Heading /= W.Eval_Head or else abs (W.Lift - W.Eval_Lift) >= 50
      then
         Evaluate_Ground (W);
      end if;
      Move_Supervisor (W, I);

      --  pack state from the open-circuit voltage (stand-in for a filtered reading)
      W.Batt := Classify ((Voltage => Open_Circuit (W.Prof, Left_Permille (W)),
                           Current => Milliamps (Integer'Max (-200_000, Integer'Min (200_000, W.Current))),
                           Temperature => 300), W.Prof.Lim);
      W.Limp := W.Batt = Low;
      Limit_W := (if W.Limp then Auger_Power_Limit_W / 2 else Auger_Power_Limit_W);

      --  1. stop button (latched until Reset)
      if I.Stop_Button and then W.Ph not in Stopped | Fault | Done then
         if W.Ph not in Obstacle | Interlock then
            W.Saved := W.Ph;
         elsif W.Ph = Interlock then
            W.Saved := W.IL_Saved;
         end if;
         W.Ph := Stopped;
      end if;
      --  2. fatal battery
      if Is_Fatal (W.Batt) and then W.Ph not in Fault | Done | Swapping then
         W.Ph := Fault;
      end if;
      --  3. bumper
      if I.Bumper and then W.Ph in Moving_Phase then
         W.Saved := W.Ph;
         W.Ph := Obstacle;
         W.Clear_Ms := 0;
      end if;
      --  4. ejection interlock: supervisor inside the danger zone while the auger may turn
      if W.Sup_Inside and then W.Ph in Lowering | Drilling then
         W.IL_Saved := W.Ph;
         W.Ph := Interlock;
         W.IL_Clear := 0;
         W.Interlocks := W.Interlocks + 1;
      end if;

      case W.Ph is
         when Waiting =>
            if I.Run and then not I.Stop_Button then
               Next_Pit (W);
            end if;

         when Stopped | Fault =>
            Halt (W);
            if I.Reset and then not I.Stop_Button and then not Is_Fatal (W.Batt) then
               if W.Ph = Fault and then W.Target > 0 and then W.Status (W.Target) = Pending then
                  --  the operator skips a pit the auger could not finish
                  W.Status (W.Target) := Refused;
                  W.Refused := W.Refused + 1;
               end if;
               --  never resume with the auger in the ground: lift first
               W.Ph := (if W.Ph = Fault or else W.Saved in Auger_In_Ground then Lifting else W.Saved);
               W.Timer_Ms := 0;
            end if;

         when Obstacle =>
            if I.Bumper then
               W.Clear_Ms := 0;
            else
               W.Clear_Ms := W.Clear_Ms + Tick_Ms;
               if W.Clear_Ms >= Clear_Ms then
                  W.Ph := W.Saved;
               end if;
            end if;

         when Interlock =>
            Halt (W);
            if W.Sup_Inside then
               W.IL_Clear := 0;
            else
               W.IL_Clear := W.IL_Clear + Tick_Ms;
               if W.IL_Clear >= Interlock_Clear_Ms then
                  --  re-arm the motor controller (trigger released), then carry on where it stopped
                  MC.Step (W.Ctl, (Dead_Man => True, Trigger => False, Battery => W.Batt, others => <>),
                           MC.Default_Config);
                  W.Ph := W.IL_Saved;
               end if;
            end if;

         when Driving | Approach =>
            declare
               Tx   : constant Mm := Pit_X (C, W.Lay, W.Target);
               Dist : constant Mm := abs (Tx - W.X);
               V    : constant Natural := Gate_Speed (W, (if Dist > Approach_Zone then Cruise_Mm_S else Approach_Mm_S));
            begin
               W.Ph := (if Dist > Approach_Zone then Driving else Approach);
               Arrived := Travel (W, Tx, W.Y, Natural'Max (20, V), False);
               Drive_W := Drive_Watts (W);
               if Arrived then
                  W.Ph := Settling;
                  W.Timer_Ms := 0;
               end if;
            end;

         when Shifting =>
            Arrived := Travel (W, W.Go_X, W.Y, Natural'Max (20, Gate_Speed (W, Approach_Mm_S)), False);
            Drive_W := Drive_Watts (W);
            if Arrived then
               W.Ph := Settling;
               W.Timer_Ms := 0;
            end if;

         when Turning =>
            declare
               Ty : constant Mm := Pit_Y (C, W.Lay, W.Target);
               Span : constant Mm := Mm'Max (1, abs (Ty - W.Turn_From));
               Forward : constant Boolean := Row_Of (W.Lay, W.Target) mod 2 = 0;
            begin
               Arrived := Travel (W, Pit_X (C, W.Lay, W.Target), Ty, Natural'Max (20, Gate_Speed (W, Turn_Mm_S)), True);
               --  display heading sweeps through 90 while crossing to the next row
               W.Heading := Integer (Mm (if Forward then 180 else 0)
                 + (if Forward then -1 else 1) * Mm (180) * abs (W.Y - W.Turn_From) / Span);
               Drive_W := Drive_Watts (W, 150);
               if Arrived then
                  W.Heading := (if Forward then 0 else 180);
                  W.Ph := Settling;
                  W.Timer_Ms := 0;
                  if not W.Cfg.Gnss then   --  encoders only: reset at the headland marker
                     W.Drift_X_Um := 0;
                     W.Drift_Y_Um := 0;
                  end if;
               end if;
            end;

         when Settling =>
            W.Timer_Ms := W.Timer_Ms + Tick_Ms;
            if W.Timer_Ms >= Settle_Ms then
               W.Timer_Ms := 0;
               Evaluate_Ground (W);
               if W.Stab.State = Refuse then
                  Skip_Pit (W, Slope_Skip);          --  too steep to stand here with the auger down
                  W.Tip_Skips := W.Tip_Skips + 1;
                  W.Ph := Ready;
               elsif W.Gap > Gap_Max_Mm or else W.Gap < Gap_Min_Mm then
                  Skip_Pit (W, Reach_Skip);          --  ground out of the lift's reach
                  W.Reach_Skips := W.Reach_Skips + 1;
                  W.Ph := Ready;
               else
                  W.Lift := Lift_Clear_Mm + W.Gap;   --  tip height above the local surface
                  W.Ph := Aligning;
                  W.Align_Um := Next_Random (W.Rng) * Align_Max_Mm;   --  0 .. 20 mm in um
               end if;
            end if;

         when Aligning =>
            Aux_W := Aux_W + Lift_Power_W / 2;
            W.Timer_Ms := W.Timer_Ms + Tick_Ms;
            if W.Timer_Ms > Align_Min_Ms then
               W.Align_Um := Integer'Max (0, W.Align_Um - Align_Mm_S * Tick_Ms);
            end if;
            if W.Timer_Ms > Align_Min_Ms and then W.Align_Um = 0 then
               W.Ph := Lowering;
               W.Timer_Ms := 0;
               --  the drilled centre: the carriage removed the stopping error, not the estimate error
               W.Off_X (W.Target) := Off_Mm (Clamp (Integer (W.X - Pit_X (C, W.Lay, W.Target)) + W.Err_X, -30_000, 30_000));
               W.Off_Y (W.Target) := Off_Mm (Clamp (Integer (W.Y - Pit_Y (C, W.Lay, W.Target)) + W.Err_Y, -30_000, 30_000));
               W.Loosen_Pc := 100;
               W.Ground := Rainpocket.Drive.Local_Soil (Soil (W.Cfg.Soil), W.Cfg.Moist, W.Patch_Now, 100);
               if Next_Random (W.Rng) < Inspect_Permille then
                  W.Inspect_Left := Inspect_Ms;     --  the supervisor steps in to look at the pit
               end if;
            end if;

         when Ready =>
            W.Timer_Ms := W.Timer_Ms + Tick_Ms;
            if W.Timer_Ms >= Ready_Ms then
               Next_Pit (W);
            end if;

         when Lowering =>
            Aux_W := Aux_W + Lift_Power_W;
            W.Lift := Integer'Max (0, W.Lift - Lower_Mm_S * Tick_Ms / 1_000);
            MC.Step (W.Ctl, (Dead_Man => True, Trigger => False, Battery => W.Batt, others => <>),
                     MC.Default_Config);
            if W.Lift = 0 then
               W.Ph := Drilling;
               W.Depth_Um := 0;
               W.Rock_Struck := False;
               declare
                  Px : constant Mm := W.X + Mm (W.Err_X);
                  Py : constant Mm := W.Y + Mm (W.Err_Y);
                  S  : Stone := Find_Stone (W.Cfg.Seed, Stone_Permille (W), Px, Py,
                                            Natural (C.Pit_Diameter) / 2, Natural (C.Depth_Cap));
               begin
                  if W.Cfg.Demo_Rocks and then not W.Shifted_Now then
                     if W.Target = 2 then
                        S := (Exists => True, X => Px, Y => Py, Depth => 60, Size => 50);
                     elsif W.Target = 3 then
                        S := (Exists => True, X => Px, Y => Py, Depth => 90, Size => 110);
                     end if;
                  end if;
                  if W.Cfg.Demo_Rocks and then W.Target = 4 then
                     S := (Exists => True, X => Px, Y => Py, Depth => 70, Size => 120);
                  end if;
                  W.Rock := S.Exists;
                  W.Rock_Depth := S.Depth;
                  W.Rock_Big := S.Size >= Big_Stone_Mm;
               end;
            end if;

         when Drilling =>
            declare
               Before : constant MC.Mode := W.Ctl.Current_Mode;
               Holes  : constant Rainpocket.Types.Hole_Count := W.Ctl.Holes;
               Depth  : constant Natural := W.Depth_Um / 1_000;
               Duty   : constant Integer := Integer (W.Ctl.Command);
               On_Rock : constant Boolean := W.Rock and then Depth >= W.Rock_Depth;
               Shaft  : Natural := 0;
               Motor_Ma : Integer := 0;
            begin
               Aux_W := Aux_W + Lift_Power_W / 2;   --  lift actuator follows the feed
               if Duty > 0 then
                  if On_Rock and then not W.Rock_Struck then
                     W.Rock_Struck := True;
                     W.Rocks_Hit := W.Rocks_Hit + 1;
                     W.Strike_Rpm := Auger_Rpm (Auger_Torque (W.Ground, Depth, False), Duty, Limit_W);
                  end if;
                  W.Torque := Auger_Torque (W.Ground, Depth, On_Rock);
                  W.Rpm := Auger_Rpm (W.Torque, Duty, Limit_W);
                  if W.Rpm = 0 then
                     Drill_W := 250;            --  stalled at the current limit: mostly heat
                     Motor_Ma := 55_000;
                  else
                     Shaft := Shaft_Power (W.Torque, W.Rpm);
                     Drill_W := Shaft * 100 / Auger_Efficiency_Pc + Auger_Fixed_Loss_W;
                     Motor_Ma := Drill_W * 1_000 / 50;
                     W.Depth_Um := W.Depth_Um + W.Rpm * Feed_Mm_Per_Rev * 1_000 / 6_000;
                  end if;
               elsif Duty < 0 then
                  W.Torque := W.Ground.Base_Torque * 3 / 10;
                  W.Rpm := -100;
                  Drill_W := Shaft_Power (W.Torque, 100) * 100 / Auger_Efficiency_Pc + Auger_Fixed_Loss_W;
                  Motor_Ma := -(Drill_W * 1_000 / 50);
               end if;
               W.Lift := -(W.Depth_Um / 1_000);
               MC.Step (W.Ctl,
                        (Dead_Man      => True,
                         Trigger       => True,
                         Reset         => False,
                         Depth_Reached => W.Depth_Um / 1_000 >= Natural (C.Depth_Cap),
                         Motor_Current => Milliamps (Motor_Ma),
                         Auger_Speed   => Rpm (W.Rpm),
                         Battery       => W.Batt),
                        MC.Default_Config);
               if Before = MC.Drilling and then W.Ctl.Current_Mode = MC.Reversing then
                  W.Reversals := W.Reversals + 1;
                  W.Loosen_Pc := W.Loosen_Pc * 70 / 100;     --  the crust breaks up a little each time
                  W.Ground := Rainpocket.Drive.Local_Soil (Soil (W.Cfg.Soil), W.Cfg.Moist, W.Patch_Now, W.Loosen_Pc);
                  if On_Rock and then not W.Rock_Big then
                     W.Rock := False;                        --  the flights free a small stone
                     W.Note (W.Target) := Stone_Out;
                     if W.Rock_Depth <= Eject_Depth then
                        Eject (W);
                     end if;
                  elsif On_Rock then
                     W.Pit_Rev := W.Pit_Rev + 1;
                     if W.Pit_Rev >= Shift_After then
                        declare
                           Dir : constant Mm := (if W.Heading = 180 then -1 else 1);
                           Nx  : constant Mm := W.X + Dir * Shift_Mm;
                        begin
                           Halt (W);
                           if not W.Shifted_Now and then Nx > 0 and then Nx < Mm (W.Lay.Side)
                             and then not In_Keep_Out (C, W.Lay, Nx, W.Y)
                           then
                              W.Shift_Pending := True;
                              W.Note (W.Target) := Shifted_Pit;
                              W.Shifted := W.Shifted + 1;
                              W.Go_X := Nx;
                           else
                              Skip_Pit (W, Stone_Skip);
                              W.Skipped := W.Skipped + 1;
                           end if;
                           W.Rock := False;
                           W.Ph := Lifting;
                           W.Timer_Ms := 0;
                        end;
                     end if;
                  end if;
               end if;
               if W.Ph = Drilling then
                  if W.Ctl.Holes > Holes then
                     W.Status (W.Target) := Drilled;
                     W.Done_Pits := W.Done_Pits + 1;
                     Pit_Done (W);
                     W.Ph := Lifting;
                     W.Timer_Ms := 0;
                  elsif W.Ctl.Current_Mode = MC.Fault then
                     if W.Ctl.Fault_Reason = MC.Battery_Fault then
                        W.Ph := Fault;
                     else
                        --  stall retries or timeout without a stone: soil too hard here, skip
                        Halt (W);
                        Skip_Pit (W, Hard_Skip);
                        W.Hard_Skips := W.Hard_Skips + 1;
                        W.Ph := Lifting;
                        W.Timer_Ms := 0;
                     end if;
                  end if;
               end if;
            end;

         when Lifting =>
            Aux_W := Aux_W + Lift_Power_W;
            W.Lift := Integer'Min (Lift_Clear_Mm, W.Lift + Raise_Mm_S * Tick_Ms / 1_000);
            if W.Ctl.Current_Mode /= MC.Idle then
               Halt (W);
            end if;
            if W.Lift = Lift_Clear_Mm then
               W.Depth_Um := 0;
               if W.Target > 0 and then W.Status (W.Target) = Pending then
                  if W.Shift_Pending then
                     W.Shift_Pending := False;
                     W.Shifted_Now := True;
                     W.Pit_Rev := 0;
                     W.Ph := Shifting;      --  move 100 mm along the row and try again
                  else
                     W.Ph := Settling;      --  interrupted pit: drill it again
                  end if;
                  W.Timer_Ms := 0;
               else
                  W.Ph := Ready;
                  W.Timer_Ms := 0;
               end if;
            end if;

         when Returning =>
            Arrived := Travel (W, W.Go_X, W.Go_Y, Natural'Max (20, Gate_Speed (W, Cruise_Mm_S)), False);
            Drive_W := Drive_Watts (W);
            if Arrived then
               W.Ph := Swapping;
               W.Timer_Ms := 0;
            end if;

         when Swapping =>
            W.Timer_Ms := W.Timer_Ms + Tick_Ms;
            if W.Timer_Ms >= W.Prof.Swap_Seconds * 1_000 then
               W.Pack_Used := 0;
               W.Swaps := W.Swaps + 1;
               W.Ph := Resuming;
               W.Timer_Ms := 0;
            end if;

         when Resuming =>
            Arrived := Travel (W, Pit_X (C, W.Lay, W.Target), Pit_Y (C, W.Lay, W.Target),
                               Natural'Max (20, Gate_Speed (W, Cruise_Mm_S)), True);
            Drive_W := Drive_Watts (W);
            if Arrived then
               W.Heading := (if Row_Of (W.Lay, W.Target) mod 2 = 0 then 0 else 180);
               W.Ph := Settling;
               W.Timer_Ms := 0;
               if not W.Cfg.Gnss then
                  W.Drift_X_Um := 0;
                  W.Drift_Y_Um := 0;
               end if;
            end if;

         when Done =>
            null;
      end case;

      if W.Ph in Stopped | Obstacle | Fault | Interlock then
         W.Speed := 0;
         W.Ctl.Command := 0;
         if W.Ph /= Obstacle then
            W.Rpm := 0;
         end if;
      end if;
      if W.Ph not in Swapping | Stopped | Obstacle | Fault | Waiting | Done then
         W.Work_Ms := W.Work_Ms + Tick_Ms;
      end if;
      Track_Position (W, Natural (abs (W.X - X0) + abs (W.Y - Y0)));

      --  energy bookkeeping (no draw while the pack is out)
      if W.Ph = Swapping then
         Aux_W := 0;
      end if;
      W.Power_W := Drive_W + Drill_W + Aux_W;
      Volts := Under_Load (W.Prof, Left_Permille (W), Milliamps (W.Power_W * 1_000 / 50));
      W.Current := (if Volts = 0 then 0 else Integer (Long_Long_Integer (W.Power_W) * 1_000_000 / Long_Long_Integer (Volts)));
      W.Pack_Used := W.Pack_Used + Energy_MJ (W.Power_W) * Tick_Ms;
      W.Total     := W.Total + Energy_MJ (W.Power_W) * Tick_Ms;
      W.Drill_E   := W.Drill_E + Energy_MJ (Drill_W) * Tick_Ms;
      W.Drive_E   := W.Drive_E + Energy_MJ (Drive_W) * Tick_Ms;
      W.Aux_E     := W.Aux_E + Energy_MJ (Aux_W) * Tick_Ms;
   end Step;

end Rainpocket.Autonomy;
