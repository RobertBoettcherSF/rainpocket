--  Soil presets, hub-motor drive power and auger load model (integer, web-safe).
--  Every constant is an ESTIMATE; see docs/ENERGY.md and docs/MECHANICS.md.
--  Torques are in deci-newton-metres (dNm), power in watts, speed in mm/s.
package Rainpocket.Drive with Pure is

   type Soil_Kind is (Sandy, Crusted, Laterite);

   type Soil_Params is record
      Crr_Permille   : Natural;   --  rolling resistance coefficient x 1000 (small pneumatic wheels)
      Base_Torque    : Natural;   --  auger torque below the crust, dNm
      Crust_Torque   : Natural;   --  extra torque inside the surface crust, dNm
      Crust_Depth    : Natural;   --  mm
      Rock_Permille  : Natural;   --  chance per pit of hitting a stone
   end record;

   function Soil (K : Soil_Kind) return Soil_Params;

   --  Machine constants (estimates; video calibration: ~2.2 kW peak, 1.5-2 s drilling).
   Auger_Power_Limit_W : constant := 2_200;   --  shaft power cap of the auger motor
   Auger_Max_Torque    : constant := 1_500;   --  dNm at the auger; above this the auger stalls
   Auger_Free_Rpm      : constant := 320;     --  at 100 % duty
   Feed_Mm_Per_Rev     : constant := 25;      --  depth per auger revolution (operator-free feed)
   Auger_Efficiency_Pc : constant := 85;      --  motor + two V-belt stages
   Auger_Fixed_Loss_W  : constant := 30;
   Rock_Extra_Torque   : constant := 1_000;   --  dNm added by a stone
   Drive_Efficiency_Pc : constant := 70;      --  hub motors + controller
   Lift_Power_W        : constant := 120;     --  electric lift actuator moving
   Idle_Power_W        : constant := 15;      --  controller, sensors, display
   Machine_Mass_Kg     : constant := 85;      --  without pack

   type Watts is range 0 .. 100_000;

   function Drive_Power (Mass_Kg : Positive; Crr_Permille : Natural; Speed_Mm_S : Natural)
     return Watts
     with Pre => Mass_Kg <= 1_000 and then Crr_Permille <= 1_000 and then Speed_Mm_S <= 5_000;
   --  Electrical power of both hub motors: Crr * m * g * v / efficiency.

   function Auger_Torque (S : Soil_Params; Depth_Mm : Natural; Rock : Boolean) return Natural
     with Pre => S.Base_Torque <= 10_000 and then S.Crust_Torque <= 10_000;

   function Auger_Rpm (Torque_Dnm : Natural; Duty : Natural; Power_Limit_W : Natural) return Natural
     with Pre  => Duty <= 100 and then Power_Limit_W <= 10_000 and then Torque_Dnm <= 100_000,
          Post => Auger_Rpm'Result <= Auger_Free_Rpm;
   --  Free speed scaled by duty, capped by the power limit; 0 when stalled.

   function Shaft_Power (Torque_Dnm : Natural; Rpm : Natural) return Natural
     with Pre => Torque_Dnm <= 100_000 and then Rpm <= 10_000;
   --  watts = torque[Nm] * rpm * 2 pi / 60

end Rainpocket.Drive;
