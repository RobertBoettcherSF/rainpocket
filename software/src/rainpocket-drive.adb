package body Rainpocket.Drive is

   function Soil (K : Soil_Kind) return Soil_Params is
   begin
      case K is
         when Sandy    => return (Crr_Permille => 220, Base_Torque => 250, Crust_Torque => 150,
                                  Crust_Depth => 40, Rock_Permille => 5);
         when Crusted  => return (Crr_Permille => 120, Base_Torque => 450, Crust_Torque => 300,
                                  Crust_Depth => 60, Rock_Permille => 20);
         when Laterite => return (Crr_Permille => 90, Base_Torque => 650, Crust_Torque => 500,
                                  Crust_Depth => 80, Rock_Permille => 60);
      end case;
   end Soil;

   function Drive_Power (Mass_Kg : Positive; Crr_Permille : Natural; Speed_Mm_S : Natural)
     return Watts
   is
      --  force in mN = Crr/1000 * m * 9810 mN/kg; power in mW = F[mN] * v[mm/s] / 1000
      Force_MN : constant Long_Long_Integer :=
        Long_Long_Integer (Crr_Permille) * Long_Long_Integer (Mass_Kg) * 981 / 100;
      Mech_MW  : constant Long_Long_Integer := Force_MN * Long_Long_Integer (Speed_Mm_S) / 1_000;
   begin
      return Watts (Mech_MW * 100 / Drive_Efficiency_Pc / 1_000);
   end Drive_Power;

   function Auger_Torque (S : Soil_Params; Depth_Mm : Natural; Rock : Boolean) return Natural is
     (S.Base_Torque
      + (if Depth_Mm < S.Crust_Depth then S.Crust_Torque else 0)
      + (if Rock then Rock_Extra_Torque else 0));

   function Shaft_Power (Torque_Dnm : Natural; Rpm : Natural) return Natural is
     --  P = T * 2 pi n / 60 ; T in dNm -> /10 ; 2 pi / 60 ~ 0.104_72
     (Natural (Long_Long_Integer (Torque_Dnm) * Long_Long_Integer (Rpm) * 10_472 / 1_000_000));

   function Auger_Rpm (Torque_Dnm : Natural; Duty : Natural; Power_Limit_W : Natural) return Natural is
      Free  : constant Natural := Auger_Free_Rpm * Duty / 100;
      Limit : Natural;
   begin
      if Torque_Dnm > Auger_Max_Torque or else Free = 0 or else Power_Limit_W = 0 then
         return 0;   --  stalled
      elsif Torque_Dnm = 0 then
         return Free;
      end if;
      Limit := Natural (Long_Long_Integer (Power_Limit_W) * 1_000_000
                        / (Long_Long_Integer (Torque_Dnm) * 10_472));
      return Natural'Min (Free, Limit);
   end Auger_Rpm;

end Rainpocket.Drive;
