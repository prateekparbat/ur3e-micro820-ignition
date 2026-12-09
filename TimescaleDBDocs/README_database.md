# Database layer: TimescaleDB on Tiger Cloud

Pipeline: Micro820P (Modbus TCP) -> Ignition 8.3 (OPC UA tags `[default]UR3e/*`) -> Gateway Tag Change script `UR3eToTimescale` (DB connection `UR3eDB`) -> TimescaleDB service `ur3e-cell`.

| Object | Type | Purpose |
|---|---|---|
| `cell_current` | table | Latest value per tag (upsert) |
| `cell_history` | hypertable (7-day chunks) | Every tag change; compressed after 14 d, dropped after 180 d |
| `cycle_log` | table | One row per pick-and-place cycle with outcome |
| `cell_current_wide` | view | One-row snapshot used by the dashboard |
| `cell_history_1min` | continuous aggregate | 1-minute min/avg/max per tag |

`schema.sql` recreates all of this. No hostnames, users, or passwords are included.

## Sample data (logged 2026-12-02, UTC)
- `sample_data/cell_history_through_2026-12-02.csv`: 81 rows, 22:53:30 to 23:19:00
- `sample_data/cycle_log.csv`: 4 completed cycles (23:11 to 23:19), parts 0 to 4
- `sample_data/cell_current.csv`: 13 tags, last snapshot (heartbeat updated 2026-12-03 00:53 UTC)

## Dashboard
"UR3e Cell Dashboard" in the Tiger Cloud Data View: Cycles per hour (24 h), Parts produced, Last fault code, Avg cycle time (s). See `dashboard_screenshot.png`.

Alarms and trends on TimescaleDB are planned for later.
