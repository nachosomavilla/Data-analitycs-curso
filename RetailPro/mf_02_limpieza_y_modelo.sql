-- ====================================================================
-- RetailPro — ENTREGA FINAL · Script 2 de 3: limpieza y modelo relacional
-- Motor: SQL Server (SSMS) · Base: RetailPro_DB
-- ALUMNO: Somavilla Ignacio
-- ====================================================================
-- Qué hace este script:
--   PARTE A) Revisa la calidad de los datos crudos (stg_superstore).
--   PARTE B) Limpia y tipa los datos en stg_limpia.
--   PARTE C) Crea las 5 tablas del modelo (el de la Pre-entrega 2):
--            categorias (1)──(N) productos (1)──(N) ventas
--            clientes   (1)──(N) ventas
--            territorios(1)──(N) ventas
--   PARTE D) Carga las tablas y controla que no se haya perdido nada.
-- CÓMO SE EJECUTA: completo con F5, sin seleccionar nada, después de
-- haber ejecutado el script 1. Se puede repetir las veces que haga
-- falta: borra y vuelve a crear todo lo que genera.
-- ====================================================================

USE RetailPro_DB;
GO

-- Control previo: si el script 1 no cargó los datos, este script se
-- detiene acá con un mensaje (SET NOEXEC ON hace que no se ejecute nada
-- más hasta el SET NOEXEC OFF del final).
IF OBJECT_ID('dbo.stg_superstore') IS NULL
BEGIN
    PRINT '>>> No existe la tabla stg_superstore. Ejecutá primero el script 1 (mf_01) completo con F5.';
    SET NOEXEC ON;
END
ELSE IF (SELECT COUNT(*) FROM dbo.stg_superstore) <> 9994
BEGIN
    PRINT '>>> stg_superstore no tiene las 9.994 filas esperadas. Ejecutá de nuevo el script 1 (mf_01) completo con F5.';
    SET NOEXEC ON;
END
GO

-- ====================================================================
-- PARTE A — REVISIÓN DE CALIDAD (sobre los datos crudos)
-- ====================================================================

-- A1. Valores vacíos en las columnas que necesito.
-- Esperado: 0 en todas.
SELECT
    SUM(CASE WHEN id_pedido       IS NULL OR LTRIM(RTRIM(id_pedido))       = '' THEN 1 ELSE 0 END) AS pedido_vacio,
    SUM(CASE WHEN fecha_venta     IS NULL OR LTRIM(RTRIM(fecha_venta))     = '' THEN 1 ELSE 0 END) AS fecha_vacia,
    SUM(CASE WHEN codigo_cliente  IS NULL OR LTRIM(RTRIM(codigo_cliente))  = '' THEN 1 ELSE 0 END) AS cliente_vacio,
    SUM(CASE WHEN nombre_cliente  IS NULL OR LTRIM(RTRIM(nombre_cliente))  = '' THEN 1 ELSE 0 END) AS nombre_vacio,
    SUM(CASE WHEN codigo_producto IS NULL OR LTRIM(RTRIM(codigo_producto)) = '' THEN 1 ELSE 0 END) AS producto_vacio,
    SUM(CASE WHEN total_venta     IS NULL OR LTRIM(RTRIM(total_venta))     = '' THEN 1 ELSE 0 END) AS venta_vacia,
    SUM(CASE WHEN cantidad        IS NULL OR LTRIM(RTRIM(cantidad))        = '' THEN 1 ELSE 0 END) AS cantidad_vacia,
    SUM(CASE WHEN ganancia        IS NULL OR LTRIM(RTRIM(ganancia))        = '' THEN 1 ELSE 0 END) AS ganancia_vacia
FROM stg_superstore;
-- Hallazgo: no hay vacíos en ninguna de las columnas clave.

-- A2. Fechas y números que no se pueden convertir.
-- El estilo 101 le indica a SQL Server que el texto viene como mes/día/año.
-- TRY_CONVERT devuelve NULL (y no un error) cuando el valor no es válido.
-- Esperado: 0 en todas.
SELECT
    SUM(CASE WHEN TRY_CONVERT(DATE, fecha_venta, 101)                         IS NULL THEN 1 ELSE 0 END) AS fechas_invalidas,
    SUM(CASE WHEN TRY_CONVERT(DECIMAL(12,4), total_venta)                     IS NULL THEN 1 ELSE 0 END) AS ventas_invalidas,
    SUM(CASE WHEN TRY_CONVERT(INT, cantidad)                                  IS NULL THEN 1 ELSE 0 END) AS cantidades_invalidas,
    SUM(CASE WHEN TRY_CONVERT(DECIMAL(4,2), descuento)                        IS NULL THEN 1 ELSE 0 END) AS descuentos_invalidos,
    SUM(CASE WHEN TRY_CONVERT(DECIMAL(12,4), REPLACE(ganancia, CHAR(13), '')) IS NULL THEN 1 ELSE 0 END) AS ganancias_invalidas
FROM stg_superstore;
-- Hallazgo: las 9.994 fechas y todos los importes se convierten sin problema.

-- A3. Rango de fechas y de importes.
SELECT
    MIN(TRY_CONVERT(DATE, fecha_venta, 101))                         AS primera_venta,
    MAX(TRY_CONVERT(DATE, fecha_venta, 101))                         AS ultima_venta,
    MIN(TRY_CONVERT(DECIMAL(12,4), total_venta))                     AS venta_minima,
    MAX(TRY_CONVERT(DECIMAL(12,4), total_venta))                     AS venta_maxima,
    MIN(TRY_CONVERT(INT, cantidad))                                  AS cantidad_minima,
    MAX(TRY_CONVERT(INT, cantidad))                                  AS cantidad_maxima,
    MIN(TRY_CONVERT(DECIMAL(4,2), descuento))                        AS descuento_minimo,
    MAX(TRY_CONVERT(DECIMAL(4,2), descuento))                        AS descuento_maximo,
    MIN(TRY_CONVERT(DECIMAL(12,4), REPLACE(ganancia, CHAR(13), ''))) AS ganancia_minima,
    MAX(TRY_CONVERT(DECIMAL(12,4), REPLACE(ganancia, CHAR(13), ''))) AS ganancia_maxima
FROM stg_superstore;
-- Hallazgo: ventas del 03/01/2014 al 30/12/2017. Importes entre $0,444 y $22.638,48,
--           cantidades de 1 a 14 y descuentos de 0 a 0,80. No hay ventas ni cantidades
--           en cero o negativas. La ganancia sí puede ser negativa (de -$6.599,98 a
--           $8.399,98): no es un error, es una venta que dejó pérdida.

-- A4. Filas duplicadas: mismo pedido, mismo producto y mismos importes.
SELECT
    id_pedido, codigo_producto, nombre_producto, total_venta, cantidad, descuento,
    COUNT(*)      AS veces,
    MIN(id_venta) AS id_venta_a,
    MAX(id_venta) AS id_venta_b
FROM stg_superstore
GROUP BY id_pedido, codigo_producto, nombre_producto, total_venta, cantidad, descuento, ganancia
HAVING COUNT(*) > 1;
-- Hallazgo: 1 caso. Las filas 3406 y 3407 son idénticas: pedido US-2014-150119,
--           misma silla, 2 unidades, $281,372. Lo trato como una carga repetida
--           y me quedo con una sola (PARTE B).

-- A5. Códigos de producto que aparecen con más de un nombre.
SELECT
    codigo_producto,
    COUNT(DISTINCT nombre_producto) AS nombres_distintos,
    MIN(nombre_producto)            AS ejemplo_1,
    MAX(nombre_producto)            AS ejemplo_2
FROM stg_superstore
GROUP BY codigo_producto
HAVING COUNT(DISTINCT nombre_producto) > 1
ORDER BY codigo_producto;
-- Hallazgo: 32 códigos tienen 2 nombres distintos (por ejemplo, FUR-CH-10001146 es
--           una silla gerencial y también una silla de tareas). codigo_producto no sirve
--           como clave del producto: uso el par código + nombre (PARTE C).

-- A6. Espacios sobrantes en el nombre del producto.
-- Comparo largos con DATALENGTH porque en SQL Server 'abc ' = 'abc' da
-- verdadero: el signo = ignora los espacios del final. NCHAR(160) es el
-- "espacio duro" que suele venir de páginas web y que RTRIM no saca.
SELECT
    SUM(CASE WHEN DATALENGTH(nombre_producto) <> DATALENGTH(RTRIM(nombre_producto)) THEN 1 ELSE 0 END) AS con_espacio_al_final,
    SUM(CASE WHEN CHARINDEX(NCHAR(160), nombre_producto) > 0                     THEN 1 ELSE 0 END) AS con_espacio_duro
FROM stg_superstore;
-- Hallazgo: 16 filas con espacio al final y 225 con espacios duros dentro del nombre.

-- A7. Columnas que no aportan al análisis.
SELECT
    COUNT(DISTINCT pais)   AS paises,
    COUNT(DISTINCT modo_envio) AS modos_de_envio
FROM stg_superstore;
-- Hallazgo: pais tiene un solo valor (United States), así que no distingue nada.
--           fecha_envio, modo_envio y codigo_postal son de logística y no responden
--           ninguna de las preguntas P1 a P6. Las cuatro quedan afuera del modelo.
GO


-- ====================================================================
-- PARTE B — LIMPIEZA Y TIPADO (stg_superstore -> stg_limpia)
-- ====================================================================
-- Qué corrige:
--   · Fechas: de texto mes/día/año a DATE.
--   · Importes y cantidades: de texto a DECIMAL / INT.
--   · Nombres de producto: saca espacios duros y espacios sobrantes.
--   · Columnas: ya vienen en español desde la carga (script 1).
--   · Duplicados: se queda con una sola fila de cada grupo idéntico.
--   · Columnas descartadas: fecha_envio, modo_envio, pais, codigo_postal.
DROP TABLE IF EXISTS stg_limpia;
GO

WITH tipado AS (
    SELECT
        TRY_CONVERT(INT, id_venta)                                        AS id_venta,
        LTRIM(RTRIM(id_pedido))                                          AS id_pedido,
        TRY_CONVERT(DATE, fecha_venta, 101)                              AS fecha_venta,
        LTRIM(RTRIM(codigo_cliente))                                       AS codigo_cliente,
        LTRIM(RTRIM(nombre_cliente))                                     AS nombre_cliente,
        LTRIM(RTRIM(segmento))                                           AS segmento,
        LTRIM(RTRIM(ciudad))                                              AS ciudad,
        LTRIM(RTRIM(estado))                                             AS estado,
        LTRIM(RTRIM(region))                                            AS region,
        LTRIM(RTRIM(codigo_producto))                                        AS codigo_producto,
        LTRIM(RTRIM(REPLACE(nombre_producto, NCHAR(160), N' ')))           AS nombre_producto,
        LTRIM(RTRIM(categoria))                                          AS categoria,
        LTRIM(RTRIM(subcategoria))                                      AS subcategoria,
        TRY_CONVERT(INT, cantidad)                                      AS cantidad,
        TRY_CONVERT(DECIMAL(4,2), descuento)                             AS descuento,
        TRY_CONVERT(DECIMAL(12,4), total_venta)                               AS total_venta,
        TRY_CONVERT(DECIMAL(12,4), REPLACE(ganancia, CHAR(13), ''))       AS ganancia
    FROM stg_superstore
),
numerado AS (
    -- Numero las filas dentro de cada grupo idéntico: la primera queda con 1
    -- y cualquier repetición con 2, 3, ...
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY id_pedido, codigo_producto, nombre_producto,
                         total_venta, cantidad, descuento, ganancia
            ORDER BY id_venta
        ) AS nro_repeticion
    FROM tipado
)
SELECT
    id_venta, id_pedido, fecha_venta,
    codigo_cliente, nombre_cliente, segmento,
    ciudad, estado, region,
    codigo_producto, nombre_producto, categoria, subcategoria,
    cantidad, descuento, total_venta, ganancia
INTO stg_limpia
FROM numerado
WHERE nro_repeticion = 1          -- descarta duplicados
  AND fecha_venta  IS NOT NULL    -- descarta fechas inválidas (hoy no hay)
  AND total_venta  IS NOT NULL;   -- descarta importes inválidos (hoy no hay)
GO

-- Control de la limpieza.
-- Esperado: 9.994 filas crudas, 9.993 limpias, 1 descartada.
SELECT
    (SELECT COUNT(*) FROM stg_superstore)                                     AS filas_crudas,
    (SELECT COUNT(*) FROM stg_limpia)                                         AS filas_limpias,
    (SELECT COUNT(*) FROM stg_superstore) - (SELECT COUNT(*) FROM stg_limpia) AS filas_descartadas;
-- Hallazgo: se descarta 1 fila de 9.994 (0,01 %), la duplicada del punto A4.
GO


-- ====================================================================
-- PARTE C — CREACIÓN DE LAS TABLAS DEL MODELO
-- ====================================================================
-- DROP en orden inverso a las dependencias: primero ventas (tiene FK
-- hacia todas), después productos (FK a categorias) y al final las que
-- no dependen de nadie.
DROP TABLE IF EXISTS ventas;
DROP TABLE IF EXISTS productos;
DROP TABLE IF EXISTS clientes;
DROP TABLE IF EXISTS territorios;
DROP TABLE IF EXISTS categorias;
GO

-- categorias: una fila por subcategoría, con la categoría a la que pertenece.
CREATE TABLE categorias (
    id_categoria     INT IDENTITY(1,1) PRIMARY KEY,
    nombre_categoria VARCHAR(50) NOT NULL,
    subcategoria     VARCHAR(50) NOT NULL UNIQUE
);

-- clientes: quién compra. codigo_cliente es el identificador del sistema
-- de origen; id_cliente es la clave propia del modelo.
CREATE TABLE clientes (
    id_cliente     INT IDENTITY(1,1) PRIMARY KEY,
    codigo_cliente VARCHAR(20)   NOT NULL UNIQUE,
    nombre         NVARCHAR(100) NOT NULL,      -- NVARCHAR: hay nombres con ä, ö, ü
    segmento       VARCHAR(30)   NOT NULL
);

-- territorios: dónde se concreta la venta. Una misma ciudad puede existir
-- en dos estados, por eso la combinación única es ciudad + estado.
CREATE TABLE territorios (
    id_territorio INT IDENTITY(1,1) PRIMARY KEY,
    ciudad        NVARCHAR(50) NOT NULL,
    estado        NVARCHAR(50) NOT NULL,
    region        VARCHAR(20)  NOT NULL,
    CONSTRAINT uq_territorio UNIQUE (ciudad, estado)
);

-- productos: qué se vende. La clave propia (id_producto) resuelve el
-- problema del punto A5: un mismo código con dos nombres son dos productos.
CREATE TABLE productos (
    id_producto     INT IDENTITY(1,1) PRIMARY KEY,
    codigo_producto VARCHAR(30)   NOT NULL,
    nombre_producto NVARCHAR(300) NOT NULL,
    id_categoria    INT           NOT NULL,
    CONSTRAINT uq_producto UNIQUE (codigo_producto, nombre_producto),
    FOREIGN KEY (id_categoria) REFERENCES categorias(id_categoria)
);

-- ventas: tabla de hechos. Cada fila es una línea de pedido (un producto
-- dentro de un pedido). id_pedido agrupa las líneas de una misma compra.
-- total_venta ya viene con el descuento aplicado; ganancia = venta − costo.
CREATE TABLE ventas (
    id_venta      INT           PRIMARY KEY,                               -- Row ID del origen
    id_pedido     VARCHAR(30)   NOT NULL,
    fecha_venta   DATE          NOT NULL,                                  -- DATE: permite filtrar por período
    id_cliente    INT           NOT NULL,
    id_producto   INT           NOT NULL,
    id_territorio INT           NOT NULL,
    cantidad      INT           NOT NULL CHECK (cantidad > 0),
    descuento     DECIMAL(4,2)  NOT NULL CHECK (descuento BETWEEN 0 AND 1),  -- 0,20 = 20 %
    total_venta   DECIMAL(12,4) NOT NULL CHECK (total_venta >= 0),          -- dinero: DECIMAL, no FLOAT
    ganancia      DECIMAL(12,4) NOT NULL,                                  -- puede ser negativa
    FOREIGN KEY (id_cliente)    REFERENCES clientes(id_cliente),
    FOREIGN KEY (id_producto)   REFERENCES productos(id_producto),
    FOREIGN KEY (id_territorio) REFERENCES territorios(id_territorio)
);
GO


-- ====================================================================
-- PARTE D — CARGA DEL MODELO Y CONTROLES
-- ====================================================================
-- Orden: primero las tablas sin dependencias, después productos y al
-- final ventas. El ORDER BY hace que los id se asignen siempre igual.

INSERT INTO categorias (nombre_categoria, subcategoria)
SELECT DISTINCT categoria, subcategoria
FROM stg_limpia
ORDER BY categoria, subcategoria;

INSERT INTO clientes (codigo_cliente, nombre, segmento)
SELECT DISTINCT codigo_cliente, nombre_cliente, segmento
FROM stg_limpia
ORDER BY codigo_cliente;

INSERT INTO territorios (ciudad, estado, region)
SELECT DISTINCT ciudad, estado, region
FROM stg_limpia
ORDER BY estado, ciudad;

INSERT INTO productos (codigo_producto, nombre_producto, id_categoria)
SELECT DISTINCT s.codigo_producto, s.nombre_producto, cat.id_categoria
FROM stg_limpia AS s
INNER JOIN categorias AS cat ON cat.subcategoria = s.subcategoria
ORDER BY s.codigo_producto, s.nombre_producto;

INSERT INTO ventas (id_venta, id_pedido, fecha_venta, id_cliente, id_producto, id_territorio,
                    cantidad, descuento, total_venta, ganancia)
SELECT
    s.id_venta, s.id_pedido, s.fecha_venta,
    c.id_cliente, p.id_producto, t.id_territorio,
    s.cantidad, s.descuento, s.total_venta, s.ganancia
FROM stg_limpia AS s
INNER JOIN clientes    AS c ON c.codigo_cliente  = s.codigo_cliente
INNER JOIN productos   AS p ON p.codigo_producto = s.codigo_producto
                           AND p.nombre_producto = s.nombre_producto
INNER JOIN territorios AS t ON t.ciudad = s.ciudad
                           AND t.estado = s.estado;
GO

-- Control 1: cantidad de filas por tabla.
-- Esperado: categorias 17 · clientes 793 · territorios 604 · productos 1.894 · ventas 9.993
SELECT 'categorias'  AS tabla, COUNT(*) AS filas FROM categorias
UNION ALL SELECT 'clientes',    COUNT(*) FROM clientes
UNION ALL SELECT 'territorios', COUNT(*) FROM territorios
UNION ALL SELECT 'productos',   COUNT(*) FROM productos
UNION ALL SELECT 'ventas',      COUNT(*) FROM ventas;

-- Control 2: el modelo tiene que sumar lo mismo que los datos limpios.
-- Si los JOIN de la carga hubieran perdido o duplicado ventas, acá no coincide.
-- Esperado en ambas filas: 9.993 líneas · $2.296.919,4883 · $286.409,0805
SELECT 'stg_limpia' AS origen, COUNT(*) AS lineas, SUM(total_venta) AS total_ventas, SUM(ganancia) AS total_ganancia FROM stg_limpia
UNION ALL
SELECT 'ventas',               COUNT(*),           SUM(total_venta),                 SUM(ganancia)                   FROM ventas;
GO


-- ====================================================================
-- VISTA BASE DEL PROYECTO
-- ====================================================================
-- Misma idea que la vista de la Pre-entrega 9: una sola tabla con cada
-- venta y todo su contexto. Suma territorio, segmento, descuento, ganancia
-- y costo, que eran los datos que le faltaban a la base anterior.
-- costo = total_venta − ganancia (costo de la mercadería vendida).
CREATE OR ALTER VIEW dbo.vw_ventas_base AS
SELECT
    v.id_venta,
    v.id_pedido,
    v.fecha_venta,
    c.id_cliente,
    c.nombre                    AS cliente,
    c.segmento,
    t.ciudad,
    t.estado,
    t.region,
    p.id_producto,
    p.nombre_producto           AS producto,
    cat.nombre_categoria        AS categoria,
    cat.subcategoria,
    v.cantidad,
    v.descuento,
    v.total_venta,
    v.ganancia,
    v.total_venta - v.ganancia  AS costo
FROM ventas AS v
INNER JOIN clientes    AS c   ON v.id_cliente    = c.id_cliente
INNER JOIN productos   AS p   ON v.id_producto   = p.id_producto
INNER JOIN categorias  AS cat ON p.id_categoria  = cat.id_categoria
INNER JOIN territorios AS t   ON v.id_territorio = t.id_territorio;
GO

-- Control: la vista tiene que devolver las mismas 9.993 filas y los mismos totales.
SELECT COUNT(*) AS filas, SUM(total_venta) AS total_ventas, SUM(ganancia) AS total_ganancia
FROM dbo.vw_ventas_base;
GO

-- Vuelve a habilitar la ejecución (se procesa aunque NOEXEC esté activo).
SET NOEXEC OFF;
GO
