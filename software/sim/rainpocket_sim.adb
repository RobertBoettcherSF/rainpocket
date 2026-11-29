--  rainpocket_sim: run the stand-in model and print energy per hole and per hectare.
with Ada.Text_IO;          use Ada.Text_IO;
with Ada.Float_Text_IO;    use Ada.Float_Text_IO;
with Rainpocket_Sim_Model; use Rainpocket_Sim_Model;

procedure Rainpocket_Sim is
   R   : constant Result := Run (50, Crusted, Default_Machine);
   Per : constant Float :=
     (if Integer (R.Holes) = 0 then 0.0 else R.Energy_Wh / Float (Integer (R.Holes)));
begin
   Put_Line ("RainPocket host simulator -- STAND-IN soil/motor model, not measured data");
   Put_Line ("holes:" & R.Holes'Image & "  mode: " & R.Final_Mode'Image
             & "  fault: " & R.Final_Fault'Image & "  reversals:" & R.Reversals'Image);
   Put ("energy Wh: ");     Put (R.Energy_Wh, Fore => 1, Aft => 1, Exp => 0);
   Put ("  Wh/hole: ");     Put (Per, Fore => 1, Aft => 2, Exp => 0);
   Put ("  sim s: ");       Put (R.Seconds, Fore => 1, Aft => 0, Exp => 0);
   New_Line;
   Put ("kWh/ha at 15000 and 30000 holes: ");
   Put (Per * 15.0, Fore => 1, Aft => 1, Exp => 0); Put (" / ");
   Put (Per * 30.0, Fore => 1, Aft => 1, Exp => 0);
   New_Line;
end Rainpocket_Sim;
