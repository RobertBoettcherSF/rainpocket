--  Integer-only host interface for the browser page (D-004). The page calls
--  rp_init first (the wasm has no binder). One world is owned here; the core
--  packages below have no globals. All behaviour lives in Ada; the page only
--  draws, forwards buttons and asks the core to advance simulated time.
--  Energies are in tenths of Wh (x10), lengths in mm, times in s or ms.
package Rainpocket.API is

   Version_Major : constant := 0;
   Version_Minor : constant := 3;

   function Rp_Version return Integer
     with Export, Convention => C, External_Name => "rp_version";
   procedure Rp_Init
     with Export, Convention => C, External_Name => "rp_init";
   function Rp_Configure (Area_M2, Spacing_Mm, Drip, Lateral_Mm, Soil, Pack, Seed : Integer)
     return Integer
     with Export, Convention => C, External_Name => "rp_configure";
   --  1 if accepted (world reset, Waiting), 0 if a value is out of range.
   procedure Rp_Start
     with Export, Convention => C, External_Name => "rp_start";
   procedure Rp_Set_Stop (On : Integer)
     with Export, Convention => C, External_Name => "rp_set_stop";
   procedure Rp_Set_Bumper (On : Integer)
     with Export, Convention => C, External_Name => "rp_set_bumper";
   procedure Rp_Press_Reset
     with Export, Convention => C, External_Name => "rp_press_reset";
   function Rp_Advance (Ms : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_advance";
   --  Advance simulated time by Ms (10 ms ticks, at most 600 s per call);
   --  returns the ticks run (fewer when the field is done).

   function Rp_Get (Key : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_get";
   --  Scalar state by key; see the Key list in the body. -1 for an unknown key.

   function Rp_Pit (I, What : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_pit";
   --  Pit I (1 .. count): What 0 = x mm, 1 = y mm, 2 = status (0 pending,
   --  1 drilled, 2 refused). -1 when I is out of range.

   function Rp_Lateral_Y (K : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_lateral_y";

end Rainpocket.API;
