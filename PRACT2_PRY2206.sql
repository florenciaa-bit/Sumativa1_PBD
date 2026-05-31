SET SERVEROUTPUT ON;

-- ============================================================
-- CASO 1: Procesamiento masivo de clientes
-- DETALLE_DE_CLIENTES
-- ============================================================

VAR b_periodo_proceso VARCHAR2(6);
EXEC :b_periodo_proceso := TO_CHAR(SYSDATE, 'MMYYYY');

VAR b_mes_proceso VARCHAR2(2);
EXEC :b_mes_proceso := TO_CHAR(SYSDATE, 'MM');


-- Limpieza inicial de la tabla resultante.
-- Esta sentencia debe ejecutarse fuera del bloque anónimo.


TRUNCATE TABLE detalle_de_clientes;


DECLARE

    CURSOR c_clientes IS
        SELECT 
            cli.id_cli,
            cli.numrun_cli,
            cli.dvrun_cli,
            cli.pnombre_cli,
            cli.snombre_cli,
            cli.appaterno_cli,
            cli.apmaterno_cli,
            cli.renta,
            cli.fecha_nac_cli,
            com.nombre_comuna,
            tip.nombre_tipo_cli
        FROM cliente cli
        JOIN comuna com
            ON cli.id_comuna = com.id_comuna
        JOIN tipo_cliente tip
            ON cli.id_tipo_cli = tip.id_tipo_cli
        ORDER BY cli.id_cli;

    -- Variables escalares usando %TYPE
    v_id_cli            cliente.id_cli%TYPE;
    v_rut               cliente.numrun_cli%TYPE;
    v_dv                cliente.dvrun_cli%TYPE;
    v_pnombre           cliente.pnombre_cli%TYPE;
    v_snombre           cliente.snombre_cli%TYPE;
    v_appaterno         cliente.appaterno_cli%TYPE;
    v_apmaterno         cliente.apmaterno_cli%TYPE;
    v_renta             cliente.renta%TYPE;
    v_fecha_nac         cliente.fecha_nac_cli%TYPE;
    v_nombre_comuna     comuna.nombre_comuna%TYPE;
    v_tipo_cliente      tipo_cliente.nombre_tipo_cli%TYPE;

    -- Variables de proceso.
    v_nombre_cliente    detalle_de_clientes.cliente%TYPE;
    v_correo_corp       detalle_de_clientes.correo_corp%TYPE;
    v_edad              detalle_de_clientes.edad%TYPE;
    v_puntaje           detalle_de_clientes.puntaje%TYPE;
    v_porcentaje        tramo_edad.porcentaje%TYPE;

    v_total_clientes    NUMBER := 0;
    v_clientes_proc     NUMBER := 0;

BEGIN

    DBMS_OUTPUT.PUT_LINE('PROCESANDO CLIENTES ...');


    SELECT COUNT(*)
    INTO v_total_clientes
    FROM cliente;


    FOR reg IN c_clientes LOOP

        v_id_cli        := reg.id_cli;
        v_rut           := reg.numrun_cli;
        v_dv            := reg.dvrun_cli;
        v_pnombre       := reg.pnombre_cli;
        v_snombre       := reg.snombre_cli;
        v_appaterno     := reg.appaterno_cli;
        v_apmaterno     := reg.apmaterno_cli;
        v_renta         := reg.renta;
        v_fecha_nac     := reg.fecha_nac_cli;
        v_nombre_comuna := reg.nombre_comuna;
        v_tipo_cliente  := reg.nombre_tipo_cli;

    
IF EXTRACT(YEAR FROM v_fecha_nac) < 1900 THEN
    v_edad := TRUNC(MONTHS_BETWEEN(SYSDATE, ADD_MONTHS(v_fecha_nac, 1900 * 12)) / 12);
ELSE
    v_edad := TRUNC(MONTHS_BETWEEN(SYSDATE, v_fecha_nac) / 12);
END IF;


        v_puntaje := 0;


        IF v_renta > 800000
           AND UPPER(v_nombre_comuna) NOT IN ('LA REINA', 'LAS CONDES', 'VITACURA') THEN

            v_puntaje := ROUND(v_renta * 0.03);

        ELSE

            IF UPPER(v_tipo_cliente) IN ('VIP', 'INTERNACIONAL', 'EXTRANJERO') THEN
                v_puntaje := ROUND(v_edad * 30);
            END IF;

        END IF;


            SELECT porcentaje
            INTO v_porcentaje
            FROM tramo_edad
            WHERE anno_vig = EXTRACT(YEAR FROM SYSDATE)
              AND v_edad BETWEEN tramo_inf AND tramo_sup;

            v_puntaje := ROUND(v_renta * (v_porcentaje / 100));

        END IF;


        v_nombre_cliente := TRIM(
                                v_pnombre || ' ' ||
                                NVL(v_snombre, '') || ' ' ||
                                v_appaterno || ' ' ||
                                v_apmaterno
                            );

        v_correo_corp := LOWER(v_appaterno) ||
                         v_edad ||
                         '*' ||
                         SUBSTR(v_pnombre, 1, 1) ||
                         TO_CHAR(v_fecha_nac, 'DD') ||
                         :b_mes_proceso ||
                         '@LogiCarg.cl';

    
        INSERT INTO detalle_de_clientes (
            idc,
            rut,
            cliente,
            edad,
            puntaje,
            correo_corp,
            periodo
        )
        VALUES (
            v_id_cli,
            v_rut,
            v_nombre_cliente,
            v_edad,
            v_puntaje,
            v_correo_corp,
            :b_periodo_proceso
        );

        v_clientes_proc := v_clientes_proc + 1;

    END LOOP;


    IF v_clientes_proc = v_total_clientes THEN

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Proceso Finalizado Exitosamente');
        DBMS_OUTPUT.PUT_LINE('Se Procesaron : ' || v_clientes_proc || ' CLIENTES');

    ELSE

        ROLLBACK;

        DBMS_OUTPUT.PUT_LINE('Proceso Finalizado CON ERRORES - DESHACIENDO TRANSACCIONES');

    END IF;

EXCEPTION
    WHEN OTHERS THEN

        -- Si ocurre cualquier error durante el proceso, se deshacen los cambios.
        ROLLBACK;

        DBMS_OUTPUT.PUT_LINE('Proceso Finalizado CON ERRORES - DESHACIENDO TRANSACCIONES');
        DBMS_OUTPUT.PUT_LINE('Detalle del error: ' || SQLERRM);

END;
/

-- consultas de validación
SELECT *
FROM detalle_de_clientes
ORDER BY idc;

SELECT *
FROM tramo_edad
ORDER BY anno_vig, tramo_inf;


SELECT COUNT(*) AS total_clientes
FROM cliente;

SELECT COUNT(*) AS total_detalle
FROM detalle_de_clientes;

SELECT *
FROM detalle_de_clientes
WHERE edad > 120
   OR edad < 0;

SELECT *
FROM detalle_de_clientes
WHERE puntaje IS NULL;

SELECT DISTINCT periodo
FROM detalle_de_clientes;