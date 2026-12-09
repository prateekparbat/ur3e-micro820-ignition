-- UR3e + Micro820P pick-and-place cell: TimescaleDB schema (Tiger Cloud, db "tsdb")
-- Reconstructed from the live service's catalog (columns, indexes, policies, view/cagg definitions).
-- No connection details or credentials are stored in this repo.

-- 1. Latest value per tag (upserted by the Ignition Gateway Tag Change script)
CREATE TABLE cell_current (
    tag_name   text             NOT NULL,
    value      double precision,
    quality    text             NOT NULL DEFAULT 'Good',
    updated_at timestamptz      NOT NULL DEFAULT now(),
    PRIMARY KEY (tag_name)                      -- cell_current_pkey
);

-- 2. Full history of every tag change (hypertable, 7-day chunks)
CREATE TABLE cell_history (
    t_stamp  timestamptz      NOT NULL,
    tag_name text             NOT NULL,
    value    double precision,
    quality  text             NOT NULL DEFAULT 'Good'
);
SELECT create_hypertable('cell_history', 't_stamp', chunk_time_interval => INTERVAL '7 days');
CREATE INDEX cell_history_t_stamp_idx ON cell_history (t_stamp DESC);
CREATE INDEX cell_history_tag_time    ON cell_history (tag_name, t_stamp DESC);

-- 3. One row per pick-and-place cycle (opened when PP_Sts_State -> 2, closed on completion/fault)
CREATE TABLE cycle_log (
    id         bigserial   PRIMARY KEY,         -- cycle_log_pkey
    cycle_id   integer,
    started_at timestamptz NOT NULL DEFAULT now(),
    ended_at   timestamptz,
    part_count integer,
    fault_code integer,
    outcome    text        NOT NULL DEFAULT 'running'   -- running | complete | fault
);
CREATE INDEX cycle_log_started ON cycle_log (started_at DESC);

-- 4. Wide "one row" view of the current cell state (used by the dashboard)
CREATE VIEW cell_current_wide AS
SELECT max(updated_at) AS updated_at,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_State')       AS state,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_FaultCode')   AS fault_code,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_CycleId')     AS cycle_id,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_PartCount')   AS part_count,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_HbOk')        AS hb_ok,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_Synced')      AS synced,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_SysReady')    AS sys_ready,
       max(value) FILTER (WHERE tag_name = 'PP_Sts_PlaceBlocked') AS place_blocked,
       max(value) FILTER (WHERE tag_name = 'PP_Rob_State')       AS rob_state,
       max(value) FILTER (WHERE tag_name = 'PP_Rob_Done')        AS rob_done,
       max(value) FILTER (WHERE tag_name = 'PP_Rob_AtPlace')     AS rob_at_place,
       max(value) FILTER (WHERE tag_name = 'PP_Rob_Heartbeat')   AS rob_heartbeat,
       max(value) FILTER (WHERE tag_name = 'PP_In_PartSensor')   AS part_sensor,
       max(value) FILTER (WHERE tag_name = 'PP_In_PlaceSensor')  AS place_sensor,
       max(value) FILTER (WHERE tag_name = 'PP_Cmd_AutoEnable')  AS auto_enable
FROM cell_current;

-- 5. Continuous aggregate: 1-minute min/avg/max per tag
CREATE MATERIALIZED VIEW cell_history_1min
WITH (timescaledb.continuous) AS
SELECT time_bucket(INTERVAL '1 minute', t_stamp) AS bucket,
       tag_name,
       min(value) AS v_min,
       avg(value) AS v_avg,
       max(value) AS v_max,
       count(*)   AS samples
FROM cell_history
GROUP BY 1, tag_name
WITH NO DATA;

-- 6. Policies (as configured on the live service)
SELECT add_continuous_aggregate_policy('cell_history_1min',
       start_offset => INTERVAL '1 hour', end_offset => INTERVAL '1 minute',
       schedule_interval => INTERVAL '1 minute');
ALTER TABLE cell_history SET (timescaledb.compress, timescaledb.compress_segmentby = 'tag_name');
SELECT add_compression_policy('cell_history', INTERVAL '14 days');   -- runs every 12 h
SELECT add_retention_policy('cell_history',   INTERVAL '180 days');  -- runs every 1 day
