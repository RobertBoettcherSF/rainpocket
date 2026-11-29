package body Rainpocket.Terrain is

   use type Interfaces.Unsigned_32;
   subtype U32 is Interfaces.Unsigned_32;
   type LL is new Long_Long_Integer;

   function Hash (Seed : Seed_Type; I, J : Integer) return Natural is
      H : U32 := Seed * 16#9E37_79B1#;
   begin
      H := H xor (U32'Mod (I) * 16#85EB_CA6B#);
      H := Interfaces.Rotate_Left (H, 13) xor (U32'Mod (J) * 16#C2B2_AE35#);
      --  murmur3 finaliser
      H := H xor Interfaces.Shift_Right (H, 16);
      H := H * 16#85EB_CA6B#;
      H := H xor Interfaces.Shift_Right (H, 13);
      H := H * 16#C2B2_AE35#;
      H := H xor Interfaces.Shift_Right (H, 16);
      return Natural (H mod 1_000);
   end Hash;

   function Floor_Div (X : Mm; C : Positive) return Integer is
     (if X >= 0 then Integer (X) / C else -((Integer (-X) + C - 1) / C));

   --  Value noise, bilinear between lattice values in -999 .. 999.
   function Noise (Seed : Seed_Type; X, Y : Mm; Cell : Positive) return Integer
     with Post => abs Noise'Result <= 999
   is
      I  : constant Integer := Floor_Div (X, Cell);
      J  : constant Integer := Floor_Div (Y, Cell);
      Fx : constant LL := LL (Integer (X) - I * Cell);
      Fy : constant LL := LL (Integer (Y) - J * Cell);
      C  : constant LL := LL (Cell);
      function V (A, B : Integer) return LL is (LL (Hash (Seed, A, B)) * 2 - 999);
      S  : constant LL :=
        V (I, J) * (C - Fx) * (C - Fy) + V (I + 1, J) * Fx * (C - Fy)
        + V (I, J + 1) * (C - Fx) * Fy + V (I + 1, J + 1) * Fx * Fy;
   begin
      return Integer'Max (-999, Integer'Min (999, Integer (S / (C * C))));
   end Noise;

   type Amp is array (Roughness) of Natural;
   Coarse_A : constant Amp := [0, 80, 150, 240];   --  4 m relief: max slope 2A / 4000
   Bump_A   : constant Amp := [0, 8, 15, 20];      --  1 m bumps
   Furrow_A : constant Amp := [0, 0, 15, 20];      --  furrows along the rows, 0.75 m apart
   Rut_A    : constant Amp := [0, 0, 30, 40];      --  old wheel ruts, a pair every 7 m

   function Height (Seed : Seed_Type; R : Roughness; X, Y : Mm) return Integer is
      H : Integer := 0;
   begin
      if R = 0 then
         return 0;
      end if;
      H := Coarse_A (R) * Noise (Seed + 1, X, Y, 4_000) / 1_000
           + Bump_A (R) * Noise (Seed + 2, X, Y, 1_000) / 1_000;
      if Furrow_A (R) > 0 then
         declare
            Tri : constant Integer := abs (Integer (Y mod 750) - 375);   --  0 .. 375
         begin
            H := H + Furrow_A (R) * (2 * Tri - 375) / 375;
         end;
      end if;
      if Rut_A (R) > 0 then
         declare
            Band : constant Integer := Floor_Div (Y, 7_000);
            Y0   : constant Integer := Band * 7_000 + 1_000 + Hash (Seed + 3, Band, 0) * 4;
         begin
            for K in 0 .. 1 loop
               declare
                  D : constant Integer := abs (Integer (Y) - (Y0 + K * 1_500));
               begin
                  if D < 200 then
                     H := H - Rut_A (R) * (200 - D) / 200;
                  end if;
               end;
            end loop;
         end;
      end if;
      return Integer'Max (-400, Integer'Min (400, H));
   end Height;

   function Patch_At (Seed : Seed_Type; X, Y : Mm) return Patch is
      V : constant Integer := Noise (Seed + 11, X, Y, 6_000);
   begin
      return (if V < -300 then Soft elsif V > 300 then Hard else Medium);
   end Patch_At;

   function Stone_In_Cell (Seed : Seed_Type; Cell_Permille : Natural; CI, CJ : Integer) return Stone is
   begin
      if Hash (Seed + 101, CI, CJ) >= Cell_Permille then
         return (others => <>);
      end if;
      return (Exists => True,
              X      => Mm (CI * Stone_Cell_Mm + Hash (Seed + 102, CI, CJ) / 4),
              Y      => Mm (CJ * Stone_Cell_Mm + Hash (Seed + 103, CI, CJ) / 4),
              Depth  => Hash (Seed + 104, CI, CJ) * 320 / 1_000,
              Size   => 30 + Hash (Seed + 105, CI, CJ) / 10);
   end Stone_In_Cell;

   function Find_Stone
     (Seed : Seed_Type; Cell_Permille : Natural; X, Y : Mm; Pit_Radius, Max_Depth : Natural)
      return Stone
   is
      Reach : constant Mm := Mm (Pit_Radius + 65);
      Best  : Stone;
   begin
      for CI in Floor_Div (X - Reach, Stone_Cell_Mm) .. Floor_Div (X + Reach, Stone_Cell_Mm) loop
         for CJ in Floor_Div (Y - Reach, Stone_Cell_Mm) .. Floor_Div (Y + Reach, Stone_Cell_Mm) loop
            declare
               S : constant Stone := Stone_In_Cell (Seed, Cell_Permille, CI, CJ);
               R : constant LL := LL (Pit_Radius + S.Size / 2);
            begin
               if S.Exists and then S.Depth < Max_Depth
                 and then LL (S.X - X) ** 2 + LL (S.Y - Y) ** 2 < R * R
                 and then (not Best.Exists or else S.Depth < Best.Depth)
               then
                  Best := S;
               end if;
            end;
         end loop;
      end loop;
      return Best;
   end Find_Stone;

   type Quarter is array (0 .. 90) of Integer;
   Cos_Table : constant Quarter := [1000, 1000, 999, 999, 998, 996, 995, 993, 990, 988, 985, 982, 978, 974, 970, 966, 961, 956, 951, 946, 940, 934, 927, 921, 914, 906, 899, 891, 883, 875, 866, 857, 848, 839, 829, 819, 809, 799, 788, 777, 766, 755, 743, 731, 719, 707, 695, 682, 669, 656, 643, 629, 616, 602, 588, 574, 559, 545, 530, 515, 500, 485, 469, 454, 438, 423, 407, 391, 375, 358, 342, 326, 309, 292, 276, 259, 242, 225, 208, 191, 174, 156, 139, 122, 105, 87, 70, 52, 35, 17, 0];

   function Cos_Pm (Deg : Integer) return Integer is
      D : constant Integer := Deg mod 360;
   begin
      if D <= 90 then
         return Cos_Table (D);
      elsif D <= 180 then
         return -Cos_Table (180 - D);
      elsif D <= 270 then
         return -Cos_Table (D - 180);
      else
         return Cos_Table (360 - D);
      end if;
   end Cos_Pm;

   function Sin_Pm (Deg : Integer) return Integer is (Cos_Pm (Deg - 90));

   function Stability (S : Stab_Input) return Stab_Result is
      --  mass items: kg, x forward of the axle, z left, h above the contact plane (estimates,
      --  docs/MECHANICS.md): auger column + shroud, lift actuator + outrigger, auger motor
      --  (rear bracket), chassis with wheels/hub motors/controller, swap pack.
      Lift_Z : constant Integer := (if S.Auger_Z >= 0 then S.Auger_Z - 230 else S.Auger_Z + 230);
      M      : constant LL := LL (15 + 8 + 8 + 64 + S.Pack_Kg);
      Mx     : constant LL := 15 * LL (Auger_Fwd) + 8 * 650 - 8 * 430 - 64 * 250
                              - LL (S.Pack_Kg) * 400;
      Mz     : constant LL := 15 * LL (S.Auger_Z) + 8 * LL (Lift_Z);
      Mh     : constant LL := 15 * LL (380 + S.Lift) + 8 * 600 + 8 * 400 + 64 * 300
                              + LL (S.Pack_Kg) * 370;
      Cx     : constant LL := Mx / M;
      Cz     : constant LL := Mz / M;
      H      : constant LL := LL'Max (1, Mh / M);
      Half   : constant LL := LL (S.Track) / 2;
      Pitch  : constant LL := (2 * LL (S.H_Caster) - LL (S.H_Left) - LL (S.H_Right)) * 1_000
                              / (2 * LL (Caster_Mm));
      Roll   : constant LL := (LL (S.H_Right) - LL (S.H_Left)) * 1_000 / LL (S.Track);
      Px     : constant LL := Cx + H * Pitch / 1_000;   --  CoG projected along gravity
      Pz     : constant LL := Cz + H * Roll / 1_000;
      Ld     : constant LL := LL (Isqrt (Long_Long_Integer (LL (Caster_Mm) ** 2 + Half ** 2)));
      M_Axle : constant LL := -Px;
      M_Left : constant LL := (Half * (Px + LL (Caster_Mm)) - LL (Caster_Mm) * Pz) / Ld;
      M_Right : constant LL := (LL (Caster_Mm) * Pz + Half * (Px + LL (Caster_Mm))) / Ld;
      Margin : constant LL := LL'Min (M_Axle, LL'Min (M_Left, M_Right));
      Res    : constant LL := Margin * 1_000 / H;
      R      : Stab_Result;
   begin
      R.Margin   := Integer (LL'Max (-100_000, LL'Min (100_000, Margin)));
      R.Cog_H    := Natural (H);
      R.Reserve  := Integer (LL'Max (-100_000, LL'Min (100_000, Res)));
      R.Pitch_Pm := Integer (Pitch);
      R.Roll_Pm  := Integer (Roll);
      R.State    := (if Res < Refuse_Pm then Refuse elsif Res < Slow_Pm then Slow
                     elsif Res < Warn_Pm then Warn else Stable);
      return R;
   end Stability;

end Rainpocket.Terrain;
