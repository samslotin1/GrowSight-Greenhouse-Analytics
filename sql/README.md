# PostgreSQL setup

Use a new dedicated database, not an existing production/development database. This reconstructed schema is based on the committed Python scripts and dataset; it is not a migration or recovery of the original database schema.

From the repository root:

```shell
createdb -U postgres growsight_warehouse
psql -U postgres -d growsight_warehouse -v ON_ERROR_STOP=1 -f sql/setup.sql
psql -U postgres -d growsight_warehouse -v ON_ERROR_STOP=1 -f sql/checks.sql
```

Run the setup again in the same demo database to upsert the reference rows and refresh the snapshot. It does not remove extra records or alter existing incompatible table definitions. Use a fresh database if you have older objects. The script loads the canonical CSV through client-side `\copy`; the relative path requires running from the repository root.

The dataset is simulated. Expected figures: 150 production batches, 33 with observed loss >=10%, 117 below 10%, and a simple mean batch loss of 7.60%. No sensor observations are seeded; run the simulator to populate them.

The warehouse fact object is a relational view over the staging table in this reconstructed implementation. It may differ in column names/types from the historical PBIX data model. Reconnect and verify that model in Power BI Desktop.
