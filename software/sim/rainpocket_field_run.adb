package body Rainpocket_Field_Run is

   procedure Run_Field (W : in out World; Max_Hours : Positive := 200) is
      Limit : constant Long_Long_Integer := Long_Long_Integer (Max_Hours) * 3_600_000;
      I     : Inputs := (Run => True, others => False);
   begin
      while W.Ph not in Done | Fault and then W.Time_Ms < Limit loop
         Step (W, I);
         I.Run := False;
      end loop;
   end Run_Field;

end Rainpocket_Field_Run;
