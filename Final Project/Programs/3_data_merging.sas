options validvarname=v7;

%let path=~/Essentials_SAS/Final Project/Dataset;

libname proj "&path";

proc datasets library=work kill nolist;
quit;


proc sort data=proj.user_table
    out=work.user_table_sorted;
    by Customer_ID;
run;

proc sort data=proj.loan_table
    out=work.loan_table_sorted;
    by Customer_ID;
run;


/* merge tables */

data proj.credit_merged_demo;
    merge work.loan_table_sorted(in=inLoan)
          work.user_table_sorted(in=inUser);
    by Customer_ID;


    if inLoan and inUser;
run;


/* verify */
proc contents data=proj.credit_merged_demo;
    title "Merged Credit Dataset Structure";
run;

proc sql;
    title "Row Count Comparison";

    select "Loan Table" as Table_Name,
           count(*) as Total_Rows
    from proj.loan_table

    union all

    select "User Table" as Table_Name,
           count(*) as Total_Rows
    from proj.user_table

    union all

    select "Merged Demo Table" as Table_Name,
           count(*) as Total_Rows
    from proj.credit_merged_demo;
quit;




data work.unmatched_loans;
    merge work.loan_table_sorted(in=inLoan)
          work.user_table_sorted(in=inUser);
    by Customer_ID;

    if inLoan and not inUser;
run;

proc print data=work.unmatched_loans(obs=10);
    title "Unmatched Loan Records";
run;



proc print data=proj.credit_merged_demo(obs=10);
    title "First 10 Rows of Merged Credit Dataset";
run;

proc datasets library=work kill nolist;
quit;