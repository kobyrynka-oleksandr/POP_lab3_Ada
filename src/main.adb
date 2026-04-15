with Ada.Text_IO;
use Ada.Text_IO;
with GNAT.Semaphores;
use GNAT.Semaphores;
with Ada.Containers.Indefinite_Doubly_Linked_Lists;
use Ada.Containers;
with Ada.Numerics.Discrete_Random;

procedure Main is
   Storage_Size  : constant Integer := 5;
   Total_Items   : constant Integer := 20;
   Num_Producers : constant Integer := 3;
   Num_Consumers : constant Integer := 2;

   package String_Lists is new Indefinite_Doubly_Linked_Lists (String);
   use String_Lists;

   subtype Delay_Ms is Integer range 100 .. 500;
   package Rand_Ms is new Ada.Numerics.Discrete_Random (Delay_Ms);

   Storage    : List;
   Access_Sem : Counting_Semaphore (1,            Default_Ceiling);
   Full_Sem   : Counting_Semaphore (Storage_Size, Default_Ceiling);
   Empty_Sem  : Counting_Semaphore (0,            Default_Ceiling);

   type Int_Array is array (Positive range <>) of Integer;

   function Distribute (Total, Parts : Integer) return Int_Array is
      Shares    : Int_Array (1 .. Parts);
      Base_Val  : constant Integer := Total / Parts;
      Remainder : constant Integer := Total mod Parts;
   begin
      for I in 1 .. Parts loop
         Shares (I) := Base_Val + (if I <= Remainder then 1 else 0);
      end loop;
      return Shares;
   end Distribute;

   Producer_Shares : constant Int_Array := Distribute (Total_Items, Num_Producers);
   Consumer_Shares : constant Int_Array := Distribute (Total_Items, Num_Consumers);

begin
   Put_Line ("Storage:" & Storage_Size'Img &
             "  |  Total:" & Total_Items'Img &
             "  |  Producers:" & Num_Producers'Img &
             "  |  Consumers:" & Num_Consumers'Img);
   New_Line;

   declare
      task type Producer_Task is
         entry Start (Id : Integer; Item_Count : Integer);
      end Producer_Task;

      task type Consumer_Task is
         entry Start (Id : Integer; Item_Count : Integer);
      end Consumer_Task;

      task body Producer_Task is
         My_Id         : Integer;
         My_Item_Count : Integer;
         Gen           : Rand_Ms.Generator;
      begin
         accept Start (Id : Integer; Item_Count : Integer) do
            My_Id         := Id;
            My_Item_Count := Item_Count;
         end Start;

         Rand_Ms.Reset (Gen);

         Put_Line ("[Producer" & My_Id'Img & "] Created. Will produce" &
                   My_Item_Count'Img & " units.");

         for I in 1 .. My_Item_Count loop
            Full_Sem.Seize;
            Access_Sem.Seize;
            declare
               Item : constant String := "P" & My_Id'Img & "-item" & I'Img;
            begin
               Storage.Append (Item);
               Put_Line ("[Producer" & My_Id'Img & "] Added:  " & Item &
                         " | Storage:" & Integer (Storage.Length)'Img);
            end;
            Access_Sem.Release;
            Empty_Sem.Release;
            --delay Duration (Rand_Ms.Random (Gen)) / 1000.0;
         end loop;

         Put_Line ("[Producer" & My_Id'Img & "] Finished work.");
      end Producer_Task;

      task body Consumer_Task is
         My_Id         : Integer;
         My_Item_Count : Integer;
         Gen           : Rand_Ms.Generator;
      begin
         accept Start (Id : Integer; Item_Count : Integer) do
            My_Id         := Id;
            My_Item_Count := Item_Count;
         end Start;

         Rand_Ms.Reset (Gen);

         Put_Line ("[Consumer" & My_Id'Img & "] Created. Will consume" &
                   My_Item_Count'Img & " units.");

         for I in 1 .. My_Item_Count loop
            Empty_Sem.Seize;
            Access_Sem.Seize;
            declare
               Item : constant String := First_Element (Storage);
            begin
               Storage.Delete_First;
               Put_Line ("[Consumer" & My_Id'Img & "] Took:   " & Item &
                         " | Storage:" & Integer (Storage.Length)'Img);
            end;
            Access_Sem.Release;
            Full_Sem.Release;
            --delay Duration (Rand_Ms.Random (Gen)) / 1000.0;
         end loop;

         Put_Line ("[Consumer" & My_Id'Img & "] Finished work.");
      end Consumer_Task;

      Producers : array (1 .. Num_Producers) of Producer_Task;
      Consumers : array (1 .. Num_Consumers) of Consumer_Task;
   begin
      for I in 1 .. Num_Producers loop
         Producers (I).Start (I, Producer_Shares (I));
      end loop;

      for I in 1 .. Num_Consumers loop
         Consumers (I).Start (I, Consumer_Shares (I));
      end loop;
   end;

   Storage.Clear;
end Main;