package body Rainpocket.Autonomy is

   use type Interfaces.Unsigned_32;
   use type Rainpocket.Motor_Control.Mode;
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

   procedure Reset (W : out World; C : Config) is
      L : constant Layout := Make_Layout (C.Plot);
   begin
      W := (Cfg => C, Lay => L, Prof => Profile (C.Pack), Ground => Soil (C.Soil),
            Ph => Waiting, Saved => Waiting, Target => 0,
            X => Pit_X (C.Plot, L, 1) - Mm (C.Plot.Pit_Spacing),
            Y => Pit_Y (C.Plot, L, 1), Heading => 0, Speed => 0,
            Lift => Lift_Clear_Mm, Depth_Um => 0, Rpm => 0, Torque => 0, Power_W => 0,
            Current => 0, Timer_Ms => 0, Align_Um => 0, Clear_Ms => 0, Turn_From => 0, Go_X => 0, Go_Y => 0,
            Ctl => (others => <>), Rock => False,
            Rng => (if C.Seed = 0 then 1 else C.Seed),
            Pack_Used => 0, Total => 0, Drill_E => 0, Drive_E => 0, Aux_E => 0,
            Time_Ms => 0, Work_Ms => 0, Done_Pits => 0, Refused => 0, Swaps => 0,
            Reversals => 0, Batt => Ok, Limp => False, Status => [others => Pending]);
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

   procedure Step (W : in out World; I : Inputs) is
      C        : Rainpocket.Field.Config renames W.Cfg.Plot;
      Drive_W  : Natural := 0;
      Drill_W  : Natural := 0;
      Aux_W    : Natural := Idle_Power_W;
      Volts    : Millivolts;
      Arrived  : Boolean;
      Limit_W  : Natural;
   begin
      W.Time_Ms := W.Time_Ms + Tick_Ms;
      W.Speed := 0;
      W.Rpm := 0;
      W.Torque := 0;

      --  pack state from the open-circuit voltage (stand-in for a filtered reading)
      W.Batt := Classify ((Voltage => Open_Circuit (W.Prof, Left_Permille (W)),
                           Current => Milliamps (Integer'Max (-200_000, Integer'Min (200_000, W.Current))),
                           Temperature => 300), W.Prof.Lim);
      W.Limp := W.Batt = Low;
      Limit_W := (if W.Limp then Auger_Power_Limit_W / 2 else Auger_Power_Limit_W);

      --  1. stop button (latched until Reset)
      if I.Stop_Button and then W.Ph not in Stopped | Fault | Done then
         if W.Ph /= Obstacle then
            W.Saved := W.Ph;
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

      case W.Ph is
         when Waiting =>
            if I.Run and then not I.Stop_Button then
               Next_Pit (W);
            end if;

         when Stopped | Fault =>
            Halt (W);
            if I.Reset and then not I.Stop_Button and then not Is_Fatal (W.Batt) then
               if W.Ph = Fault and then W.Target > 0 and then W.Status (W.Target) = Pending then
                  --  the operator skips a pit the auger could not finish (stone, timeout)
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

         when Driving | Approach =>
            declare
               Tx   : constant Mm := Pit_X (C, W.Lay, W.Target);
               Dist : constant Mm := abs (Tx - W.X);
               V    : Natural := (if Dist > Approach_Zone then Cruise_Mm_S else Approach_Mm_S);
            begin
               if W.Limp then
                  V := V / 2;
               end if;
               W.Ph := (if Dist > Approach_Zone then Driving else Approach);
               Arrived := Travel (W, Tx, W.Y, V, False);
               Drive_W := Natural (Drive_Power (Mass_Kg (W), W.Ground.Crr_Permille, W.Speed));
               if Arrived then
                  W.Ph := Settling;
                  W.Timer_Ms := 0;
               end if;
            end;

         when Turning =>
            declare
               Ty : constant Mm := Pit_Y (C, W.Lay, W.Target);
               Span : constant Mm := Mm'Max (1, abs (Ty - W.Turn_From));
               Forward : constant Boolean := Row_Of (W.Lay, W.Target) mod 2 = 0;
            begin
               Arrived := Travel (W, Pit_X (C, W.Lay, W.Target), Ty, Turn_Mm_S, True);
               --  display heading sweeps through 90 while crossing to the next row
               W.Heading := Integer (Mm (if Forward then 180 else 0)
                 + (if Forward then -1 else 1) * Mm (180) * abs (W.Y - W.Turn_From) / Span);
               Drive_W := Natural (Drive_Power (Mass_Kg (W), W.Ground.Crr_Permille, W.Speed)) * 3 / 2;
               if Arrived then
                  W.Heading := (if Forward then 0 else 180);
                  W.Ph := Settling;
                  W.Timer_Ms := 0;
               end if;
            end;

         when Settling =>
            W.Timer_Ms := W.Timer_Ms + Tick_Ms;
            if W.Timer_Ms >= Settle_Ms then
               W.Ph := Aligning;
               W.Timer_Ms := 0;
               W.Align_Um := Next_Random (W.Rng) * Align_Max_Mm;   --  0 .. 20 mm in um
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
               W.Rock := Next_Random (W.Rng) < W.Ground.Rock_Permille;
            end if;

         when Drilling =>
            declare
               Before : constant MC.Mode := W.Ctl.Current_Mode;
               Holes  : constant Rainpocket.Types.Hole_Count := W.Ctl.Holes;
               Depth  : constant Natural := W.Depth_Um / 1_000;
               Duty   : constant Integer := Integer (W.Ctl.Command);
               Shaft  : Natural := 0;
               Motor_Ma : Integer := 0;
            begin
               Aux_W := Aux_W + Lift_Power_W / 2;   --  lift actuator follows the feed
               if Duty > 0 then
                  W.Torque := Auger_Torque (W.Ground, Depth, W.Rock);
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
                  W.Rock := False;   --  stand-in: the stone is freed by one reversal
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
               end if;
               if W.Ctl.Holes > Holes then
                  W.Status (W.Target) := Drilled;
                  W.Done_Pits := W.Done_Pits + 1;
                  W.Ph := Lifting;
                  W.Timer_Ms := 0;
               elsif W.Ctl.Current_Mode = MC.Fault then
                  W.Ph := Fault;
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
                  W.Ph := Settling;   --  interrupted pit: drill it again
                  W.Timer_Ms := 0;
               else
                  W.Ph := Ready;
                  W.Timer_Ms := 0;
               end if;
            end if;

         when Returning =>
            Arrived := Travel (W, W.Go_X, W.Go_Y, Cruise_Mm_S / (if W.Limp then 2 else 1), False);
            Drive_W := Natural (Drive_Power (Mass_Kg (W), W.Ground.Crr_Permille, W.Speed));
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
                               Cruise_Mm_S, True);
            Drive_W := Natural (Drive_Power (Mass_Kg (W), W.Ground.Crr_Permille, W.Speed));
            if Arrived then
               W.Heading := (if Row_Of (W.Lay, W.Target) mod 2 = 0 then 0 else 180);
               W.Ph := Settling;
               W.Timer_Ms := 0;
            end if;

         when Done =>
            null;
      end case;

      if W.Ph in Stopped | Obstacle | Fault then
         W.Speed := 0;
         W.Ctl.Command := 0;
         if W.Ph /= Obstacle then
            W.Rpm := 0;
         end if;
      end if;
      if W.Ph not in Swapping | Stopped | Obstacle | Fault | Waiting | Done then
         W.Work_Ms := W.Work_Ms + Tick_Ms;
      end if;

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
