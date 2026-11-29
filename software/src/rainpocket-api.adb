with Interfaces;
with Rainpocket.Autonomy; use Rainpocket.Autonomy;
with Rainpocket.Battery;  use Rainpocket.Battery;
with Rainpocket.Drive;    use Rainpocket.Drive;
with Rainpocket.Field;    use Rainpocket.Field;
with Rainpocket.Terrain;  use Rainpocket.Terrain;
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
      Cfg := (Plot => (others => <>), Soil => Crusted, Pack => LFP_100Ah, Seed => 1, others => <>);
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
         when 1  => return Integer (W.X) + W.Err_X;    --  where the machine really is (v0.4)
         when 2  => return Integer (W.Y) + W.Err_Y;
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
         --  v0.4
         when 52 => return W.Stab.Pitch_Pm;
         when 53 => return W.Stab.Roll_Pm;
         when 54 => return W.Stab.Margin;
         when 55 => return W.Stab.Reserve;
         when 56 => return Stab_State'Pos (W.Stab.State);
         when 57 => return W.Near_Tip;
         when 58 => return W.Tip_Skips;
         when 59 => return W.Reach_Skips;
         when 60 => return W.Hard_Skips;
         when 61 => return W.Rocks_Hit;
         when 62 => return W.Shifted;
         when 63 => return W.Skipped;
         when 64 => return W.Ejections;
         when 65 => return W.Contained;
         when 66 => return W.Eject_Range;
         when 67 => return W.Eject_Dir;
         when 68 => return W.Eject_Angle;
         when 69 => return W.Eject_V;
         when 70 => return Integer (W.Eject_X);
         when 71 => return Integer (W.Eject_Y);
         when 72 => return Integer (W.Sup_X);
         when 73 => return Integer (W.Sup_Y);
         when 74 => return (if W.Sup_Inside then 1 else 0);
         when 75 => return W.Interlocks;
         when 76 => return Danger_Mm (W);
         when 77 => return (if W.Pos_N = 0 then 0 else Integer (W.Pos_Sum * 10 / Long_Long_Integer (W.Pos_N)));
         when 78 => return W.Pos_Max;
         when 79 => return (if W.Sp_N = 0 then 0 else Integer (W.Sp_Sum * 10 / Long_Long_Integer (W.Sp_N)));
         when 80 => return W.Sp_Max;
         when 81 => return W.H_Auger;
         when 82 => return W.H_L;
         when 83 => return W.H_R;
         when 84 => return W.H_C;
         when 85 => return W.Gap;
         when 86 => return Patch'Pos (W.Patch_Now);
         when 87 => return Integer (W.Cfg.Rough);
         when 88 => return Moisture'Pos (W.Cfg.Moist);
         when 89 => return (if W.Cfg.Gnss then 1 else 0);
         when 90 => return (if W.Cfg.Skirt then 1 else 0);
         when 91 => return W.Err_X;
         when 92 => return W.Err_Y;
         when 93 => return W.Stab.Cog_H;
         when 94 => return W.Slip_Pm;
         when 95 => return (if W.Rock and then W.Rock_Struck then 1 else 0);
         when 96 => return Integer (W.Ctl.Retries);
         when 97 => return (if W.Target in 1 .. W.Lay.Count then Pit_Note'Pos (W.Note (W.Target)) else 0);
         when 98 => return W.Inspect_Left;
         when 99 => return (if W.Rock then W.Rock_Depth else -1);
         when 100 => return (if W.Shift_Pending then 1 else 0);
         when 101 => return W.Eject_Max;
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
         when 3 => return Integer (W.Off_X (Pit_Index (I)));
         when 4 => return Integer (W.Off_Y (Pit_Index (I)));
         when 5 => return Pit_Note'Pos (W.Note (Pit_Index (I)));
         when others => return -1;
      end case;
   end Rp_Pit;

   function Rp_Lateral_Y (K : Integer) return Integer is
     (if K < 0 or else K >= Integer (Lateral_Count (W.Cfg.Plot, W.Lay)) then -1
      else Integer (Lateral_Y (W.Cfg.Plot, Pit_Count (K))));

   function Rp_Set_Option (Key, Value : Integer) return Integer is
   begin
      case Key is
         when 0 =>
            if Value not in 0 .. 3 then
               return 0;
            end if;
            Cfg.Rough := Roughness (Value);
         when 1 =>
            if Value not in 0 .. 2 then
               return 0;
            end if;
            Cfg.Moist := Moisture'Val (Value);
         when 2 => Cfg.Gnss := Value /= 0;
         when 3 =>
            Cfg.Skirt := Value /= 0;
            W.Cfg.Skirt := Cfg.Skirt;     --  live: the skirt can be fitted or removed any time
         when 4 => Cfg.Demo_Rocks := Value /= 0;
         when others => return 0;
      end case;
      return 1;
   end Rp_Set_Option;

   procedure Rp_Set_Sup_In (On : Integer) is
   begin
      Input.Sup_In := On /= 0;
   end Rp_Set_Sup_In;

   function In_Range (V : Integer) return Boolean is (abs V <= 1_000_000);

   function Rp_Terrain (X, Y : Integer) return Integer is
     (if In_Range (X) and then In_Range (Y) then Height (W.Cfg.Seed, W.Cfg.Rough, Mm (X), Mm (Y)) else 0);

   function Rp_Soil_At (X, Y : Integer) return Integer is
     (if In_Range (X) and then In_Range (Y) then Patch'Pos (Patch_At (W.Cfg.Seed, Mm (X), Mm (Y))) else 1);

   function Rp_Stone (CI, CJ, What : Integer) return Integer is
   begin
      if abs CI > 4_000 or else abs CJ > 4_000 then
         return -1;
      end if;
      declare
         S : constant Stone := Stone_In_Cell (W.Cfg.Seed, Stone_Permille (W), CI, CJ);
      begin
         case What is
            when 0 => return (if S.Exists then 1 else 0);
            when 1 => return Integer (S.X);
            when 2 => return Integer (S.Y);
            when 3 => return S.Depth;
            when 4 => return S.Size;
            when others => return -1;
         end case;
      end;
   end Rp_Stone;

end Rainpocket.API;
