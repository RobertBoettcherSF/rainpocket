--  Host simulator: a STAND-IN soil/motor/battery model, not measured data.
--  It exists to exercise the controller (stall, reverse, limp, faults) and to give
--  order-of-magnitude energy figures. Every constant below is an ESTIMATE; see
--  docs/ENERGY.md. Not part of the web-safe core (uses Float).
with Rainpocket.Types; use Rainpocket.Types;
with Rainpocket.Motor_Control;

package Rainpocket_Sim_Model is

   type Soil is record
      Base_Torque_Nm  : Float;  --  auger torque in loose soil
      Crust_Torque_Nm : Float;  --  extra torque in the surface crust
      Crust_Depth_Mm  : Float;
      Rock_Torque_Nm  : Float;  --  extra torque when a stone is hit (0 = none)
      Rock_Depth_Mm   : Float;
   end record;

   --  ESTIMATE: crusted Sahel soil; tune once field torque is measured.
   Crusted : constant Soil :=
     (Base_Torque_Nm  => 25.0, Crust_Torque_Nm => 30.0, Crust_Depth_Mm => 60.0,
      Rock_Torque_Nm  => 0.0,  Rock_Depth_Mm   => 0.0);

   type Machine is record
      Pack_Voltage_V   : Float;  --  48 V nominal system
      Motor_Kv_Rpm_V   : Float;  --  no-load rpm per volt
      Winding_Ohm      : Float;
      Belt_Ratio       : Float;  --  motor rpm / auger rpm (two V-belt stages)
      Drive_Efficiency : Float;
      Current_Limit_A  : Float;
      Feed_Mm_Per_Rev  : Float;  --  depth gained per auger revolution
      Target_Depth_Mm  : Float;
   end record;

   Default_Machine : constant Machine :=
     (Pack_Voltage_V => 51.2, Motor_Kv_Rpm_V => 50.0, Winding_Ohm => 0.08,
      Belt_Ratio => 8.0, Drive_Efficiency => 0.85, Current_Limit_A => 60.0,
      Feed_Mm_Per_Rev => 12.0, Target_Depth_Mm => 200.0);

   type Result is record
      Holes          : Hole_Count := 0;
      Energy_Wh      : Float      := 0.0;
      Seconds        : Float      := 0.0;
      Reversals      : Natural    := 0;
      Final_Mode     : Rainpocket.Motor_Control.Mode := Rainpocket.Motor_Control.Idle;
      Final_Fault    : Rainpocket.Motor_Control.Fault_Code := Rainpocket.Motor_Control.None;
   end record;

   --  Drill Holes pits in soil S with machine M; tick = 10 ms.
   --  When S.Rock_Torque_Nm > 0, hole 2 hits a stone that loosens after one reversal.
   function Run (Holes : Positive; S : Soil; M : Machine) return Result
     with Pre => M.Pack_Voltage_V > 0.0 and then M.Belt_Ratio > 0.0
                 and then M.Drive_Efficiency in 0.1 .. 1.0 and then M.Target_Depth_Mm > 0.0;

end Rainpocket_Sim_Model;
