-- Run from the repository root against a dedicated demo database.
-- psql -d growsight_warehouse -v ON_ERROR_STOP=1 -f sql/setup.sql
\set ON_ERROR_STOP on
BEGIN;

CREATE TABLE IF NOT EXISTS public.dim_species (
    species_id integer PRIMARY KEY,
    species_name text NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS public.dim_zone (
    zone_id integer PRIMARY KEY,
    zone_name text NOT NULL UNIQUE,
    target_temperature_c numeric(5,2) NOT NULL
);
CREATE TABLE IF NOT EXISTS public.dim_date (
    date_id integer PRIMARY KEY,
    full_date date NOT NULL UNIQUE,
    year integer NOT NULL,
    month integer NOT NULL,
    day integer NOT NULL
);
INSERT INTO public.dim_species VALUES (1,'Tomato'),(2,'Cucumber'),(3,'Pepper')
ON CONFLICT (species_id) DO UPDATE SET species_name = EXCLUDED.species_name;
INSERT INTO public.dim_zone VALUES
    (1,'North Glasshouse',24.0),(2,'South Tunnel',27.0),(3,'Propagation Room',23.0)
ON CONFLICT (zone_id) DO UPDATE SET zone_name = EXCLUDED.zone_name,
    target_temperature_c = EXCLUDED.target_temperature_c;
INSERT INTO public.dim_date
SELECT to_char(d,'YYYYMMDD')::integer, d::date,
       extract(year FROM d)::integer, extract(month FROM d)::integer,
       extract(day FROM d)::integer
FROM generate_series('2026-02-01'::date, '2026-07-31'::date, interval '1 day') AS g(d)
ON CONFLICT (date_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.staging_growth (
    batch_id integer PRIMARY KEY,
    date date NOT NULL REFERENCES public.dim_date(full_date),
    species_id integer NOT NULL REFERENCES public.dim_species(species_id),
    zone_id integer NOT NULL REFERENCES public.dim_zone(zone_id),
    plants_planted integer NOT NULL CHECK (plants_planted > 0),
    plants_lost integer NOT NULL CHECK (plants_lost >= 0 AND plants_lost <= plants_planted),
    water_liters numeric(10,2) NOT NULL CHECK (water_liters >= 0),
    temperature_c numeric(6,2) NOT NULL,
    ph_level numeric(4,2) NOT NULL CHECK (ph_level BETWEEN 0 AND 14),
    ec_level numeric(6,2) NOT NULL CHECK (ec_level >= 0)
);
CREATE TEMP TABLE import_growth (LIKE public.staging_growth INCLUDING ALL) ON COMMIT DROP;
\copy import_growth(batch_id,date,species_id,zone_id,plants_planted,plants_lost,water_liters,temperature_c,ph_level,ec_level) FROM 'growsight_generated_batches.csv' WITH (FORMAT csv, HEADER true)
INSERT INTO public.staging_growth SELECT * FROM import_growth
ON CONFLICT (batch_id) DO UPDATE SET
    date = EXCLUDED.date, species_id = EXCLUDED.species_id,
    zone_id = EXCLUDED.zone_id, plants_planted = EXCLUDED.plants_planted,
    plants_lost = EXCLUDED.plants_lost, water_liters = EXCLUDED.water_liters,
    temperature_c = EXCLUDED.temperature_c, ph_level = EXCLUDED.ph_level,
    ec_level = EXCLUDED.ec_level;

CREATE TABLE IF NOT EXISTS public.sensor_readings (
    reading_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    reading_timestamp timestamp NOT NULL,
    zone_id integer NOT NULL REFERENCES public.dim_zone(zone_id),
    temperature_c numeric(6,2) NOT NULL,
    humidity_percent numeric(5,2) NOT NULL CHECK (humidity_percent BETWEEN 0 AND 100),
    ph_level numeric(4,2) NOT NULL CHECK (ph_level BETWEEN 0 AND 14),
    ec_level numeric(6,2) NOT NULL CHECK (ec_level >= 0)
);
CREATE INDEX IF NOT EXISTS sensor_zone_time_idx
ON public.sensor_readings(zone_id, reading_timestamp DESC);

-- A warehouse fact view avoids duplicating canonical measurements.
CREATE OR REPLACE VIEW public.fact_growth AS
SELECT s.batch_id, d.date_id, s.date, s.species_id, s.zone_id, s.plants_planted,
       s.plants_lost, s.water_liters, s.temperature_c, s.ph_level, s.ec_level
FROM public.staging_growth s JOIN public.dim_date d ON d.full_date = s.date;

CREATE OR REPLACE VIEW public.batch_risk_analysis AS
SELECT f.*, sp.species_name, z.zone_name,
       100.0 * f.plants_lost / NULLIF(f.plants_planted,0) AS loss_rate_percent,
       CASE WHEN 100.0 * f.plants_lost / NULLIF(f.plants_planted,0) >= 10
            THEN 'High Risk' ELSE 'Low Risk' END AS risk_level
FROM public.fact_growth f
JOIN public.dim_species sp USING (species_id)
JOIN public.dim_zone z USING (zone_id);

CREATE OR REPLACE VIEW public.top_risk_batches_by_zone AS
SELECT b.*, row_number() OVER (
    PARTITION BY zone_id ORDER BY loss_rate_percent DESC, batch_id
) AS zone_rank
FROM public.batch_risk_analysis b WHERE risk_level = 'High Risk';

CREATE MATERIALIZED VIEW IF NOT EXISTS public.batch_risk_snapshot AS
SELECT * FROM public.batch_risk_analysis;
REFRESH MATERIALIZED VIEW public.batch_risk_snapshot;

COMMIT;
