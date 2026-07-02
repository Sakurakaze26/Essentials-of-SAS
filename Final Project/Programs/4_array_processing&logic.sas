/*=====================================================================
  STAGE 4: ARRAY PROCESSING & COMPLEX LOGIC
  Purpose: Use an ARRAY to loop over the credit history variables,
           sum them into Total_Derogatory_Marks, then derive a 
           binary Risk_Flag based on derogatory marks AND/OR high
           credit utilization.
=======================================================================*/

DATA proj.credit_stage4;
    SET proj.credit_merged_demo;

    /* ---------------------------------------------------------------
       Declare the ARRAY.
       - credit_vars{3} is the array name and number of elements.
       - The three variables inside the parentheses are the actual
         dataset columns being grouped together for looping.
       ------------------------------------------------------------- */
    ARRAY credit_vars{3} Number_of_Credit_Problems Bankruptcies Tax_Liens;

    /* Initialize the accumulator variable to 0 before summing */
    Total_Derogatory_Marks = 0;

    /* ---------------------------------------------------------------
       Loop through the array elements (i = 1 to 3) and add each
       value to the running total. Using the array avoids writing
       three separate manual additions and scales if more credit
       history flags are added later.
       ------------------------------------------------------------- */
    DO i = 1 TO 3;
        /* Handle potential missing values so they don't break the sum */
        IF credit_vars{i} = . THEN credit_vars{i} = 0;
        Total_Derogatory_Marks = Total_Derogatory_Marks + credit_vars{i};
    END;

    /* Drop the loop counter, it's not needed in the final dataset */
    DROP i;

    /* ---------------------------------------------------------------
       Risk_Flag logic:
       Flag = 1 if EITHER condition is true:
         (a) Total_Derogatory_Marks > 0 (any bankruptcy, tax lien, 
             or credit problem on record), OR
         (b) Credit_Utilization > 0.85 (borrower is using more than
             85% of available credit - a strong risk indicator)
       ------------------------------------------------------------- */
    IF Total_Derogatory_Marks > 0 OR Credit_Utilization > 0.85 THEN
        Risk_Flag = 1;
    ELSE
        Risk_Flag = 0;

RUN;

/* Quick sanity check: distribution of the new flag */
PROC FREQ DATA=proj.credit_stage4;
    TABLES Risk_Flag Total_Derogatory_Marks;
    TITLE "Stage 4 QC: Risk Flag & Derogatory Marks Distribution";
RUN;
TITLE;