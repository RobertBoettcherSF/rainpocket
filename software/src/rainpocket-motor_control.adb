package body Rainpocket.Motor_Control is

   procedure Stop (S : in out State; M : Stopped_Mode; F : Fault_Code := None) is
   begin
      S := (S with delta Current_Mode => M, Fault_Reason => F, Command => 0,
                         Timer => 0, Stall_Timer => 0);
   end Stop;

   function Drive_Duty (S : State; C : Config) return Positive_Duty is
     (if S.Limp then C.Limp_Duty else C.Drill_Duty);

   procedure Step (S : in out State; I : Inputs; C : Config) is
   begin
      S.Limp := I.Battery = Low;

      if Is_Fatal (I.Battery) then
         Stop (S, Fault, Battery_Fault);
         return;
      end if;

      if S.Current_Mode = Fault then
         if I.Reset and then not I.Dead_Man then
            Stop (S, Idle);
         end if;
         return;
      end if;

      if not I.Dead_Man then
         Stop (S, Idle);
         return;
      end if;

      case S.Current_Mode is
         when Idle =>
            if not I.Trigger then
               Stop (S, Armed);
            end if;

         when Armed =>
            if I.Trigger then
               S := (S with delta Current_Mode => Drilling, Retries => 0,
                                  Timer => 0, Stall_Timer => 0,
                                  Command => Drive_Duty (S, C));
            end if;

         when Drilling =>
            if I.Depth_Reached then
               S.Holes := S.Holes + 1;
               Stop (S, Idle);
            elsif not I.Trigger then
               Stop (S, Armed);
            elsif S.Timer >= C.Max_Drill_Ticks then
               Stop (S, Fault, Drill_Timeout);
            else
               S.Timer := S.Timer + 1;
               if I.Motor_Current >= C.Stall_Current and then I.Auger_Speed <= C.Stall_Speed then
                  S.Stall_Timer := S.Stall_Timer + 1;
               else
                  S.Stall_Timer := 0;
               end if;

               if S.Stall_Timer < C.Stall_Ticks then
                  S.Command := Drive_Duty (S, C);
               elsif S.Retries >= C.Max_Retries then
                  Stop (S, Fault, Stall_Retries_Exceeded);
               else
                  S := (S with delta Current_Mode => Reversing, Retries => S.Retries + 1,
                                     Stall_Timer => 0, Command => -C.Reverse_Duty);
                  S.Timer := 0;
               end if;
            end if;

         when Reversing =>
            if S.Timer >= C.Reverse_Ticks then
               S := (S with delta Current_Mode => Drilling, Timer => 0, Stall_Timer => 0,
                                  Command => Drive_Duty (S, C));
            else
               S.Timer   := S.Timer + 1;
               S.Command := -C.Reverse_Duty;
            end if;

         when Fault =>
            null;  --  handled above
      end case;
   end Step;

end Rainpocket.Motor_Control;
