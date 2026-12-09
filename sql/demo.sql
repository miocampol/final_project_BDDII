-- DEMO para la sustentación. Ejecutar con:
--   psql -h localhost -p 5433 -U admin -d tienda -f sql/demo.sql
\set ON_ERROR_STOP off
\pset pager off

\echo '=== 0. Estado inicial ==='
SELECT id, nombre, precio, stock, stock_minimo FROM productos ORDER BY id;

\echo '=== 1. Venta: la BD fija el precio, descuenta stock y calcula el total ==='
INSERT INTO ventas(cliente_id) VALUES (1);
INSERT INTO detalle_venta(venta_id, producto_id, cantidad) VALUES (1, 1, 3), (1, 3, 2);
SELECT id, total, estado FROM ventas WHERE id = 1;
SELECT id, nombre, stock FROM productos ORDER BY id;

\echo '=== 2. Stock bajo el mínimo: se genera alerta de reposición ==='
INSERT INTO detalle_venta(venta_id, producto_id, cantidad) VALUES (1, 2, 8);
SELECT producto_id, stock_actual, stock_minimo, atendida FROM alertas_reposicion;

\echo '=== 3. Stock insuficiente: la BD rechaza la operación ==='
INSERT INTO detalle_venta(venta_id, producto_id, cantidad) VALUES (1, 3, 100);

\echo '=== 4. Procedimiento almacenado: venta completa en una transacción ==='
CALL sp_registrar_venta(2, 1, 2);
SELECT id, cliente_id, total, estado FROM ventas ORDER BY id;

\echo '=== 5. Cerrada la venta, no admite más productos ==='
INSERT INTO detalle_venta(venta_id, producto_id, cantidad) VALUES (2, 1, 1);

\echo '=== 6. Anular una venta devuelve el stock automáticamente ==='
UPDATE ventas SET estado = 'anulada' WHERE id = 1;
SELECT id, nombre, stock FROM productos ORDER BY id;

\echo '=== 7. Las ventas no se pueden borrar ==='
DELETE FROM ventas WHERE id = 2;

\echo '=== 8. Cambio de precio: queda auditado (antes/después/usuario) ==='
UPDATE productos SET precio = 5000 WHERE id = 1;
SELECT tabla, operacion, registro_id,
       datos_antes->>'precio' AS precio_antes,
       datos_despues->>'precio' AS precio_despues,
       usuario, fecha
FROM auditoria
WHERE tabla = 'productos' AND operacion = 'UPDATE' AND datos_antes->>'precio' IS DISTINCT FROM datos_despues->>'precio';

\echo '=== 9. Traza completa ==='
SELECT id, tabla, operacion, registro_id, usuario FROM auditoria ORDER BY id;
