--  Soil presets, hub-motor drive power and auger load model (integer, web-safe).
--  Every constant is an ESTIMATE; see docs/ENERGY.md and docs/MECHANICS.md.
--  Torques are in deci-newton-metres (dNm), power in watts, speed in mm/s.
with Rainpocket.Terrain;

package Rainpocket.Drive with Pure is

   type Soil_Kind is (Sandy, Crusted, Laterite);

   type Soil_Params is record
      Crr_Permille   : Natural;   --  rolling resistance coefficient x 1000 (small pneumatic wheels)
      Base_Torque    : Natural;   --  auger torque below the crust, dNm
      Crust_Torque   : Natural;   --  extra torque inside the surface crust, dNm
      Crust_Depth    : Natural;   --  mm
      Rock_Permille  : Natural;   --  chance that a 250 mm cell holds a stone (v0.4, Terrain.Stone_In_Cell)
      Slip_Permille  : Natural;   --  wheel slip on level ground: encoders over-read by this much
   end record;

   function Soil (K : Soil_Kind) return Soil_Params;

   --  Machine constants (estimates; video calibration: ~2.2 kW peak, 1.5-2 s drilling).
   Auger_Power_Limit_W : constant := 2_200;   --  shaft power cap of the auger motor
   Auger_Max_Torque    : constant := 1_500;   --  dNm at the auger; above this the auger stalls
   Auger_Free_Rpm      : constant := 320;     --  at 100 % duty
   Feed_Mm_Per_Rev     : constant := 25;      --  depth per auger revolution (operator-free feed)
   Auger_Efficiency_Pc : constant := 85;      --  motor + two V-belt stages
   Auger_Fixed_Loss_W  : constant := 30;
   Rock_Stall_Torque   : constant := 1_700;   --  dNm when the cutter is on a stone: always above Auger_Max_Torque (stall)
   Drive_Efficiency_Pc : constant := 70;      --  hub motors + controller
   Lift_Power_W        : constant := 120;     --  electric lift actuator moving
   Idle_Power_W        : constant := 15;      --  controller, sensors, display
   Machine_Mass_Kg : constant := 95;      --  without pack

   type Watts is range 0 .. 100_000;

   function Drive_Power (Mass_Kg : Positive; Crr_Permille : Natural; Speed_Mm_S : Natural)
     return Watts
     with Pre => Mass_Kg <= 1_000 and then Crr_Permille <= 1_000 and then Speed_Mm_S <= 5_000;
   --  Electrical power of both hub motors: Crr * m * g * v / efficiency.

   function Auger_Torque (S : Soil_Params; Depth_Mm : Natural; Rock : Boolean) return Natural
     with Pre => S.Base_Torque <= 10_000 and then S.Crust_Torque <= 10_000;
   --  A stone under the cutter stalls the auger whatever the soil.

   function Local_Soil (S : Soil_Params; M : Rainpocket.Terrain.Moisture;
                        P : Rainpocket.Terrain.Patch; Loosen_Pc : Natural) return Soil_Params
     with Pre  => S.Base_Torque <= 10_000 and then S.Crust_Torque <= 10_000
                  and then S.Crr_Permille <= 1_000 and then S.Slip_Permille <= 1_000
                  and then Loosen_Pc <= 100,
          Post => Local_Soil'Result.Base_Torque <= 2 * S.Base_Torque
                  and then Local_Soil'Result.Crust_Torque <= 2 * S.Crust_Torque;
   --  v0.4 soil variability: patch (soft / medium / hard) and moisture (dry /
   --  normal / wet) scale torque, rolling resistance and slip. Loosen_Pc
   --  scales the crust after stall reversals (each reversal breaks it up).

   function Auger_Rpm (Torque_Dnm : Natural; Duty : Natural; Power_Limit_W : Natural) return Natural
     with Pre  => Duty <= 100 and then Power_Limit_W <= 10_000 and then Torque_Dnm <= 100_000,
          Post => Auger_Rpm'Result <= Auger_Free_Rpm;
   --  Free speed scaled by duty, capped by the power limit; 0 when stalled.

   function Shaft_Power (Torque_Dnm : Natural; Rpm : Natural) return Natural
     with Pre => Torque_Dnm <= 100_000 and then Rpm <= 10_000;
   --  watts = torque[Nm] * rpm * 2 pi / 60

end Rainpocket.Drive;
