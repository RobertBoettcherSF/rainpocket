--  Battery protection for a LiFePO4 pack (default: 16 cells in series, 51.2 V nominal).
--  All default limits are ESTIMATES from generic LiFePO4 cell practice and must be
--  replaced by the chosen cell/BMS datasheet values (see docs/SPEC.md, TBD items).
with Rainpocket.Types; use Rainpocket.Types;

package Rainpocket.Battery with Pure is

   type Pack_Reading is record
      Voltage     : Millivolts   := 0;
      Current     : Milliamps    := 0;
      Temperature : Deci_Celsius := 250;
   end record;

   type Battery_Status is
     (Ok, Low, Empty, Over_Voltage, Over_Current, Over_Temperature, Under_Temperature);

   --  Low = still usable, controller drops to limp mode. Everything after Low is fatal.
   subtype Usable_Status is Battery_Status range Ok .. Low;

   type Limits is record
      Empty_Voltage : Millivolts;
      Low_Voltage   : Millivolts;
      Max_Voltage   : Millivolts;
      Max_Current   : Milliamps;
      Min_Temp      : Deci_Celsius;
      Max_Temp      : Deci_Celsius;
   end record
     with Dynamic_Predicate =>
       Limits.Empty_Voltage < Limits.Low_Voltage
       and then Limits.Low_Voltage < Limits.Max_Voltage
       and then Limits.Max_Current > 0
       and then Limits.Min_Temp < Limits.Max_Temp;

   --  ESTIMATE: 16s LiFePO4, 2.8 V / 3.0 V / 3.65 V per cell, 60 A, -10 .. 55 degC.
   Default_Limits : constant Limits :=
     (Empty_Voltage => 44_800,
      Low_Voltage   => 48_000,
      Max_Voltage   => 58_400,
      Max_Current   => 60_000,
      Min_Temp      => -100,
      Max_Temp      => 550);

   function Classify (R : Pack_Reading; L : Limits) return Battery_Status
     with Post =>
       (if Classify'Result = Ok then
          R.Voltage > L.Low_Voltage and then R.Voltage <= L.Max_Voltage
          and then abs R.Current <= L.Max_Current
          and then R.Temperature in L.Min_Temp .. L.Max_Temp);

   function Is_Fatal (S : Battery_Status) return Boolean is (S not in Usable_Status);

end Rainpocket.Battery;
