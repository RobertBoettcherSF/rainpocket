--  rainpocket_sim: native runs of the Ada core with the stand-in plant.
--  Part 1: the v0.1 drill-only model. Part 2: the self-driving half-acre run.
--  Part 3 (v0.4): ground roughness levels. Part 4 (v0.4): stress test, 20 seeds.
with Ada.Text_IO;          use Ada.Text_IO;
with Ada.Float_Text_IO;    use Ada.Float_Text_IO;
with Interfaces;
with Rainpocket_Sim_Model; use Rainpocket_Sim_Model;
with Rainpocket.Autonomy;  use Rainpocket.Autonomy;
with Rainpocket.Battery;   use Rainpocket.Battery;
with Rainpocket.Drive;     use Rainpocket.Drive;
with Rainpocket.Terrain;   use Rainpocket.Terrain;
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

   procedure Row (Label : String) is
   begin
      Put (Label & " |" & W.Done_Pits'Image & " |" & W.Refused'Image & " | ");
      F (Float (W.Time_Ms) / 3_600_000.0, 2); Put (" | ");
      F (Float (W.Total) / 3.6E9, 2); Put (" |" & W.Swaps'Image & " |");
      Put (W.Rocks_Hit'Image & "/" & W.Shifted'Image & "/" & W.Skipped'Image & " |");
      Put (W.Ejections'Image & "/" & W.Contained'Image & " |" & W.Near_Tip'Image & "/" & W.Tip_Skips'Image
           & " |" & W.Interlocks'Image & " | ");
      F (Float (W.Pos_Sum) / Float (Natural'Max (1, W.Pos_N)), 1);
      Put ("/" & W.Pos_Max'Image & " | ");
      F (Float (W.Sp_Sum) / Float (Natural'Max (1, W.Sp_N)), 1);
      Put_Line ("/" & W.Sp_Max'Image & "  [" & W.Ph'Image & "]");
   end Row;

   Head : constant String :=
     "pits | refused | hours | kWh | swaps | rocks hit/shifted/skipped | thrown/contained"
     & " | near-tip/slope skips | interlocks | pos err mean/max mm | spacing err mean/max mm";
begin
   Put_Line ("RainPocket host simulator -- STAND-IN soil/motor model, not measured data");
   Put ("[drill-only v0.1] Wh/pit: "); F (Per, 2); New_Line;
   Put_Line ("[autonomy v0.4] half acre (2023 m2), crusted soil, pit spacing 0.7 m, charged packs, flat, RTK, skirt");
   Put_Line ("drip/pack | " & Head);
   for Drip in Boolean loop
      for P in Chemistry loop
         Reset (W, (Plot => (Drip => Drip, others => <>), Soil => Rainpocket.Drive.Crusted, Pack => P, Seed => 7,
                    others => <>));
         Run_Field (W);
         Row ((if Drip then "on " else "off") & " " & P'Image);
      end loop;
   end loop;

   Put_Line ("[ground v0.4] drip on, LFP 100 Ah, seed 7: roughness 0 flat .. 3 steep");
   for Rg in Roughness loop
      for P in Chemistry range LFP_100Ah .. LFP_50Ah loop
         Reset (W, (Plot => (Drip => True, others => <>), Soil => Rainpocket.Drive.Crusted, Pack => P, Seed => 7,
                    Rough => Rg, others => <>));
         Run_Field (W);
         Row ("rough" & Rg'Image & " " & P'Image);
      end loop;
   end loop;

   Put_Line ("[stress v0.4] 20 seeds, half acre, crusted, normal moisture, rough ground (2), LFP 100 Ah, RTK, skirt");
   for Drip in Boolean loop
      declare
         type Stat is record
            Sum, Worst : Float := 0.0;
         end record;
         Pits, Hours, Kwh, Refs, Rocks, Tips, Swp : Stat;
         Low_Pits : Float := 1.0E9;
         procedure Add (S : in out Stat; V : Float; High_Is_Worse : Boolean := True) is
         begin
            S.Sum := S.Sum + V;
            if High_Is_Worse then
               S.Worst := Float'Max (S.Worst, V);
            end if;
         end Add;
      begin
         for K in 1 .. 20 loop
            Reset (W, (Plot => (Drip => Drip, others => <>), Soil => Rainpocket.Drive.Crusted, Pack => LFP_100Ah,
                       Seed => Interfaces.Unsigned_32 (1_000 + 37 * K), Rough => 2, others => <>));
            Run_Field (W);
            Add (Pits, Float (W.Done_Pits), False);
            Low_Pits := Float'Min (Low_Pits, Float (W.Done_Pits));
            Add (Hours, Float (W.Time_Ms) / 3_600_000.0);
            Add (Kwh, Float (W.Total) / 3.6E9);
            Add (Refs, Float (W.Refused));
            Add (Rocks, Float (W.Rocks_Hit));
            Add (Tips, Float (W.Near_Tip));
            Add (Swp, Float (W.Swaps));
         end loop;
         Put ("drip " & (if Drip then "on " else "off") & " mean (worst): pits ");
         F (Pits.Sum / 20.0, 0); Put (" ("); F (Low_Pits, 0); Put (") hours ");
         F (Hours.Sum / 20.0, 2); Put (" ("); F (Hours.Worst, 2); Put (") kWh ");
         F (Kwh.Sum / 20.0, 2); Put (" ("); F (Kwh.Worst, 2); Put (") refused ");
         F (Refs.Sum / 20.0, 0); Put (" ("); F (Refs.Worst, 0); Put (") rocks ");
         F (Rocks.Sum / 20.0, 0); Put (" ("); F (Rocks.Worst, 0); Put (") near-tip ");
         F (Tips.Sum / 20.0, 1); Put (" ("); F (Tips.Worst, 0); Put (") swaps ");
         F (Swp.Sum / 20.0, 1); Put (" ("); F (Swp.Worst, 0); Put_Line (")");
      end;
   end loop;
end Rainpocket_Sim;
