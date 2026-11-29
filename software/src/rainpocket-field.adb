package body Rainpocket.Field is

   function Isqrt (N : Long_Long_Integer) return Long_Long_Integer is
      Lo : Long_Long_Integer := 0;
      Hi : Long_Long_Integer := Long_Long_Integer'Min (N, 3_037_000_499) + 1;
      Mid : Long_Long_Integer;
   begin
      --  invariant: Lo*Lo <= N < Hi*Hi
      while Hi - Lo > 1 loop
         Mid := Lo + (Hi - Lo) / 2;
         if Mid * Mid <= N then
            Lo := Mid;
         else
            Hi := Mid;
         end if;
      end loop;
      return Lo;
   end Isqrt;

   function Make_Layout (C : Config) return Layout is
      Side   : constant Length_Mm :=
        Length_Mm (Isqrt (Long_Long_Integer (C.Area) * 1_000_000));
      Margin : constant Length_Mm := 500;
      Usable : constant Length_Mm := Side - 2 * Margin;
      Cols   : constant Pit_Count := Pit_Count (Usable / C.Pit_Spacing + 1);
      Rows   : Pit_Count;
      Row_Sp : Length_Mm;
      First  : Length_Mm;
   begin
      if C.Drip then
         Row_Sp := C.Lateral_Spacing;
         First  := C.Lateral_Spacing / 2 + C.Pit_Offset;
         if First >= Side then
            Rows := 1;
         else
            Rows := Pit_Count'Max (1, Pit_Count ((Side - 1 - First) / Row_Sp + 1));
         end if;
      else
         Row_Sp := C.Pit_Spacing;
         First  := Margin;
         Rows   := Pit_Count (Usable / C.Pit_Spacing + 1);
      end if;
      if Rows > Max_Pits / Cols then
         Rows := Max_Pits / Cols;
      end if;
      return (Side => Side, Margin => Margin, Cols => Cols, Rows => Rows,
              Row_Spacing => Row_Sp, First_Row_Y => First, Count => Cols * Rows);
   end Make_Layout;

   function Row_Of (L : Layout; I : Pit_Index) return Pit_Count is
     ((I - 1) / L.Cols);

   function Pit_X (C : Config; L : Layout; I : Pit_Index) return Mm is
      Row : constant Pit_Count := Row_Of (L, I);
      Col : Pit_Count := (I - 1) mod L.Cols;
   begin
      if Row mod 2 = 1 then
         Col := L.Cols - 1 - Col;   --  serpentine
      end if;
      return Mm (L.Margin) + Mm (Col) * Mm (C.Pit_Spacing);
   end Pit_X;

   function Pit_Y (C : Config; L : Layout; I : Pit_Index) return Mm is
     (Mm (L.First_Row_Y) + Mm (Row_Of (L, I)) * Mm (L.Row_Spacing));

   function Lateral_Count (C : Config; L : Layout) return Pit_Count is
     (if C.Drip then Pit_Count ((L.Side - 1 - C.Lateral_Spacing / 2) / C.Lateral_Spacing + 1)
      else 0);

   function Lateral_Y (C : Config; K : Pit_Count) return Mm is
     (Mm (C.Lateral_Spacing / 2) + Mm (K) * Mm (C.Lateral_Spacing));

   function Header_X (C : Config; L : Layout) return Mm is
     (Mm (L.Margin) + Mm (L.Cols / 2) * Mm (C.Pit_Spacing));

   function In_Keep_Out (C : Config; L : Layout; X, Y : Mm) return Boolean is
      Need : constant Mm := Mm (C.Clearance) + Mm (C.Pit_Diameter) / 2;
      K    : Mm;
   begin
      if not C.Drip then
         return False;
      end if;
      --  nearest lateral
      K := (Y - Mm (C.Lateral_Spacing / 2) + Mm (C.Lateral_Spacing / 2)) / Mm (C.Lateral_Spacing);
      if K < 0 then
         K := 0;
      end if;
      for J in K - 1 .. K + 1 loop
         if J >= 0 and then J < Mm (Lateral_Count (C, L))
           and then abs (Y - Lateral_Y (C, Pit_Count (J))) < Need
         then
            return True;
         end if;
      end loop;
      return Has_Header (C) and then abs (X - Header_X (C, L)) < Need;
   end In_Keep_Out;

end Rainpocket.Field;
