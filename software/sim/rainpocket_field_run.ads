--  Helper for the native runners: run a whole field with the Ada autonomy core.
with Rainpocket.Autonomy; use Rainpocket.Autonomy;

package Rainpocket_Field_Run is

   procedure Run_Field (W : in out World; Max_Hours : Positive := 200)
     with Pre => W.Ph = Waiting;
   --  Start and step until Done, Fault, or Max_Hours of simulated time.

end Rainpocket_Field_Run;
