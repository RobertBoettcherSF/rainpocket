--  rainpocket_sim: native runs of the Ada core with the stand-in plant.
--  Part 1: the v0.1 drill-only model. Part 2: the self-driving half-acre run.
with Ada.Text_IO;          use Ada.Text_IO;
with Ada.Float_Text_IO;    use Ada.Float_Text_IO;
with Rainpocket_Sim_Model; use Rainpocket_Sim_Model;
with Rainpocket.Autonomy;  use Rainpocket.Autonomy;
with Rainpocket.Battery;   use Rainpocket.Battery;
with Rainpocket.Drive;     use Rainpocket.Drive;
with Rainpocket_Field_Run; use Rainpocket_Field_Run;

procedure Rainpocket_Sim is
   R   : constant Result := Run (50, Rainpocket_Sim_Model.Crusted, Default_Machine);
   Per : constant Float :=
     (if Integer (R.Holes) = 0 then 0.0 else R.Energy_Wh / Float (Integer (R.Holes)));

   procedure F (V : Float; Aft : Natural := 1) is
   begin
      Put (V, Fore => 1, Aft => Aft, Exp => 0);
   end F;

   W : World;
begin
   Put_Line ("RainPocket host simulator -- STAND-IN soil/motor model, not measured data");
   Put ("[drill-only v0.1] Wh/pit: "); F (Per, 2); New_Line;
   Put_Line ("[autonomy v0.2] half acre (2023 m2), crusted soil, pit spacing 0.7 m, charged packs at start");
   Put_Line ("drip | pack | pits | refused | hours | kWh | Wh/pit | swaps | pits/h | drill/drive/aux kWh");
   for Drip in Boolean loop
      for P in Chemistry loop
         Reset (W, (Plot => (Drip => Drip, others => <>), Soil => Rainpocket.Drive.Crusted, Pack => P, Seed => 7));
         Run_Field (W);
         Put ((if Drip then "on " else "off") & " | " & P'Image & " |" & W.Done_Pits'Image
              & " |" & W.Refused'Image & " | ");
         F (Float (W.Time_Ms) / 3_600_000.0, 2); Put (" | ");
         F (Float (W.Total) / 3.6E9, 2); Put (" | ");
         F (Float (W.Total) / 3.6E6 / Float (Integer'Max (1, Integer (W.Done_Pits))), 2);
         Put (" |" & W.Swaps'Image & " | ");
         F (Float (W.Done_Pits) * 3_600_000.0 / Float (W.Time_Ms), 0); Put (" | ");
         F (Float (W.Drill_E) / 3.6E9, 2); Put ("/"); F (Float (W.Drive_E) / 3.6E9, 2); Put ("/");
         F (Float (W.Aux_E) / 3.6E9, 2);
         Put_Line ("  [" & W.Ph'Image & "]");
      end loop;
   end loop;
end Rainpocket_Sim;
