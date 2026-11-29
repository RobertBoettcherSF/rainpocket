--  Pit grid and drip-line keep-out zones.
--
--  The field is a square of the given area. Pits are visited row by row in a
--  serpentine. Without drip: a square grid at Pit_Spacing. With drip: one
--  lateral drip line every Lateral_Spacing; the machine straddles a lateral
--  (wheels in the gaps) and drills one pit row Pit_Offset beside it. A
--  sub-main pipe (Header) crosses the field at the middle column. Any pit
--  whose edge would come closer than Clearance to a pipe is in a keep-out
--  zone and must be refused. All lengths in mm.
package Rainpocket.Field with Pure is

   type Mm is range -2_000_000 .. 2_000_000;
   subtype Length_Mm is Mm range 0 .. 200_000;

   Max_Pits : constant := 60_000;
   type Pit_Count is range 0 .. Max_Pits;
   subtype Pit_Index is Pit_Count range 1 .. Max_Pits;

   subtype Area_M2 is Integer range 100 .. 20_000;

   type Config is record
      Area            : Area_M2 := 2_023;  --  half an acre
      Pit_Spacing     : Length_Mm range 300 .. 2_000 := 700;
      Drip            : Boolean := False;
      Lateral_Spacing : Length_Mm range 600 .. 2_000 := 1_000;
      Pit_Offset      : Length_Mm range 0 .. 1_000 := 350;
      Clearance       : Length_Mm range 0 .. 500 := 100;
      Pit_Diameter    : Length_Mm range 100 .. 400 := 200;
      Depth_Cap       : Length_Mm range 50 .. 400 := 180;
      Header          : Boolean := True;   --  only used when Drip
   end record;

   type Layout is record
      Side        : Length_Mm := 1_000;
      Margin      : Length_Mm := 500;
      Cols        : Pit_Count := 1;
      Rows        : Pit_Count := 1;
      Row_Spacing : Length_Mm := 700;
      First_Row_Y : Length_Mm := 500;
      Count       : Pit_Count := 1;
   end record
     with Dynamic_Predicate =>
       Layout.Cols >= 1 and then Layout.Rows >= 1
       and then Layout.Count = Layout.Cols * Layout.Rows;

   function Isqrt (N : Long_Long_Integer) return Long_Long_Integer
     with Pre  => N >= 0,
          Post => Isqrt'Result * Isqrt'Result <= N
                  and then (Isqrt'Result + 1) * (Isqrt'Result + 1) > N;

   function Make_Layout (C : Config) return Layout
     with Post => Make_Layout'Result.Count <= Max_Pits;
   --  Rows are dropped if the grid would exceed Max_Pits.

   function Pit_X (C : Config; L : Layout; I : Pit_Index) return Mm
     with Pre => I <= L.Count;
   function Pit_Y (C : Config; L : Layout; I : Pit_Index) return Mm
     with Pre => I <= L.Count;
   function Row_Of (L : Layout; I : Pit_Index) return Pit_Count
     with Pre => I <= L.Count, Post => Row_Of'Result < L.Rows;

   function Lateral_Count (C : Config; L : Layout) return Pit_Count;
   function Lateral_Y (C : Config; K : Pit_Count) return Mm;
   function Header_X (C : Config; L : Layout) return Mm;
   function Has_Header (C : Config) return Boolean is (C.Drip and then C.Header);

   function In_Keep_Out (C : Config; L : Layout; X, Y : Mm) return Boolean;
   --  True if a pit centred at (X, Y) would come closer than Clearance to a pipe.

end Rainpocket.Field;
