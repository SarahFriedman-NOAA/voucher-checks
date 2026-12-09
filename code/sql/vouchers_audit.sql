-- =============================================================================
-- AUDIT TABLE + TRIGGER FOR RACE_DATA.VOUCHERS
-- =============================================================================
-- Run as RACE_DATA. Run the sections in order. Oracle 11g+ (sequence, no identity).
--
-- Naming: <col>_CURRENT = the row as it was BEFORE the change (:OLD)
--         <col>_UPDATE  = the row as it is AFTER the change  (:NEW)
--   Insert: _CURRENT is NULL.   Delete: _UPDATE is NULL.
--   UPDATEs that change nothing are not logged.
--   CHANGED_COLUMNS lists the columns that changed on an update.
--
-- Not captured: TRUNCATE, DDL, or someone disabling the trigger.
-- If VOUCHERS gains/renames columns, update the audit table and trigger.
-- =============================================================================


-- 1. Sequence
CREATE SEQUENCE race_data.audit_vouchers_seq START WITH 1 INCREMENT BY 1 CACHE 20;


-- 2. Audit table (CTAS copies exact datatypes/lengths from VOUCHERS, so the
--    trigger can never fail on a too-small audit column)
CREATE TABLE race_data.audit_vouchers AS
SELECT
  CAST(NULL AS NUMBER)           AS audit_id,
  CAST(NULL AS VARCHAR2(1))      AS action,           -- I / U / D
  CAST(NULL AS TIMESTAMP(6))     AS audit_ts,
  CAST(NULL AS VARCHAR2(128))    AS db_user,
  CAST(NULL AS VARCHAR2(128))    AS os_user,
  CAST(NULL AS VARCHAR2(256))    AS host,
  CAST(NULL AS VARCHAR2(64))     AS ip_address,
  CAST(NULL AS VARCHAR2(128))    AS module,
  CAST(NULL AS VARCHAR2(64))     AS client_info,      -- set from R, see step 6
  CAST(NULL AS VARCHAR2(4000))   AS changed_columns,
  hauljoin             AS hauljoin_current,
  new_id               AS new_id_current,
  new_species_code     AS new_species_code_current,
  catalog_num          AS catalog_num_current,
  region               AS region_current,
  cruise               AS cruise_current,
  year                 AS year_current,
  vessel_id            AS vessel_id_current,
  haul                 AS haul_current,
  voucher              AS voucher_current,
  field_id             AS field_id_current,
  field_species_code   AS field_species_code_current,
  n_specimens          AS n_specimens_current,
  standard_length_mm   AS standard_length_mm_current,
  weight_kg            AS weight_kg_current,
  preservative         AS preservative_current,
  collected_by         AS collected_by_current,
  id_date              AS id_date_current,
  taxonomist           AS taxonomist_current,
  notes                AS notes_current,
  hauljoin             AS hauljoin_update,
  new_id               AS new_id_update,
  new_species_code     AS new_species_code_update,
  catalog_num          AS catalog_num_update,
  region               AS region_update,
  cruise               AS cruise_update,
  year                 AS year_update,
  vessel_id            AS vessel_id_update,
  haul                 AS haul_update,
  voucher              AS voucher_update,
  field_id             AS field_id_update,
  field_species_code   AS field_species_code_update,
  n_specimens          AS n_specimens_update,
  standard_length_mm   AS standard_length_mm_update,
  weight_kg            AS weight_kg_update,
  preservative         AS preservative_update,
  collected_by         AS collected_by_update,
  id_date              AS id_date_update,
  taxonomist           AS taxonomist_update,
  notes                AS notes_update
FROM race_data.vouchers
WHERE 1 = 0;

ALTER TABLE race_data.audit_vouchers MODIFY (audit_id NOT NULL, action NOT NULL, audit_ts NOT NULL);
ALTER TABLE race_data.audit_vouchers ADD CONSTRAINT audit_vouchers_pk PRIMARY KEY (audit_id);
ALTER TABLE race_data.audit_vouchers ADD CONSTRAINT audit_vouchers_action_ck CHECK (action IN ('I','U','D'));
CREATE INDEX race_data.audit_vouchers_ts_ix ON race_data.audit_vouchers (audit_ts);

COMMENT ON TABLE race_data.audit_vouchers IS 'Row-level change log for RACE_DATA.VOUCHERS, maintained by trigger AIUDR_VOUCHERS_AUDIT. Do not edit.';


-- 3. Trigger (deliberately does NOT swallow errors: if the audit insert fails,
--    the voucher change fails too, so there are no unaudited changes)
CREATE OR REPLACE TRIGGER race_data.aiudr_vouchers_audit
AFTER INSERT OR UPDATE OR DELETE ON race_data.vouchers
FOR EACH ROW
DECLARE
  v_action  VARCHAR2(1);
  v_changed VARCHAR2(4000);

  -- NULL-safe "did the value change?" helpers, overloaded by datatype
  FUNCTION diff(a NUMBER, b NUMBER) RETURN BOOLEAN IS
  BEGIN
    IF a IS NULL AND b IS NULL THEN RETURN FALSE;
    ELSIF a IS NULL OR b IS NULL THEN RETURN TRUE;
    ELSE RETURN a <> b;
    END IF;
  END;

  FUNCTION diff(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    IF a IS NULL AND b IS NULL THEN RETURN FALSE;
    ELSIF a IS NULL OR b IS NULL THEN RETURN TRUE;
    ELSE RETURN a <> b;
    END IF;
  END;

  FUNCTION diff(a DATE, b DATE) RETURN BOOLEAN IS
  BEGIN
    IF a IS NULL AND b IS NULL THEN RETURN FALSE;
    ELSIF a IS NULL OR b IS NULL THEN RETURN TRUE;
    ELSE RETURN a <> b;
    END IF;
  END;
BEGIN
  IF INSERTING THEN
    v_action := 'I';
  ELSIF UPDATING THEN
    v_action := 'U';
  ELSE
    v_action := 'D';
  END IF;

  IF UPDATING THEN
    IF diff(:OLD.hauljoin, :NEW.hauljoin) THEN v_changed := v_changed || 'HAULJOIN,'; END IF;
    IF diff(:OLD.new_id, :NEW.new_id) THEN v_changed := v_changed || 'NEW_ID,'; END IF;
    IF diff(:OLD.new_species_code, :NEW.new_species_code) THEN v_changed := v_changed || 'NEW_SPECIES_CODE,'; END IF;
    IF diff(:OLD.catalog_num, :NEW.catalog_num) THEN v_changed := v_changed || 'CATALOG_NUM,'; END IF;
    IF diff(:OLD.region, :NEW.region) THEN v_changed := v_changed || 'REGION,'; END IF;
    IF diff(:OLD.cruise, :NEW.cruise) THEN v_changed := v_changed || 'CRUISE,'; END IF;
    IF diff(:OLD.year, :NEW.year) THEN v_changed := v_changed || 'YEAR,'; END IF;
    IF diff(:OLD.vessel_id, :NEW.vessel_id) THEN v_changed := v_changed || 'VESSEL_ID,'; END IF;
    IF diff(:OLD.haul, :NEW.haul) THEN v_changed := v_changed || 'HAUL,'; END IF;
    IF diff(:OLD.voucher, :NEW.voucher) THEN v_changed := v_changed || 'VOUCHER,'; END IF;
    IF diff(:OLD.field_id, :NEW.field_id) THEN v_changed := v_changed || 'FIELD_ID,'; END IF;
    IF diff(:OLD.field_species_code, :NEW.field_species_code) THEN v_changed := v_changed || 'FIELD_SPECIES_CODE,'; END IF;
    IF diff(:OLD.n_specimens, :NEW.n_specimens) THEN v_changed := v_changed || 'N_SPECIMENS,'; END IF;
    IF diff(:OLD.standard_length_mm, :NEW.standard_length_mm) THEN v_changed := v_changed || 'STANDARD_LENGTH_MM,'; END IF;
    IF diff(:OLD.weight_kg, :NEW.weight_kg) THEN v_changed := v_changed || 'WEIGHT_KG,'; END IF;
    IF diff(:OLD.preservative, :NEW.preservative) THEN v_changed := v_changed || 'PRESERVATIVE,'; END IF;
    IF diff(:OLD.collected_by, :NEW.collected_by) THEN v_changed := v_changed || 'COLLECTED_BY,'; END IF;
    IF diff(:OLD.id_date, :NEW.id_date) THEN v_changed := v_changed || 'ID_DATE,'; END IF;
    IF diff(:OLD.taxonomist, :NEW.taxonomist) THEN v_changed := v_changed || 'TAXONOMIST,'; END IF;
    IF diff(:OLD.notes, :NEW.notes) THEN v_changed := v_changed || 'NOTES,'; END IF;

    -- UPDATE that changed nothing: don't log it
    IF v_changed IS NULL THEN
      RETURN;
    END IF;
    v_changed := RTRIM(v_changed, ',');
  END IF;

  INSERT INTO race_data.audit_vouchers (
    audit_id, action, audit_ts, db_user, os_user, host, ip_address, module,
    client_info, changed_columns,
    hauljoin_current, new_id_current, new_species_code_current, catalog_num_current, region_current, cruise_current, year_current, vessel_id_current, haul_current, voucher_current, field_id_current, field_species_code_current, n_specimens_current, standard_length_mm_current, weight_kg_current, preservative_current, collected_by_current, id_date_current, taxonomist_current, notes_current,
    hauljoin_update, new_id_update, new_species_code_update, catalog_num_update, region_update, cruise_update, year_update, vessel_id_update, haul_update, voucher_update, field_id_update, field_species_code_update, n_specimens_update, standard_length_mm_update, weight_kg_update, preservative_update, collected_by_update, id_date_update, taxonomist_update, notes_update
  ) VALUES (
    race_data.audit_vouchers_seq.NEXTVAL,
    v_action,
    SYSTIMESTAMP,
    SUBSTR(SYS_CONTEXT('USERENV', 'SESSION_USER'), 1, 128),
    SUBSTR(SYS_CONTEXT('USERENV', 'OS_USER'),      1, 128),
    SUBSTR(SYS_CONTEXT('USERENV', 'HOST'),         1, 256),
    SUBSTR(SYS_CONTEXT('USERENV', 'IP_ADDRESS'),   1, 64),
    SUBSTR(SYS_CONTEXT('USERENV', 'MODULE'),       1, 128),
    SUBSTR(SYS_CONTEXT('USERENV', 'CLIENT_INFO'),  1, 64),
    v_changed,
    :OLD.hauljoin, :OLD.new_id, :OLD.new_species_code, :OLD.catalog_num, :OLD.region, :OLD.cruise, :OLD.year, :OLD.vessel_id, :OLD.haul, :OLD.voucher, :OLD.field_id, :OLD.field_species_code, :OLD.n_specimens, :OLD.standard_length_mm, :OLD.weight_kg, :OLD.preservative, :OLD.collected_by, :OLD.id_date, :OLD.taxonomist, :OLD.notes,
    :NEW.hauljoin, :NEW.new_id, :NEW.new_species_code, :NEW.catalog_num, :NEW.region, :NEW.cruise, :NEW.year, :NEW.vessel_id, :NEW.haul, :NEW.voucher, :NEW.field_id, :NEW.field_species_code, :NEW.n_specimens, :NEW.standard_length_mm, :NEW.weight_kg, :NEW.preservative, :NEW.collected_by, :NEW.id_date, :NEW.taxonomist, :NEW.notes
  );
END;
/


-- 4. Permissions: the trigger writes as the schema owner, so editors of VOUCHERS
--    need no access to AUDIT_VOUCHERS. Give others read-only; never write access.
-- GRANT SELECT ON race_data.audit_vouchers TO <your_read_role_or_user>;


-- 5. Test (dev first, or run and ROLLBACK; audit rows roll back with the change)
-- UPDATE race_data.vouchers SET notes = notes WHERE ROWNUM = 1;        -- no-op: no audit row
-- UPDATE race_data.vouchers SET taxonomist = 'TEST' WHERE ROWNUM = 1;  -- logs a 'U'
-- SELECT audit_id, action, audit_ts, db_user, changed_columns, taxonomist_current, taxonomist_update
-- FROM (SELECT * FROM race_data.audit_vouchers ORDER BY audit_id DESC)
-- WHERE ROWNUM <= 5;
-- ROLLBACK;


-- 6. Tag changes made from R (optional). In R, before writing:
--      RODBC::sqlQuery(channel,
--        "BEGIN DBMS_APPLICATION_INFO.SET_CLIENT_INFO('vouchers_to_oracle.R'); END;")
--    CLIENT_INFO then shows in the audit table, separating script updates from
--    manual edits.


-- 7. Handy queries
-- History of one voucher:
-- SELECT audit_ts, action, db_user, client_info, changed_columns
-- FROM   race_data.audit_vouchers
-- WHERE  COALESCE(cruise_update, cruise_current)       = 202501
--   AND  COALESCE(vessel_id_update, vessel_id_current) = 148
--   AND  COALESCE(haul_update, haul_current)           = 12
-- ORDER  BY audit_id;
--
-- Changes in the last 7 days, by user:
-- SELECT db_user, action, COUNT(*)
-- FROM   race_data.audit_vouchers
-- WHERE  audit_ts > SYSTIMESTAMP - INTERVAL '7' DAY
-- GROUP  BY db_user, action;
--
-- Every change to a given column:
-- SELECT audit_ts, new_id_current, new_id_update, db_user
-- FROM   race_data.audit_vouchers
-- WHERE  action = 'U' AND changed_columns LIKE '%NEW_ID%';
--
-- Revert/undelete: the *_CURRENT columns hold the full prior row.