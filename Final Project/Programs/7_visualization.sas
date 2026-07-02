/*=====================================================================
  STAGE 5 & 6: VISUAL REPRESENTATION (PROC SGPLOT)
  Purpose: Two presentation-ready charts:
    1) Bar chart - Avg Loan Amount by Credit_Tier
    2) Scatter plot - Annual_Income vs Current_Loan_Amount, 
       colored by Home_Ownership
=======================================================================*/

/* ---------------------------------------------------------------
   CHART 1: Bar Chart - Average Loan Amount by Credit Tier
   ------------------------------------------------------------- */
PROC SGPLOT DATA=proj.credit_stage5;
    /* VBAR automatically aggregates when STAT=MEAN is specified -
       no need to pre-summarize the data with PROC MEANS first */
    VBAR Credit_Tier / 
        RESPONSE=Current_Loan_Amount 
        STAT=MEAN 
        DATALABEL           /* Shows the value on top of each bar */
        FILLATTRS=(COLOR=SteelBlue);

    /* Order the tiers logically instead of alphabetically */
    XAXIS DISCRETEORDER=DATA 
          LABEL="Credit Tier";
    YAXIS LABEL="Average Current Loan Amount ($)"
          GRID;             /* Adds horizontal gridlines for readability */

    TITLE "Average Loan Amount by Credit Tier";
    TITLE2 "Source: proj.credit_merged_demo";
RUN;
TITLE;

/*=====================================================================
  FIX: Scatter plot outlier handling
  Problem: One extreme Annual_Income value (~150M) compresses the
  entire chart. We keep the outlier in the underlying data (don't
  delete real data), but exclude it from THIS visualization only,
  and annotate that decision for transparency.
=======================================================================*/

/* Optional but recommended: quantify how many rows are affected */
PROC SQL;
    SELECT COUNT(*) AS Outlier_Count
    FROM proj.credit_stage5
    WHERE Annual_Income > 10000000;  /* $10M+ is unrealistic for this population */
QUIT;

PROC SGPLOT DATA=proj.credit_stage5;
    WHERE Annual_Income <= 10000000;  /* Filters the view only, not the source data */

    SCATTER X=Annual_Income Y=Current_Loan_Amount / 
        GROUP=Home_Ownership 
        TRANSPARENCY=0.3 
        MARKERATTRS=(SIZE=7);

    XAXIS LABEL="Annual Income ($)" GRID;
    YAXIS LABEL="Current Loan Amount ($)" GRID;

    TITLE "Annual Income vs. Loan Amount by Home Ownership";
    TITLE2 "Source: proj.credit_merged_demo (extreme outliers >$10M excluded from view)";
RUN;
TITLE;