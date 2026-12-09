# Database: TimescaleDB on Tiger Cloud

## Why

First hands-on use of TimescaleDB for an automation data source: log the UR3e cell, keep the latest values, and drive a status dashboard (current status, last fault, cycles per hour) that can be viewed without Ignition.

A local TimescaleDB install on Windows was abandoned because of install problems, so the project uses Tiger Cloud (hosted TimescaleDB). Local PostgreSQL 17 stays installed separately.

## Service

| Item | Value |
|---|---|
| Service name | `ur3e-cell` |
| Region | us-east-1 |
| Database | `tsdb` |
| User | `tsdbadmin` |
| SSL | Required |
| Password | **Not in this repository.** Keep it in your password manager. |

The host and port come from your own Tiger Cloud service page. Do not commit them with credentials.

## Schema

Applied from `TimescaleDBDocs/schema.sql` in the Tiger Console Data View. The SQL file is the authority; the descriptions below come from the design draft of the schema.

| Object | Type | Purpose |
|---|---|---|
| `cell_current` | Table | One row per tag, updated in place: `tag_name` (primary key), `value` (double precision), `quality`, `updated_at` |
| `cell_history` | Hypertable | Every logged tag change: `t_stamp`, `tag_name`, `value`, `quality`. Booleans are stored as 1 and 0. 7-day chunks, compression after 14 days, retention 180 days |
| `cell_history_1min` | Continuous aggregate | One-minute min, avg, max and sample count per tag, refreshed every minute |
| `cycle_log` | Table | One row per cycle: `cycle_id`, `started_at`, `ended_at`, `part_count`, `fault_code`, `outcome` (`running`, `complete` or `fault`) |
| `cell_current_wide` | View | The current values as one wide row |

## Ignition side

- Gateway connection `UR3eDB`, PostgreSQL JDBC: `jdbc:postgresql://<host>:<port>/tsdb?sslmode=require`, user `tsdbadmin`. A first attempt failed with "password authentication failed"; re-entering the password fixed it.
- Gateway Event > **Tag Change** script `UR3eToTimescale` in project `UR3eCell`. Trigger: Value only. Tag path: `[default]UR3e/*`. It filters to the 15 logged tag names (listed in [ignition-hmi.md](ignition-hmi.md)) and writes only Good-quality values, so with the PLC link down nothing is written.
- Writes: an upsert into `cell_current`, an insert into `cell_history`, and `cycle_log` rows. A `cycle_log` row opens when `PP_Sts_State` goes to 2 and closes when it leaves 2, marked `complete` or `fault`.
- In the original draft of the script, `PP_Rob_Heartbeat` was kept in `cell_current` but left out of `cell_history`, because it changes constantly. Check the deployed script for the final behaviour.
- In Ignition 8.3 the editor locks the `def onTagChange(initialChange, newValue, previousValue, event, executionCount):` line, so all code (constants and helper functions) sits inside the body, indented.
- The Designer's Database Query Browser needed its datasource list refreshed to show `UR3eDB`. No project default datasource is set.

## Dashboard

The dashboard is built in the Tiger Cloud **Data View** ("UR3e Cell Dashboard"), not in Ignition, so it can be opened from anywhere. It has a cycles-per-hour chart and a cell-status tile, both from SQL over `cycle_log`, `cell_history` and the aggregate. Data View does not refresh on its own; reload it to see new rows.

## Verified

Live cycles from the cell were logged to Tiger Cloud, with cycle count, part count and fault codes appearing in the tables.

## Operational notes

- When the PLC link is down, the `UR3e` tags read Bad quality, so nothing is written. Rows appear only after the tags return to Good.
- If the password was ever shown on screen or shared, rotate it in the Tiger service settings and update the Gateway connection.
