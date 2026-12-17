-- Run after sql/setup.sql. Raise an error on unexpected results.
\set ON_ERROR_STOP on
DO $$
DECLARE total integer; high_risk integer; avg_loss numeric;
BEGIN
    SELECT count(*), count(*) FILTER (WHERE risk_level = 'High Risk'),
           avg(loss_rate_percent)
    INTO total, high_risk, avg_loss FROM public.batch_risk_analysis;
    IF total <> 150 OR high_risk <> 33 OR round(avg_loss,2) <> 7.60 THEN
        RAISE EXCEPTION 'Unexpected demo dataset: total %, high risk %, mean loss %',
            total, high_risk, avg_loss;
    END IF;
    IF (SELECT count(*) FROM public.batch_risk_snapshot) <> total THEN
        RAISE EXCEPTION 'Snapshot count differs from risk analysis';
    END IF;
END $$;

SELECT risk_level, count(*) AS batches, round(avg(loss_rate_percent),2) AS avg_loss_percent
FROM public.batch_risk_analysis GROUP BY risk_level ORDER BY risk_level;
