-- Esquema: inventario y ventas con auditoría automática (BD activa)

CREATE TABLE productos (
    id            SERIAL PRIMARY KEY,
    nombre        TEXT NOT NULL UNIQUE,
    precio        NUMERIC(12,2) NOT NULL CHECK (precio >= 0),
    stock         INTEGER NOT NULL CHECK (stock >= 0),
    stock_minimo  INTEGER NOT NULL DEFAULT 5 CHECK (stock_minimo >= 0)
);

CREATE TABLE clientes (
    id      SERIAL PRIMARY KEY,
    nombre  TEXT NOT NULL,
    email   TEXT UNIQUE
);

CREATE TABLE ventas (
    id          SERIAL PRIMARY KEY,
    cliente_id  INTEGER NOT NULL REFERENCES clientes(id),
    fecha       TIMESTAMPTZ NOT NULL DEFAULT now(),
    total       NUMERIC(12,2) NOT NULL DEFAULT 0,
    estado      TEXT NOT NULL DEFAULT 'abierta' CHECK (estado IN ('abierta','cerrada','anulada'))
);

CREATE TABLE detalle_venta (
    id               SERIAL PRIMARY KEY,
    venta_id         INTEGER NOT NULL REFERENCES ventas(id) ON DELETE CASCADE,
    producto_id      INTEGER NOT NULL REFERENCES productos(id),
    cantidad         INTEGER NOT NULL CHECK (cantidad > 0),
    precio_unitario  NUMERIC(12,2) NOT NULL DEFAULT 0
);

CREATE TABLE alertas_reposicion (
    id           SERIAL PRIMARY KEY,
    producto_id  INTEGER NOT NULL REFERENCES productos(id),
    stock_actual INTEGER NOT NULL,
    stock_minimo INTEGER NOT NULL,
    fecha        TIMESTAMPTZ NOT NULL DEFAULT now(),
    atendida     BOOLEAN NOT NULL DEFAULT false
);

CREATE TABLE auditoria (
    id             BIGSERIAL PRIMARY KEY,
    tabla          TEXT NOT NULL,
    operacion      TEXT NOT NULL,          -- INSERT / UPDATE / DELETE
    registro_id    INTEGER,
    datos_antes    JSONB,
    datos_despues  JSONB,
    usuario        TEXT NOT NULL DEFAULT current_user,
    fecha          TIMESTAMPTZ NOT NULL DEFAULT now()
);
