/*==========================================================================
  CS401 ESSENTIALS OF SAS - FINAL PROJECT
  Enterprise Data Pipeline & Analytical Insights Portfolio

  File name : pipeline_code.sas
  Pathway   : Code Pathway
  Dataset   : Credit train/test CSV files

  BEFORE RUNNING IN SAS ONDEMAND:
  1. Create this folder structure in SAS Studio:

        Essentials_SAS
        +-- Final Project
            +-- Dataset
                +-- credit_train.csv
                +-- credit_test.csv

  2. If your folder name is different, change only PROJECT_PATH below.

  Pipeline structure required by the final project guide:
      [1. Ingestion] -> [2. Clean Up] -> [3. Transformations]
      -> [4. Calculations] -> [5. SAS Techniques] -> [6. Insights]
==========================================================================*/

options validvarname=v7;
options nodate nonumber;

title;
footnote;

/*--------------------------------------------------------------------------
  PROJECT CONFIGURATION
  IMPORTANT: MYLIB is the required permanent SAS library name.
--------------------------------------------------------------------------*/
%let PROJECT_PATH = ~/Essentials_SAS/Final Project;
%let DATA_PATH    = &PROJECT_PATH/Dataset;

/* Stage 3 subsetting parameter: keeps the full merged table intact, but
   focuses the analysis table on realistic consumer-credit records. */
%let MAX_ANALYSIS_INCOME = 10000000;

libname MYLIB "&DATA_PATH";

proc datasets library=work kill nolist;
quit;

/*==========================================================================
  STAGE 1: DATA INGESTION
  Purpose: Load the raw train and test CSV files into SAS using PROC IMPORT.
==========================================================================*/

proc import datafile="&DATA_PATH/credit_train.csv"
    out=MYLIB.credit_train_raw
    dbms=csv
    replace;
    guessingrows=max;
    getnames=yes;
run;

proc import datafile="&DATA_PATH/credit_test.csv"
    out=MYLIB.credit_test_raw
    dbms=csv
    replace;
    guessingrows=max;
    getnames=yes;
run;

proc contents data=MYLIB.credit_train_raw;
    title "Stage 1 QC: Train Dataset Structure";
run;

proc contents data=MYLIB.credit_test_raw;
    title "Stage 1 QC: Test Dataset Structure";
run;

title;

/*==========================================================================
  STAGE 2: DATA CLEAN UP
  Purpose: Remove labels not shared by both files, standardize text fields,
           fix known placeholders, handle missing/invalid values, create
           privacy-safe identifiers, and remove raw ID fields from all
           cleaned/reporting tables.
==========================================================================*/

/* The target label exists only in the training file. Dropping it allows the
   train and test records to share the same pipeline structure. */
data work.credit_train_nolabel;
    length Data_Source $5;
    set MYLIB.credit_train_raw;
    Data_Source = "TRAIN";
    drop Loan_Status;
run;

data work.credit_test_labeled;
    length Data_Source $5;
    set MYLIB.credit_test_raw;
    Data_Source = "TEST";
run;

/* Combine train and test records into one raw working stream. */
data work.credit_combined_raw;
    set work.credit_train_nolabel
        work.credit_test_labeled;
run;

/* Remove records with missing raw keys before hashing/masking. */
data work.credit_combined_noempty;
    set work.credit_combined_raw;

    if missing(Loan_ID) then delete;
    if missing(Customer_ID) then delete;
run;

/* Standardize text and create privacy-safe keys. The raw GUID fields are
   dropped after producing masked display IDs and MD5-based join keys. */
data work.credit_combined_standardized;
    length Loan_Key Customer_Key $32
           Masked_Loan_ID Masked_Customer_ID $20;

    set work.credit_combined_noempty;

    Loan_Key     = put(md5(strip(Loan_ID)), $hex32.);
    Customer_Key = put(md5(strip(Customer_ID)), $hex32.);

    Masked_Loan_ID = cats("LOAN-XXXX-",
                          substr(strip(Loan_ID),
                                 max(1, lengthn(strip(Loan_ID)) - 5),
                                 6));

    Masked_Customer_ID = cats("CUST-XXXX-",
                              substr(strip(Customer_ID),
                                     max(1, lengthn(strip(Customer_ID)) - 5),
                                     6));

    Term = propcase(compbl(strip(Term)));
    Home_Ownership = propcase(compbl(strip(Home_Ownership)));
    Purpose = propcase(compbl(strip(Purpose)));
    Years_in_current_job = strip(Years_in_current_job);

    if upcase(compress(Home_Ownership)) = "HAVEMORTGAGE" then
        Home_Ownership = "Home Mortgage";

    if upcase(strip(Purpose)) = "OTHER" then
        Purpose = "Other";

    drop Loan_ID Customer_ID;
run;

/* Fix placeholder and invalid numerical values. */
data work.credit_combined_fixed;
    set work.credit_combined_standardized;

    Bankruptcies_Num = input(cats(Bankruptcies), ?? best32.);
    Tax_Liens_Num    = input(cats(Tax_Liens), ?? best32.);

    /* 99999999 is a known placeholder, not a real loan amount. */
    if Current_Loan_Amount = 99999999 then Current_Loan_Amount = .;

    /* Some credit scores appear to be multiplied by 10. */
    if Credit_Score > 850 then Credit_Score = Credit_Score / 10;

    /* Keep only valid credit score range values. */
    if Credit_Score < 300 or Credit_Score > 850 then Credit_Score = .;

    /* Remove impossible negative values. */
    if Annual_Income < 0 then Annual_Income = .;
    if Monthly_Debt < 0 then Monthly_Debt = .;
    if Years_of_Credit_History < 0 then Years_of_Credit_History = .;
    if Number_of_Open_Accounts < 0 then Number_of_Open_Accounts = .;
    if Number_of_Credit_Problems < 0 then Number_of_Credit_Problems = .;
    if Current_Credit_Balance < 0 then Current_Credit_Balance = .;
    if Maximum_Open_Credit < 0 then Maximum_Open_Credit = .;

    if Bankruptcies_Num < 0 then Bankruptcies_Num = .;
    if Tax_Liens_Num < 0 then Tax_Liens_Num = .;

    /* Missing delinquency history is treated as no recent delinquency record. */
    if missing(Months_since_last_delinquent) then Months_since_last_delinquent = 0;

    drop Bankruptcies Tax_Liens;
    rename Bankruptcies_Num = Bankruptcies
           Tax_Liens_Num    = Tax_Liens;
run;

/* Convert job tenure text into a numeric field. */
data work.credit_combined_jobyears;
    set work.credit_combined_fixed;

    length Job_Text $20;
    Job_Text = strip(Years_in_current_job);

    if Job_Text = "10+ years" then Job_Years_Num = 10;
    else if Job_Text = "< 1 year" then Job_Years_Num = 0;
    else if missing(Job_Text) then Job_Years_Num = .;
    else Job_Years_Num = input(compress(Job_Text, , 'kd'), ?? 8.);

    drop Job_Text;
run;

/* Remove rows missing fields needed for reliable reporting and modeling. */
data work.credit_combined_nonull;
    set work.credit_combined_jobyears;

    if missing(Loan_Key) then delete;
    if missing(Customer_Key) then delete;
    if missing(Current_Loan_Amount) then delete;
    if missing(Term) then delete;
    if missing(Credit_Score) then delete;
    if missing(Annual_Income) then delete;
    if missing(Years_of_Credit_History) then delete;
    if missing(Monthly_Debt) then delete;
    if missing(Purpose) then delete;
run;

/* Remove duplicate loan records using the privacy-safe loan key. */
proc sort data=work.credit_combined_nonull
    out=MYLIB.credit_combined_clean
    nodupkey;
    by Loan_Key;
run;

proc contents data=MYLIB.credit_combined_clean;
    title "Stage 2 QC: Cleaned Combined Dataset Structure";
run;

proc sql;
    title "Stage 2 QC: Row Count After Cleaning";

    select "Clean Combined Table" as Table_Name length=30,
           count(*) as Total_Rows
    from MYLIB.credit_combined_clean;
quit;

title;

/*==========================================================================
  STAGE 3: DATA TRANSFORMATIONS
  Purpose: Split one complex table into user and loan tables, sort by keys,
           merge them back using MERGE/BY with IN= tracking variables, and
           create an analysis subset for high-value reporting.
==========================================================================*/

/* User table: borrower-level attributes. */
data work.user_table_stage;
    set MYLIB.credit_combined_clean;

    keep
        Customer_Key
        Masked_Customer_ID
        Credit_Score
        Annual_Income
        Years_in_current_job
        Job_Years_Num
        Home_Ownership
        Monthly_Debt
        Years_of_Credit_History
        Months_since_last_delinquent
        Number_of_Open_Accounts
        Number_of_Credit_Problems
        Current_Credit_Balance
        Maximum_Open_Credit
        Bankruptcies
        Tax_Liens;
run;

proc sort data=work.user_table_stage
    out=MYLIB.user_table
    nodupkey;
    by Customer_Key;
run;

/* Loan table: loan-level attributes. */
data work.loan_table_stage;
    set MYLIB.credit_combined_clean;

    keep
        Loan_Key
        Customer_Key
        Masked_Loan_ID
        Data_Source
        Current_Loan_Amount
        Term
        Purpose;
run;

proc sort data=work.loan_table_stage
    out=MYLIB.loan_table
    nodupkey;
    by Loan_Key;
run;

/* Sort by the relational key before merging. */
proc sort data=MYLIB.user_table
    out=work.user_table_sorted;
    by Customer_Key;
run;

proc sort data=MYLIB.loan_table
    out=work.loan_table_sorted;
    by Customer_Key;
run;

/* Inner join through DATA step MERGE using IN= coordinate tracking. */
data MYLIB.credit_merged_demo;
    merge work.loan_table_sorted(in=inLoan)
          work.user_table_sorted(in=inUser);
    by Customer_Key;

    if inLoan and inUser;
run;

/* Unmatched loans are kept as a QC table for the technical defense. */
data work.unmatched_loans;
    merge work.loan_table_sorted(in=inLoan)
          work.user_table_sorted(in=inUser);
    by Customer_Key;

    if inLoan and not inUser;
run;

/* Explicit subsetting step: the full merged table remains available, while
   this analysis base filters extreme annual-income outliers from reporting. */
data MYLIB.credit_analysis_base;
    set MYLIB.credit_merged_demo;

    where Annual_Income <= &MAX_ANALYSIS_INCOME;

    drop Loan_Key Customer_Key;
run;

proc contents data=MYLIB.credit_merged_demo;
    title "Stage 3 QC: Merged Credit Dataset Structure";
run;

proc sql;
    title "Stage 3 QC: Table Row Counts After Split, Merge, and Subset";

    select "User Table" as Table_Name length=35,
           count(*) as Total_Rows
    from MYLIB.user_table

    union all

    select "Loan Table" as Table_Name length=35,
           count(*) as Total_Rows
    from MYLIB.loan_table

    union all

    select "Merged Full Table" as Table_Name length=35,
           count(*) as Total_Rows
    from MYLIB.credit_merged_demo

    union all

    select "Analysis Subset" as Table_Name length=35,
           count(*) as Total_Rows
    from MYLIB.credit_analysis_base

    union all

    select "Unmatched Loan QC" as Table_Name length=35,
           count(*) as Total_Rows
    from work.unmatched_loans;
quit;

proc print data=MYLIB.credit_analysis_base(obs=10);
    title "Stage 3 QC: First 10 Rows of Analysis Subset";
run;

title;

/*==========================================================================
  STAGE 4: CALCULATIONS
  Purpose: Build continuous indicators, perform sequential arithmetic, use an
           array to sum derogatory credit marks, and derive a binary risk flag.
==========================================================================*/

data MYLIB.credit_calculated;
    set MYLIB.credit_analysis_base;

    /* Continuous indicator: annualized debt burden. */
    if Annual_Income > 0 then Debt_To_Income = (Monthly_Debt * 12) / Annual_Income;
    else Debt_To_Income = .;

    /* Continuous indicator: credit utilization ratio. */
    if Maximum_Open_Credit > 0 then Credit_Utilization = Current_Credit_Balance / Maximum_Open_Credit;
    else Credit_Utilization = .;

    /* Sequential/compounding-style calculations for reporting. */
    Projected_Annual_Debt = Monthly_Debt * 12;
    Estimated_Free_Income = Annual_Income - Projected_Annual_Debt;

    /* Array logic over credit-history problem columns. */
    array credit_vars{3} Number_of_Credit_Problems Bankruptcies Tax_Liens;

    Total_Derogatory_Marks = 0;

    do i = 1 to dim(credit_vars);
        if missing(credit_vars{i}) then credit_vars{i} = 0;
        Total_Derogatory_Marks = Total_Derogatory_Marks + credit_vars{i};
    end;

    drop i;

    if Total_Derogatory_Marks > 0 or Credit_Utilization > 0.85 then
        Risk_Flag = 1;
    else
        Risk_Flag = 0;
run;

proc freq data=MYLIB.credit_calculated;
    tables Risk_Flag Total_Derogatory_Marks / missing;
    title "Stage 4 QC: Risk Flag and Derogatory Marks Distribution";
run;

proc means data=MYLIB.credit_calculated n mean median min max maxdec=2;
    var Current_Loan_Amount Annual_Income Debt_To_Income Credit_Utilization;
    title "Stage 4 QC: Core Calculation Summary";
run;

title;

/*==========================================================================
  STAGE 5: APPLYING SAS TECHNIQUES
  Required advanced SAS methods demonstrated here:
      1. PROC FORMAT custom category bins
      2. PROC MEANS / PROC FREQ analytical summarization
      3. Macro automation for parameter-swap defense
      4. PROC SGPLOT visual representation
==========================================================================*/

/*------------------------------
  Technique 1: Custom Formatting
------------------------------*/
proc format;
    value CREDITF
        low - <580 = "Poor"
        580 - 669  = "Fair"
        670 - 739  = "Good"
        740 - high = "Excellent"
        other      = "Unclassified";

    value RISKF
        0     = "Standard"
        1     = "Review"
        other = "Unknown";
run;

data MYLIB.credit_stage5;
    set MYLIB.credit_calculated;

    length Credit_Tier $15 Risk_Label $12;

    Credit_Tier = put(Credit_Score, CREDITF.);
    Risk_Label  = put(Risk_Flag, RISKF.);

    if Credit_Tier = "Poor" then Credit_Tier_Order = 1;
    else if Credit_Tier = "Fair" then Credit_Tier_Order = 2;
    else if Credit_Tier = "Good" then Credit_Tier_Order = 3;
    else if Credit_Tier = "Excellent" then Credit_Tier_Order = 4;
    else Credit_Tier_Order = 5;

    format Credit_Score CREDITF.
           Risk_Flag RISKF.
           Debt_To_Income Percent8.2
           Credit_Utilization Percent8.2
           Current_Loan_Amount Dollar12.2
           Annual_Income Dollar12.2
           Monthly_Debt Dollar12.2;
run;

proc freq data=MYLIB.credit_stage5;
    tables Credit_Tier Risk_Label Purpose / missing;
    title "Stage 5 QC: Formatted Category Distributions";
run;

/*--------------------------------------------
  Technique 2: Analytical Summarization
--------------------------------------------*/
proc means data=MYLIB.credit_stage5 n mean median maxdec=2;
    class Credit_Tier;
    var Current_Loan_Amount Debt_To_Income Credit_Utilization;
    title "Stage 5 Technique: PROC MEANS by Credit Tier";
run;

proc freq data=MYLIB.credit_stage5;
    tables Credit_Tier*Risk_Label / norow nocol nopercent;
    title "Stage 5 Technique: PROC FREQ Credit Tier by Risk Label";
run;

/*--------------------------------------------
  Technique 3: Macro Automation
  This macro supports the live parameter swap defense.
--------------------------------------------*/
%macro AnalyzeLoanRisk(TargetPurpose=Debt Consolidation,
                       MinCreditScore=300,
                       OutTable=MYLIB.macro_risk_summary);

    title "Macro Risk Analysis: Purpose=&TargetPurpose | Minimum Credit Score=&MinCreditScore";

    proc sql;
        create table &OutTable as
        select
            Credit_Tier,
            count(*) as Loan_Count,
            avg(Current_Loan_Amount) as Avg_Loan_Amount format=dollar12.2,
            avg(Debt_To_Income) as Avg_Debt_To_Income format=percent8.2,
            avg(Credit_Utilization) as Avg_Credit_Utilization format=percent8.2,
            avg(Risk_Flag) as Risk_Rate format=percent8.2
        from MYLIB.credit_stage5
        where upcase(Purpose) = upcase("&TargetPurpose")
          and Credit_Score >= &MinCreditScore
        group by Credit_Tier
        order by calculated Risk_Rate desc;
    quit;

    proc print data=&OutTable;
    run;

    title;

%mend AnalyzeLoanRisk;

%AnalyzeLoanRisk(TargetPurpose=Debt Consolidation,
                 MinCreditScore=300,
                 OutTable=MYLIB.macro_debt_consolidation);

%AnalyzeLoanRisk(TargetPurpose=Home Improvements,
                 MinCreditScore=300,
                 OutTable=MYLIB.macro_home_improvements);

/*--------------------------------------------
  Technique 4: Visual Representation
--------------------------------------------*/
proc sort data=MYLIB.credit_stage5
    out=work.credit_stage5_for_charts;
    by Credit_Tier_Order;
run;

proc sgplot data=work.credit_stage5_for_charts;
    vbar Credit_Tier /
        response=Current_Loan_Amount
        stat=mean
        datalabel;

    xaxis discreteorder=data label="Credit Tier";
    yaxis label="Average Current Loan Amount" grid;

    title "Average Loan Amount by Credit Tier";
    title2 "Analysis subset excludes extreme annual-income outliers above &MAX_ANALYSIS_INCOME";
run;

proc sgplot data=MYLIB.credit_stage5;
    scatter x=Annual_Income y=Current_Loan_Amount /
        group=Home_Ownership
        transparency=0.3
        markerattrs=(size=7);

    xaxis label="Annual Income" grid;
    yaxis label="Current Loan Amount" grid;

    title "Annual Income vs. Loan Amount by Home Ownership";
    title2 "Source: MYLIB.credit_stage5";
run;

title;

/*==========================================================================
  STAGE 6: RESULTS & INSIGHTS OUTPUTS
  Purpose: Generate clean summary tables that support three strategic
           findings for the report and class presentation.
==========================================================================*/

proc sql;
    create table MYLIB.insight_1_credit_tier as
    select
        min(Credit_Tier_Order) as Tier_Order,
        Credit_Tier,
        count(*) as Loan_Count,
        avg(Current_Loan_Amount) as Avg_Loan_Amount format=dollar12.2,
        avg(Annual_Income) as Avg_Annual_Income format=dollar12.2,
        avg(Debt_To_Income) as Avg_Debt_To_Income format=percent8.2,
        avg(Credit_Utilization) as Avg_Credit_Utilization format=percent8.2,
        avg(Risk_Flag) as Risk_Rate format=percent8.2
    from MYLIB.credit_stage5
    group by Credit_Tier
    order by Tier_Order;

    create table MYLIB.insight_2_purpose_risk as
    select
        Purpose,
        count(*) as Loan_Count,
        avg(Current_Loan_Amount) as Avg_Loan_Amount format=dollar12.2,
        avg(Debt_To_Income) as Avg_Debt_To_Income format=percent8.2,
        avg(Credit_Utilization) as Avg_Credit_Utilization format=percent8.2,
        avg(Risk_Flag) as Risk_Rate format=percent8.2
    from MYLIB.credit_stage5
    group by Purpose
    having calculated Loan_Count >= 100
    order by calculated Risk_Rate desc;

    create table MYLIB.insight_3_home_ownership as
    select
        Home_Ownership,
        count(*) as Borrower_Count,
        avg(Credit_Score) as Avg_Credit_Score format=8.2,
        avg(Annual_Income) as Avg_Annual_Income format=dollar12.2,
        avg(Current_Loan_Amount) as Avg_Loan_Amount format=dollar12.2,
        avg(Debt_To_Income) as Avg_Debt_To_Income format=percent8.2,
        avg(Risk_Flag) as Risk_Rate format=percent8.2
    from MYLIB.credit_stage5
    group by Home_Ownership
    order by calculated Risk_Rate desc;
quit;

proc print data=MYLIB.insight_1_credit_tier noobs;
    title "Insight Output 1: Credit Tier Summary";
run;

proc print data=MYLIB.insight_2_purpose_risk(obs=10) noobs;
    title "Insight Output 2: Highest Risk Loan Purposes";
run;

proc print data=MYLIB.insight_3_home_ownership noobs;
    title "Insight Output 3: Home Ownership Risk Summary";
run;

title;
footnote;

/*==========================================================================
  END OF PIPELINE
  Permanent MYLIB tables produced by this script include:
      - credit_combined_clean
      - user_table
      - loan_table
      - credit_merged_demo
      - credit_analysis_base
      - credit_calculated
      - credit_stage5
      - macro_debt_consolidation
      - macro_home_improvements
      - insight_1_credit_tier
      - insight_2_purpose_risk
      - insight_3_home_ownership

  Raw imported tables still exist only as ingestion proof. All cleaned,
  merged, calculated, macro, and insight outputs use masked IDs and/or
  hashed keys instead of raw Loan_ID / Customer_ID values.
==========================================================================*/
