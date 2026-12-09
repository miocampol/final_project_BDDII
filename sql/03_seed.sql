-- Datos iniciales. Se cargan sin disparar ruido en la auditoría de la demo.
INSERT INTO productos(nombre, precio, stock, stock_minimo) VALUES
    ('Cuaderno',  4500, 20, 5),
    ('Lapicero',  1500, 12, 5),
    ('Mochila',  85000,  8, 3);

INSERT INTO clientes(nombre, email) VALUES
    ('Ana Gómez',  'ana@example.com'),
    ('Luis Pérez', 'luis@example.com');

TRUNCATE auditoria RESTART IDENTITY;
