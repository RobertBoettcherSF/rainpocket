with Interfaces;
with Rainpocket.Autonomy; use Rainpocket.Autonomy;
with Rainpocket.Battery;  use Rainpocket.Battery;
with Rainpocket.Drive;    use Rainpocket.Drive;
with Rainpocket.Field;    use Rainpocket.Field;
with Rainpocket.Types;
with Rainpocket.Motor_Control;

package body Rainpocket.API is

   W     : World;
   Cfg   : Rainpocket.Autonomy.Config;
   Input : Inputs;

   function X10 (E : Energy_MJ) return Integer is (Integer (E / 360_000));

   function Rp_Version return Integer is (Version_Major * 1_000 + Version_Minor);

   procedure Rp_Init is
   begin
      Cfg := (Plot => (others => <>), Soil => Crusted, Pack => LFP_100Ah, Seed => 1);
      Input := (others => False);
      Reset (W, Cfg);
   end Rp_Init;

   function Rp_Configure (Area_M2, Spacing_Mm, Drip, Lateral_Mm, Soil, Pack, Seed : Integer)
     return Integer is
   begin
      if Area_M2 not in Rainpocket.Field.Area_M2
        or else Spacing_Mm not in 300 .. 2_000
        or else Lateral_Mm not in 600 .. 2_000
        or else Soil not in 0 .. Soil_Kind'Pos (Soil_Kind'Last)
        or else Pack not in 0 .. Chemistry'Pos (Chemistry'Last)
        or else Seed < 0
      then
         return 0;
      end if;
      Cfg.Plot.Area := Area_M2;
      Cfg.Plot.Pit_Spacing := Length_Mm (Spacing_Mm);
      Cfg.Plot.Drip := Drip /= 0;
      Cfg.Plot.Lateral_Spacing := Length_Mm (Lateral_Mm);
      Cfg.Soil := Soil_Kind'Val (Soil);
      Cfg.Pack := Chemistry'Val (Pack);
      Cfg.Seed := Interfaces.Unsigned_32 (Seed mod 2_000_000_000 + 1);
      Input := (others => False);
      Reset (W, Cfg);
      return 1;
   end Rp_Configure;

   procedure Rp_Start is
   begin
      Input.Run := True;
   end Rp_Start;

   procedure Rp_Set_Stop (On : Integer) is
   begin
      Input.Stop_Button := On /= 0;
   end Rp_Set_Stop;

   procedure Rp_Set_Bumper (On : Integer) is
   begin
      Input.Bumper := On /= 0;
   end Rp_Set_Bumper;

   procedure Rp_Press_Reset is
   begin
      Input.Reset := True;
   end Rp_Press_Reset;

   function Rp_Advance (Ms : Integer) return Integer is
      Ticks : constant Integer := Integer'Max (0, Integer'Min (Ms, 600_000)) / Tick_Ms;
      Ran   : Integer := 0;
   begin
      for K in 1 .. Ticks loop
         exit when W.Ph = Done or else W.Time_Ms >= 2 ** 48;
         Step (W, Input);
         Input.Reset := False;
         if W.Ph /= Waiting then
            Input.Run := False;
         end if;
         Ran := Ran + 1;
      end loop;
      return Ran;
   end Rp_Advance;

   function Swaps_Needed return Integer is
      Remaining : constant Long_Long_Integer := Long_Long_Integer (Remaining_Pits (W));
      Per_Pit   : constant Long_Long_Integer :=
        (if W.Done_Pits = 0 then 1_300 * 3_600
         else Long_Long_Integer (W.Total) / Long_Long_Integer (W.Done_Pits));
      Need      : constant Long_Long_Integer := Remaining * Per_Pit;
      Left      : constant Long_Long_Integer := Long_Long_Integer (Usable_Left (W));
      Cap       : constant Long_Long_Integer :=
        Long_Long_Integer (W.Prof.Usable_Wh) * 3_600_000 * 97 / 100;
   begin
      return (if Need <= Left then 0 else Integer ((Need - Left + Cap - 1) / Cap));
   end Swaps_Needed;

   function Eta_S return Integer is
      Per_Pit_Ms : constant Long_Long_Integer :=
        (if W.Done_Pits = 0 then 4_300 else W.Work_Ms / Long_Long_Integer (W.Done_Pits));
   begin
      return Integer ((Long_Long_Integer (Remaining_Pits (W)) * Per_Pit_Ms) / 1_000
                      + Long_Long_Integer (Swaps_Needed * (W.Prof.Swap_Seconds + 60)));
   end Eta_S;

   --  Keys for Rp_Get
   function Rp_Get (Key : Integer) return Integer is
   begin
      case Key is
         when 0  => return Phase'Pos (W.Ph);
         when 1  => return Integer (W.X);
         when 2  => return Integer (W.Y);
         when 3  => return W.Heading;
         when 4  => return W.Speed;
         when 5  => return W.Lift;
         when 6  => return W.Depth_Um / 1_000;
         when 7  => return W.Rpm;
         when 8  => return W.Torque;
         when 9  => return W.Power_W;
         when 10 => return W.Current;
         when 11 => return Integer (Left_Permille (W));
         when 12 => return X10 (Usable_Left (W));
         when 13 => return W.Prof.Usable_Wh;
         when 14 => return X10 (W.Total);
         when 15 => return X10 (W.Drill_E);
         when 16 => return X10 (W.Drive_E);
         when 17 => return X10 (W.Aux_E);
         when 18 => return Integer (W.Time_Ms / 1_000);
         when 19 => return Integer (W.Work_Ms / 1_000);
         when 20 => return Integer (W.Done_Pits);
         when 21 => return Integer (W.Refused);
         when 22 => return Integer (W.Lay.Count);
         when 23 => return Integer (W.Lay.Cols);
         when 24 => return Integer (W.Lay.Rows);
         when 25 => return Integer (W.Lay.Side);
         when 26 => return Integer (W.Target);
         when 27 => return Integer (Lateral_Count (W.Cfg.Plot, W.Lay));
         when 28 => return (if Has_Header (W.Cfg.Plot) then Integer (Header_X (W.Cfg.Plot, W.Lay)) else -1);
         when 29 => return W.Swaps;
         when 30 => return W.Reversals;
         when 31 => return (if W.Limp then 1 else 0);
         when 32 => return Battery_Status'Pos (W.Batt);
         when 33 => return (if W.Done_Pits = 0 then 0 else Integer (W.Total / 36_000 / Energy_MJ (W.Done_Pits)));
         when 34 => return (if W.Time_Ms = 0 then 0
                            else Integer (Long_Long_Integer (W.Done_Pits) * 3_600_000 / W.Time_Ms));
         when 35 => return Eta_S;
         when 36 => return Swaps_Needed;
         when 37 => return Mass_Kg (W);
         when 38 => return Integer (W.Cfg.Plot.Pit_Offset);
         when 39 => return Integer (W.Cfg.Plot.Depth_Cap);
         when 40 => return Swap_X;
         when 41 => return Swap_Y;
         when 42 => return W.Prof.Swap_Seconds;
         when 43 => return Integer (W.Cfg.Plot.Lateral_Spacing);
         when 44 => return (if W.Cfg.Plot.Drip then 1 else 0);
         when 45 => return Rainpocket.Motor_Control.Mode'Pos (W.Ctl.Current_Mode);
         when 46 => return W.Prof.Mass_Kg;
         when 47 => return Integer (W.Cfg.Plot.Clearance);
         when 48 => return Integer (W.Cfg.Plot.Pit_Diameter);
         when 49 => return Integer (Under_Load (W.Prof, Left_Permille (W),
                              Rainpocket.Types.Milliamps (Integer'Max (-200_000, Integer'Min (200_000, W.Current)))));
         when 50 => return W.Align_Um / 1_000;
         when 51 => return W.Timer_Ms;
         when others => return -1;
      end case;
   end Rp_Get;

   function Rp_Pit (I, What : Integer) return Integer is
   begin
      if I < 1 or else I > Integer (W.Lay.Count) then
         return -1;
      end if;
      case What is
         when 0 => return Integer (Pit_X (W.Cfg.Plot, W.Lay, Pit_Index (I)));
         when 1 => return Integer (Pit_Y (W.Cfg.Plot, W.Lay, Pit_Index (I)));
         when 2 => return Pit_Status'Pos (W.Status (Pit_Index (I)));
         when others => return -1;
      end case;
   end Rp_Pit;

   function Rp_Lateral_Y (K : Integer) return Integer is
     (if K < 0 or else K >= Integer (Lateral_Count (W.Cfg.Plot, W.Lay)) then -1
      else Integer (Lateral_Y (W.Cfg.Plot, Pit_Count (K))));

end Rainpocket.API;
