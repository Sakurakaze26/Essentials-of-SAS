options validvarname=v7;

/* project path */
%let path=~/Essentials_SAS/Final Project/Dataset;

/* project library */
libname proj "&path";

proc datasets library=work kill nolist;
quit;

/* remove target label from train */
data work.credit_train_nolabel;
    set proj.credit_train_raw;
    drop Loan_Status;
run;


/* combine train and test directly */
data work.credit_combined_raw;
    set work.credit_train_nolabel
        proj.credit_test_raw;
run;


/* remove records that have no key column entry */
data work.credit_combined_noempty;
    set work.credit_combined_raw;

    if missing(Loan_ID) then delete;
    if missing(Customer_ID) then delete;
run;


/* standardize text */
data work.credit_combined_standardized;
    set work.credit_combined_noempty;

    Term = strip(Term);
    Home_Ownership = strip(Home_Ownership);
    Purpose = strip(Purpose);
    Years_in_current_job = strip(Years_in_current_job);

    if Home_Ownership = "HaveMortgage" then Home_Ownership = "Home Mortgage";

    if lowcase(Purpose) = "other" then Purpose = "Other";
run;


/* fix placeholder and incorrect values */
data work.credit_combined_fixed;
    set work.credit_combined_standardized;

    /* Convert NA text values to numeric missing values */
    Bankruptcies_Num = input(cats(Bankruptcies), ?? best32.);
    Tax_Liens_Num = input(cats(Tax_Liens), ?? best32.);

    /* 99999999 appears to be a placeholder, not a real loan amount */
    if Current_Loan_Amount = 99999999 then Current_Loan_Amount = .;

    /* fix credit scores that appear multiplied by 10 */
    if Credit_Score > 850 then Credit_Score = Credit_Score / 10;

    /* validate credit score range */
    if Credit_Score < 300 or Credit_Score > 850 then Credit_Score = .;

    /* remove impossible negative values */
    if Annual_Income < 0 then Annual_Income = .;
    if Monthly_Debt < 0 then Monthly_Debt = .;
    if Years_of_Credit_History < 0 then Years_of_Credit_History = .;
    if Number_of_Open_Accounts < 0 then Number_of_Open_Accounts = .;
    if Number_of_Credit_Problems < 0 then Number_of_Credit_Problems = .;
    if Current_Credit_Balance < 0 then Current_Credit_Balance = .;
    if Maximum_Open_Credit < 0 then Maximum_Open_Credit = .;

    if Bankruptcies_Num < 0 then Bankruptcies_Num = .;
    if Tax_Liens_Num < 0 then Tax_Liens_Num = .;

    drop Bankruptcies Tax_Liens;
    rename Bankruptcies_Num = Bankruptcies
           Tax_Liens_Num = Tax_Liens;
run;


/* convert years in current job to numeric */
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


/* engineered columns */
data work.credit_combined_features;
    set work.credit_combined_jobyears;

    /* debt-to-income ratio */
    if Annual_Income > 0 then Debt_To_Income = (Monthly_Debt * 12) / Annual_Income;
    else Debt_To_Income = .;

    /* credit utilization ratio */
    if Maximum_Open_Credit > 0 then Credit_Utilization = Current_Credit_Balance / Maximum_Open_Credit;
    else Credit_Utilization = .;
run;


/* remove rows with missing values in important fields only */
data work.credit_combined_nonull;
    set work.credit_combined_features;

    if missing(Loan_ID) then delete;
    if missing(Customer_ID) then delete;
    if missing(Current_Loan_Amount) then delete;
    if missing(Term) then delete;
    if missing(Credit_Score) then delete;
    if missing(Annual_Income) then delete;
    if missing(Years_of_Credit_History) then delete;
    if missing(Monthly_Debt) then delete;
    if missing(Purpose) then delete;
run;


/* remove duplicates */
proc sort data=work.credit_combined_nonull
    out=proj.credit_combined_clean
    nodupkey;
    by Loan_ID;
run;


/* split dataset into loan and user tables */


/* user table */
data work.user_table_stage;
    set proj.credit_combined_clean;

    keep
        Customer_ID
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
        Tax_Liens
        Debt_To_Income
        Credit_Utilization;
run;


proc sort data=work.user_table_stage
    out=proj.user_table
    nodupkey;
    by Customer_ID;
run;


/* loan table */
data proj.loan_table;
    set proj.credit_combined_clean;

    keep
        Loan_ID
        Customer_ID
        Current_Loan_Amount
        Term
        Purpose;
run;


proc sort data=proj.loan_table
    nodupkey;
    by Loan_ID;
run;


/* verify split tables */

proc contents data=proj.user_table;
    title "User Table Structure";
run;

proc contents data=proj.loan_table;
    title "Loan Table Structure";
run;

proc sql;
    title "Table Row Counts After Splitting";

    select "Clean Combined Table" as Table_Name,
           count(*) as Total_Rows
    from proj.credit_combined_clean

    union all

    select "User Table" as Table_Name,
           count(*) as Total_Rows
    from proj.user_table

    union all

    select "Loan Table" as Table_Name,
           count(*) as Total_Rows
    from proj.loan_table;
quit;

proc print data=proj.user_table(obs=10);
    title "First 10 Rows of User Table";
run;

proc print data=proj.loan_table(obs=10);
    title "First 10 Rows of Loan Table";
run;

proc datasets library=work kill nolist;
quit;
