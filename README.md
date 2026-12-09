# Proyecto final BD II – Base de Datos Activa (opción C)

Sistema de **inventario y ventas** en PostgreSQL donde la integridad, el control
de stock y la trazabilidad los aplica la propia base de datos mediante
**triggers, funciones y procedimientos almacenados**, sin depender de la app.

## Ejecutar

```bash
docker compose up -d                                   # crea la BD y carga sql/01..03
PGPASSWORD=admin psql -h localhost -p 5433 -U admin -d tienda -f sql/demo.sql
docker compose down                                    # borra todo (la demo se puede repetir desde cero)
```

Conexión: host `localhost`, puerto `5433`, usuario `admin`, clave `admin`, BD `tienda`.

## Modelo

`productos`, `clientes`, `ventas`, `detalle_venta`, `alertas_reposicion`, `auditoria`.

## Reglas activas

| Evento | Trigger / objeto | Reacción automática |
|---|---|---|
| `INSERT` en `detalle_venta` (antes) | `trg_validar_detalle` | Rechaza si no hay stock o la venta no está abierta; fija el precio desde `productos` (bloqueo `FOR UPDATE` contra concurrencia). |
| `INSERT` en `detalle_venta` (después) | `trg_aplicar_detalle` | Descuenta el stock y recalcula `ventas.total`. |
| `UPDATE` de `productos.stock` | `trg_alerta_stock` | Si queda en o bajo el mínimo, inserta en `alertas_reposicion`. |
| `UPDATE` de `ventas.estado` a `anulada` | `trg_estado_venta` | Devuelve el stock; una venta anulada no cambia más de estado. |
| `DELETE` en `ventas` | `trg_no_borrar_venta` | Lo bloquea (se anula, no se borra). |
| `INSERT/UPDATE/DELETE` en `productos` y `ventas` | `trg_audit_*` | Guarda en `auditoria` el JSON antes/después, el usuario y la fecha. |
| `CALL sp_registrar_venta(...)` | procedimiento | Crea venta, detalle y cierre en una sola transacción. |

## Flujo de una venta

```
INSERT detalle_venta
   └─ BEFORE: trg_validar_detalle  (valida stock/estado, fija precio)
   └─ fila insertada
   └─ AFTER:  trg_aplicar_detalle  → UPDATE productos.stock
                                        ├─ trg_audit_productos  → auditoria
                                        └─ trg_alerta_stock     → alertas_reposicion
                                    → UPDATE ventas.total
                                        └─ trg_audit_ventas     → auditoria
```

## Archivos

- `sql/01_schema.sql` – tablas y restricciones
- `sql/02_funciones_triggers.sql` – funciones, triggers y procedimiento
- `sql/03_seed.sql` – datos iniciales
- `sql/demo.sql` – demostración paso a paso para la sustentación
