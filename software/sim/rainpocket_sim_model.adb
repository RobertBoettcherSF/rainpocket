with Rainpocket.Battery;       use Rainpocket.Battery;
with Rainpocket.Motor_Control; use Rainpocket.Motor_Control;

package body Rainpocket_Sim_Model is

   Dt : constant Float := 0.01;

   function Run (Holes : Positive; S : Soil; M : Machine) return Result is
      Ctl       : State;
      Inp       : Inputs;
      R         : Result;
      Depth     : Float := 0.0;
      Speed_Rpm : Float := 0.0;   --  auger rpm
      Current_A : Float := 0.0;
      Rock_Left : Boolean := False;
      Pause     : Natural := 0;   --  ticks spent moving to the next pit
      Kt        : constant Float := 60.0 / (2.0 * 3.141_59 * M.Motor_Kv_Rpm_V);  --  Nm/A
      Hole_No   : Natural := 1;
      Limit     : constant Natural := Holes * 3_000;
   begin
      Inp.Dead_Man := True;
      for Tick in 1 .. Limit loop
         --  operator: pull trigger when armed and positioned, release after a hole
         Inp.Trigger := Pause = 0 and then Ctl.Current_Mode in Armed | Drilling | Reversing;
         if Pause > 0 then
            Pause := Pause - 1;
         end if;

         --  plant model for the command applied during the previous tick
         declare
            Duty    : constant Float := Float (Ctl.Command) / 100.0;
            Load_Nm : Float := S.Base_Torque_Nm
              + (if Depth < S.Crust_Depth_Mm then S.Crust_Torque_Nm else 0.0)
              + (if Rock_Left and then Depth >= S.Rock_Depth_Mm then S.Rock_Torque_Nm else 0.0);
            Motor_Nm : Float;
            Volts    : constant Float := abs Duty * M.Pack_Voltage_V;
         begin
            if Duty = 0.0 then
               Speed_Rpm := 0.0;
               Current_A := 0.0;
            else
               if Duty < 0.0 then
                  Load_Nm := S.Base_Torque_Nm * 0.3;  --  reversing out of the cut is light
               end if;
               Motor_Nm  := Load_Nm / (M.Belt_Ratio * M.Drive_Efficiency);
               Current_A := Motor_Nm / Kt;
               if Current_A > M.Current_Limit_A then
                  Current_A := M.Current_Limit_A;
                  Speed_Rpm := 0.0;  --  stalled at the current limit
               else
                  Speed_Rpm := Float'Max (0.0, (Volts - Current_A * M.Winding_Ohm)
                                         * M.Motor_Kv_Rpm_V / M.Belt_Ratio);
               end if;
               R.Energy_Wh := R.Energy_Wh + M.Pack_Voltage_V * abs Duty * Current_A * Dt / 3600.0;
               if Duty > 0.0 then
                  Depth := Float'Min (M.Target_Depth_Mm,
                                      Depth + Speed_Rpm / 60.0 * M.Feed_Mm_Per_Rev * Dt);
               else
                  Rock_Left := False;  --  stand-in: the stone loosens after one reversal
                  Depth := Float'Max (0.0, Depth - 20.0 * Dt);
               end if;
            end if;
         end;

         Inp.Depth_Reached := Depth >= M.Target_Depth_Mm;
         Inp.Motor_Current := Milliamps (Current_A * 1000.0) * (if Ctl.Command < 0 then -1 else 1);
         Inp.Auger_Speed   := Rpm (Float'Min (Speed_Rpm, 4_999.0));
         Inp.Battery       := Classify ((Voltage => Millivolts (M.Pack_Voltage_V * 1000.0),
                                         Current => Inp.Motor_Current, Temperature => 300),
                                        Default_Limits);
         declare
            Before : constant Mode := Ctl.Current_Mode;
            Count  : constant Hole_Count := Ctl.Holes;
         begin
            Step (Ctl, Inp, Default_Config);
            if Before = Drilling and then Ctl.Current_Mode = Reversing then
               R.Reversals := R.Reversals + 1;
            end if;
            if Ctl.Holes > Count then
               Depth     := 0.0;   --  lift auger, walk to next pit (1 s)
               Pause     := 100;
               Hole_No   := Hole_No + 1;
               Rock_Left := S.Rock_Torque_Nm > 0.0 and then Hole_No = 2;
            end if;
         end;
         R.Seconds := Float (Tick) * Dt;
         exit when Ctl.Holes >= Hole_Count (Holes) or else Ctl.Current_Mode = Fault;
      end loop;
      R.Holes       := Ctl.Holes;
      R.Final_Mode  := Ctl.Current_Mode;
      R.Final_Fault := Ctl.Fault_Reason;
      return R;
   end Run;

end Rainpocket_Sim_Model;
