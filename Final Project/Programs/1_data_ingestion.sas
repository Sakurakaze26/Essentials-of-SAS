options validvarname=v7;

/* project path */
%let path=~/Essentials_SAS/Final Project/Dataset;

/* project library */
libname proj "&path";

/* train dataset */
proc import datafile="&path/credit_train.csv"
    out=proj.credit_train_raw
    dbms=csv
    replace;
    guessingrows=max;
    getnames=yes;
run;

/* test dataset */
proc import datafile="&path/credit_test.csv"
    out=proj.credit_test_raw
    dbms=csv
    replace;
    guessingrows=max;
    getnames=yes;
run;

/* check */
proc contents data=proj.credit_train_raw;
    title "Train Dataset Structure";
run;

proc contents data=proj.credit_test_raw;
    title "Test Dataset Structure";
run;