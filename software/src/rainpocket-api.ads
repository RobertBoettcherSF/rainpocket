--  Integer-only host interface for the browser page (D-004). The page calls
--  rp_init first (the wasm has no binder). One world is owned here; the core
--  packages below have no globals. All behaviour lives in Ada; the page only
--  draws, forwards buttons and asks the core to advance simulated time.
--  Energies are in tenths of Wh (x10), lengths in mm, times in s or ms.
package Rainpocket.API is

   Version_Major : constant := 0;
   Version_Minor : constant := 4;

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

   --  v0.4
   function Rp_Set_Option (Key, Value : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_set_option";
   --  0 terrain roughness 0..3, 1 moisture 0 dry / 1 normal / 2 wet, 2 RTK GNSS 0/1,
   --  3 shroud skirt 0/1 (also live), 4 Actions demo stones 0/1. Options other than
   --  the skirt take effect at the next rp_configure. 1 if accepted.
   procedure Rp_Set_Sup_In (On : Integer)
     with Export, Convention => C, External_Name => "rp_set_sup_in";
   --  Supervisor walks up to the auger while On /= 0 (interlock test).
   function Rp_Terrain (X, Y : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_terrain";
   --  Ground height (mm) of the current field at (X, Y) mm.
   function Rp_Soil_At (X, Y : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_soil_at";
   --  Soil patch at (X, Y): 0 soft, 1 medium, 2 hard.
   function Rp_Stone (CI, CJ, What : Integer) return Integer
     with Export, Convention => C, External_Name => "rp_stone";
   --  Stone in lattice cell (CI, CJ) (250 mm cells): What 0 exists, 1 x, 2 y,
   --  3 depth, 4 size (mm). -1 when out of range.

end Rainpocket.API;
