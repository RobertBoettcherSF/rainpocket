--  Physical quantities as ranged integer types (no floating point in the core).
package Rainpocket.Types with Pure is

   type Millivolts   is range 0 .. 80_000;          --  pack voltage
   type Milliamps    is range -200_000 .. 200_000;  --  + = discharge / forward
   type Deci_Celsius is range -400 .. 1_500;        --  0.1 degC
   type Rpm          is range -5_000 .. 5_000;      --  auger speed, + = drilling
   type Duty_Percent is range -100 .. 100;          --  motor command, - = reverse
   subtype Positive_Duty is Duty_Percent range 1 .. 100;
   type Tick_Count   is range 0 .. 1_000_000;       --  control ticks (10 ms nominal)
   type Hole_Count   is range 0 .. 10_000_000;
   type Retry_Count  is range 0 .. 10;

end Rainpocket.Types;
