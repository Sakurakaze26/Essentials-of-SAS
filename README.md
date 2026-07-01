# Credit Dataset SAS Project

This project contains SAS programs for importing, preprocessing, splitting, and merging a credit dataset using SAS OnDemand / SAS Studio.

The project uses two original CSV files:

- `credit_train.csv`
- `credit_test.csv`

The workflow is separated into three SAS programs:

1. `1_data_ingestion.sas`
2. `2_data_preprocessing.sas`
3. `3_data_merging.sas`

Run them in order.

---

## Folder Setup

Before running the SAS programs, create the following folder structure in SAS Studio:

```text
Essentails of SAS
└── Final Project
    ├── Dataset
    │   ├── credit_train.csv
    │   └── credit_test.csv
    └── Programs
        ├── 1_data_ingestion.sas
        ├── 2_data_preprocessing.sas
        └── 3_data_merging.sas
```
If this didn't run on your environment, I'm betting my right kidney that it's a file path problem.
