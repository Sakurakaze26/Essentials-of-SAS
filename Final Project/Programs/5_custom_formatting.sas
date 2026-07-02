/*=====================================================================
  STAGE 5: CUSTOM FORMATTING (PROC FORMAT)
  Purpose: Build a reusable format that buckets numeric Credit_Score
           into readable tiers, then apply it to create a permanent
           character variable Credit_Tier (rather than just a display
           format), since later stages (macro, SGPLOT) need to GROUP
           BY / filter on Credit_Tier directly.
=======================================================================*/

PROC FORMAT;
    /* 
       VALUE creates the format definition. We name it $CREDITF or 
       CREDITF - using CREDITF (numeric format) since Credit_Score
       is a numeric variable. The "F" suffix distinguishes it from
       the raw variable name, which is a SAS naming convention.
    */
    VALUE CREDITF
        LOW - <580   = "Poor"        /* Anything below 580 */
        580 - 669    = "Fair"
        670 - 739    = "Good"
        740 - HIGH   = "Excellent"   /* Covers 740-850 and beyond */
        OTHER        = "Unclassified"; /* Safety net for missing/bad data */
RUN;

/* ---------------------------------------------------------------
   Apply the format to create Credit_Tier as an actual variable
   (not just a display-time format) using PUT(), so it can be
   used later in GROUP BY / CLASS statements in Stage 6.
   ------------------------------------------------------------- */
DATA proj.credit_stage5;
    SET proj.credit_stage4;

    /* PUT() converts the numeric Credit_Score into the formatted
       character label using the CREDITF. format we just built */
    LENGTH Credit_Tier $15;
    Credit_Tier = PUT(Credit_Score, CREDITF.);

RUN;

/* Quick QC: confirm the tiers were assigned correctly */
PROC FREQ DATA=proj.credit_stage5;
    TABLES Credit_Tier;
    TITLE "Stage 5 QC: Credit Tier Distribution";
RUN;
TITLE;