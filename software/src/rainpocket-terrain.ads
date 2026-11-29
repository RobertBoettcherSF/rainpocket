--  Seeded ground model (v0.4): heightfield, soil patches, stones, and the
--  static tip-over margin of the machine on that ground. Integer only,
--  deterministic for a given seed, no state: the same call gives the same
--  answer natively and in the browser. All lengths in mm. ESTIMATES.
with Interfaces;
with Rainpocket.Field; use Rainpocket.Field;

package Rainpocket.Terrain with Pure is

   type Roughness is range 0 .. 3;
   --  0 flat, 1 gentle (slopes <= ~2.5 deg), 2 rough (bumps, furrows, ruts,
   --  <= ~5 deg), 3 steep (<= ~8 deg on the coarse relief, bumps on top)
   type Moisture is (Dry, Normal, Wet);
   type Patch is (Soft, Medium, Hard);

   subtype Seed_Type is Interfaces.Unsigned_32;

   function Hash (Seed : Seed_Type; I, J : Integer) return Natural
     with Post => Hash'Result < 1_000;
   --  Uniform 0 .. 999 per lattice cell.

   function Height (Seed : Seed_Type; R : Roughness; X, Y : Mm) return Integer
     with Pre => abs X <= 1_000_000 and then abs Y <= 1_000_000,
          Post => abs Height'Result <= 400;
   --  Ground height (mm) at (X, Y); 0 everywhere when R = 0.

   function Patch_At (Seed : Seed_Type; X, Y : Mm) return Patch
     with Pre => abs X <= 1_000_000 and then abs Y <= 1_000_000;
   --  Soft / medium / hard soil patches, about 6 m across.

   --  Stones: at most one per 250 mm lattice cell.
   Stone_Cell_Mm : constant := 250;
   Big_Stone_Mm  : constant := 80;    --  stones this size or larger do not come out
   type Stone is record
      Exists : Boolean := False;
      X, Y   : Mm := 0;               --  centre
      Depth  : Natural := 0;          --  top of the stone below the surface
      Size   : Natural := 0;          --  diameter
   end record;

   function Stone_In_Cell (Seed : Seed_Type; Cell_Permille : Natural; CI, CJ : Integer) return Stone
     with Pre => Cell_Permille <= 1_000 and then abs CI <= 10_000 and then abs CJ <= 10_000;

   function Find_Stone
     (Seed : Seed_Type; Cell_Permille : Natural; X, Y : Mm; Pit_Radius, Max_Depth : Natural)
      return Stone
     with Pre => Cell_Permille <= 1_000 and then abs X <= 1_000_000 and then abs Y <= 1_000_000
                 and then Pit_Radius <= 500 and then Max_Depth <= 1_000,
          Post => (if Find_Stone'Result.Exists then Find_Stone'Result.Depth < Max_Depth);
   --  The shallowest stone that the auger (radius Pit_Radius) meets above Max_Depth.

   --  Integer trig: x1000, any whole degree.
   function Cos_Pm (Deg : Integer) return Integer with Post => abs Cos_Pm'Result <= 1_000;
   function Sin_Pm (Deg : Integer) return Integer with Post => abs Sin_Pm'Result <= 1_000;

   --  Static stability. Contacts: two drive wheels on the axle (track apart)
   --  and the rear caster Caster_Mm behind the axle. Body frame: x forward
   --  from the axle toward the auger, z to the left wheel.
   Caster_Mm   : constant := 620;
   Auger_Fwd   : constant := 850;     --  auger axis ahead of the axle
   Warn_Pm     : constant := 210;     --  margin / CoG height below this: warn (~11.9 deg reserve)
   Slow_Pm     : constant := 140;     --  slow to half speed (~8 deg)
   Refuse_Pm   : constant := 90;      --  do not drill, crawl (~5.1 deg)

   type Stab_State is (Stable, Warn, Slow, Refuse);

   type Stab_Input is record
      H_Left, H_Right, H_Caster : Integer := 0;  --  ground heights at the contacts
      Track     : Natural := 600;
      Auger_Z   : Integer := 0;                  --  auger lateral offset in the body frame
      Lift      : Integer := 150;                --  auger tip above the ground
      Pack_Kg   : Natural := 45;
   end record;

   type Stab_Result is record
      Margin   : Integer := 0;     --  mm from the projected CoG to the nearest tipping edge (< 0: tips)
      Cog_H    : Natural := 1;     --  mm above the contact plane
      Reserve  : Integer := 0;     --  Margin / Cog_H x 1000 (tangent of the remaining tip angle)
      Pitch_Pm : Integer := 0;     --  slope along the body, x1000, + = nose down
      Roll_Pm  : Integer := 0;     --  slope across, x1000, + = left side down
      State    : Stab_State := Stable;
   end record;

   function Stability (S : Stab_Input) return Stab_Result
     with Pre => S.Track in 400 .. 2_000 and then abs S.H_Left <= 1_000 and then abs S.H_Right <= 1_000
                 and then abs S.H_Caster <= 1_000 and then abs S.Auger_Z <= 1_000
                 and then abs S.Lift <= 1_000 and then S.Pack_Kg in 1 .. 200,
          Post => Stability'Result.Cog_H > 0;

end Rainpocket.Terrain;
