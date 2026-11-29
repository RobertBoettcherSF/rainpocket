package body Rainpocket.Battery is

   function Classify (R : Pack_Reading; L : Limits) return Battery_Status is
   begin
      if R.Temperature > L.Max_Temp then
         return Over_Temperature;
      elsif R.Temperature < L.Min_Temp then
         return Under_Temperature;
      elsif abs R.Current > L.Max_Current then
         return Over_Current;
      elsif R.Voltage > L.Max_Voltage then
         return Over_Voltage;
      elsif R.Voltage <= L.Empty_Voltage then
         return Empty;
      elsif R.Voltage <= L.Low_Voltage then
         return Low;
      else
         return Ok;
      end if;
   end Classify;

   function Profile (C : Chemistry) return Pack_Profile is
   begin
      case C is
         when LFP_100Ah =>   --  16s LiFePO4, 51.2 V x 100 Ah
            return (Nominal_Wh => 5_120, Usable_Wh => 4_352, Mass_Kg => 45, Swap_Seconds => 120,
                    V_Empty => 48_000, V_Full => 53_400, Internal_Mohm => 40,
                    Lim => (Empty_Voltage => 48_000, Low_Voltage => 48_810, Max_Voltage => 58_400,
                            Max_Current => 100_000, Min_Temp => -100, Max_Temp => 550));
         when LFP_50Ah =>
            return (Nominal_Wh => 2_560, Usable_Wh => 2_176, Mass_Kg => 25, Swap_Seconds => 90,
                    V_Empty => 48_000, V_Full => 53_400, Internal_Mohm => 70,
                    Lim => (Empty_Voltage => 48_000, Low_Voltage => 48_810, Max_Voltage => 58_400,
                            Max_Current => 100_000, Min_Temp => -100, Max_Temp => 550));
         when Lead_Acid_4x12V_60Ah =>   --  4 car batteries in series, 50 % depth of discharge
            return (Nominal_Wh => 2_880, Usable_Wh => 1_440, Mass_Kg => 64, Swap_Seconds => 300,
                    V_Empty => 48_400, V_Full => 51_000, Internal_Mohm => 80,
                    Lim => (Empty_Voltage => 48_400, Low_Voltage => 48_790, Max_Voltage => 58_000,
                            Max_Current => 80_000, Min_Temp => -200, Max_Temp => 550));
      end case;
   end Profile;

   function Open_Circuit (P : Pack_Profile; Left : Permille) return Millivolts is
     (P.V_Empty + Millivolts ((Integer (P.V_Full - P.V_Empty) * Integer (Left)) / 1_000));

   function Under_Load (P : Pack_Profile; Left : Permille; Current : Milliamps)
     return Millivolts
   is
      Oc   : constant Millivolts := Open_Circuit (P, Left);
      Drop : constant Long_Long_Integer :=
        Long_Long_Integer (abs Current) * Long_Long_Integer (P.Internal_Mohm) / 1_000;
   begin
      if Current <= 0 then
         return Oc;
      elsif Drop >= Long_Long_Integer (Oc) then
         return 0;
      else
         return Oc - Millivolts (Drop);
      end if;
   end Under_Load;

end Rainpocket.Battery;
