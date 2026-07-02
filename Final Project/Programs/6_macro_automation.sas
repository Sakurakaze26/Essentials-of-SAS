/*=====================================================================
  STAGE 5 & 6: MACRO AUTOMATION - "PARAMETER SWAP" DEMO
  Purpose: Wrap a PROC SQL summary query inside a macro so that
           during the presentation, you can call the SAME code
           with different TargetPurpose values live, without 
           editing/rewriting the query each time.
=======================================================================*/

%MACRO AnalyzeLoanRisk(TargetPurpose=);

    /* ---------------------------------------------------------------
       &TargetPurpose is a macro variable - whatever text is passed
       into the macro call gets substituted in wherever &TargetPurpose
       appears below. This is what enables the "live swap."
       ------------------------------------------------------------- */

    TITLE "Loan Risk Analysis for Purpose: &TargetPurpose";

    PROC SQL;
        SELECT
            Credit_Tier,
            COUNT(*)                                   AS Loan_Count,
            AVG(Current_Loan_Amount)   FORMAT=DOLLAR12.2 AS Avg_Loan_Amount,
            AVG(Debt_To_Income)        FORMAT=PERCENT8.2 AS Avg_Debt_To_Income
        FROM proj.credit_stage5
        /* Macro variable substitution happens here - this WHERE
           clause changes dynamically based on what the user passes
           into TargetPurpose= when calling the macro */
        WHERE Purpose = "&TargetPurpose"
        GROUP BY Credit_Tier
        ORDER BY Credit_Tier;
    QUIT;

    TITLE; /* Reset title after the proc */

%MEND AnalyzeLoanRisk;

/* ---------------------------------------------------------------
   DEMO CALLS - "the parameter swap"
   Run the same macro twice with different purposes to show how
   one block of code powers multiple analyses instantly.
   ------------------------------------------------------------- */

%AnalyzeLoanRisk(TargetPurpose=Debt Consolidation);

%AnalyzeLoanRisk(TargetPurpose=Home Improvements);