package body Rainpocket.Battery is

   function Classify (R : Pack_Reading; L : Limits) return Battery_Status is
   begin
      if R.Temperature > L.Max_Temp then
         return Over_Temperature;
      elsif R.Temperature < L.Min_Temp then
         return Under_Temperature;
      elsif abs R.Current > L.Max_Current then
         return Over_Current;
      elsif R.Voltage > L.Max_Voltage then
         return Over_Voltage;
      elsif R.Voltage <= L.Empty_Voltage then
         return Empty;
      elsif R.Voltage <= L.Low_Voltage then
         return Low;
      else
         return Ok;
      end if;
   end Classify;

end Rainpocket.Battery;
