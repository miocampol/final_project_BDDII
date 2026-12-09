-- Funciones y triggers: la lógica vive en la base de datos, no en la app.

-- 1) AUDITORÍA genérica (INSERT/UPDATE/DELETE) -------------------------------
CREATE OR REPLACE FUNCTION fn_auditar() RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO auditoria(tabla, operacion, registro_id, datos_despues)
        VALUES (TG_TABLE_NAME, TG_OP, NEW.id, to_jsonb(NEW));
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO auditoria(tabla, operacion, registro_id, datos_antes, datos_despues)
        VALUES (TG_TABLE_NAME, TG_OP, NEW.id, to_jsonb(OLD), to_jsonb(NEW));
        RETURN NEW;
    ELSE
        INSERT INTO auditoria(tabla, operacion, registro_id, datos_antes)
        VALUES (TG_TABLE_NAME, TG_OP, OLD.id, to_jsonb(OLD));
        RETURN OLD;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_audit_productos
    AFTER INSERT OR UPDATE OR DELETE ON productos
    FOR EACH ROW EXECUTE FUNCTION fn_auditar();

CREATE TRIGGER trg_audit_ventas
    AFTER INSERT OR UPDATE OR DELETE ON ventas
    FOR EACH ROW EXECUTE FUNCTION fn_auditar();

-- 2) BEFORE INSERT en detalle_venta: validar stock y fijar precio ---------------
CREATE OR REPLACE FUNCTION fn_validar_detalle() RETURNS TRIGGER AS $$
DECLARE
    v_stock  INTEGER;
    v_precio NUMERIC(12,2);
    v_estado TEXT;
BEGIN
    SELECT estado INTO v_estado FROM ventas WHERE id = NEW.venta_id;
    IF v_estado <> 'abierta' THEN
        RAISE EXCEPTION 'La venta % está %, no admite más productos', NEW.venta_id, v_estado;
    END IF;

    -- FOR UPDATE evita condiciones de carrera entre ventas concurrentes
    SELECT stock, precio INTO v_stock, v_precio
    FROM productos WHERE id = NEW.producto_id FOR UPDATE;

    IF v_stock < NEW.cantidad THEN
        RAISE EXCEPTION 'Stock insuficiente para el producto %: disponible %, solicitado %',
            NEW.producto_id, v_stock, NEW.cantidad;
    END IF;

    NEW.precio_unitario := v_precio;   -- el precio lo decide la BD, no la app
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_detalle
    BEFORE INSERT ON detalle_venta
    FOR EACH ROW EXECUTE FUNCTION fn_validar_detalle();

-- 3) AFTER INSERT en detalle_venta: descontar stock y recalcular total ---------
CREATE OR REPLACE FUNCTION fn_aplicar_detalle() RETURNS TRIGGER AS $$
BEGIN
    UPDATE productos SET stock = stock - NEW.cantidad WHERE id = NEW.producto_id;

    UPDATE ventas
    SET total = (SELECT COALESCE(SUM(cantidad * precio_unitario), 0)
                 FROM detalle_venta WHERE venta_id = NEW.venta_id)
    WHERE id = NEW.venta_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_aplicar_detalle
    AFTER INSERT ON detalle_venta
    FOR EACH ROW EXECUTE FUNCTION fn_aplicar_detalle();

-- 4) Alerta de reposición cuando el stock cae al mínimo o por debajo -----------
CREATE OR REPLACE FUNCTION fn_alerta_stock() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.stock <= NEW.stock_minimo AND NEW.stock < OLD.stock THEN
        INSERT INTO alertas_reposicion(producto_id, stock_actual, stock_minimo)
        VALUES (NEW.id, NEW.stock, NEW.stock_minimo);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_alerta_stock
    AFTER UPDATE OF stock ON productos
    FOR EACH ROW EXECUTE FUNCTION fn_alerta_stock();

-- 5) Anular una venta devuelve el stock; las ventas cerradas no se borran ------
CREATE OR REPLACE FUNCTION fn_estado_venta() RETURNS TRIGGER AS $$
BEGIN
    IF OLD.estado = 'anulada' THEN
        RAISE EXCEPTION 'Una venta anulada no puede cambiar de estado';
    END IF;
    IF NEW.estado = 'anulada' AND OLD.estado <> 'anulada' THEN
        UPDATE productos p
        SET stock = p.stock + d.cantidad
        FROM detalle_venta d
        WHERE d.venta_id = NEW.id AND d.producto_id = p.id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_estado_venta
    BEFORE UPDATE OF estado ON ventas
    FOR EACH ROW EXECUTE FUNCTION fn_estado_venta();

CREATE OR REPLACE FUNCTION fn_bloquear_borrado_venta() RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'No se permite borrar ventas (id %); anúlela en su lugar', OLD.id;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_no_borrar_venta
    BEFORE DELETE ON ventas
    FOR EACH ROW EXECUTE FUNCTION fn_bloquear_borrado_venta();

-- 6) Procedimiento almacenado: registrar una venta completa en una transacción --
CREATE OR REPLACE PROCEDURE sp_registrar_venta(p_cliente INTEGER, p_producto INTEGER, p_cantidad INTEGER)
LANGUAGE plpgsql AS $$
DECLARE
    v_venta INTEGER;
BEGIN
    INSERT INTO ventas(cliente_id) VALUES (p_cliente) RETURNING id INTO v_venta;
    INSERT INTO detalle_venta(venta_id, producto_id, cantidad) VALUES (v_venta, p_producto, p_cantidad);
    UPDATE ventas SET estado = 'cerrada' WHERE id = v_venta;
    RAISE NOTICE 'Venta % registrada', v_venta;
END;
$$;
