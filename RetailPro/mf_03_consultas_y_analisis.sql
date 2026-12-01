-- ====================================================================
-- RetailPro — ENTREGA FINAL · Script 3 de 3: consultas y análisis
-- Motor: SQL Server (SSMS) · Base: RetailPro_DB
-- ALUMNO: Somavilla Ignacio
-- ====================================================================
-- BLOQUE 1) Ejercicio 1 de la evaluación: ventas de los últimos 30 días.
-- BLOQUE 2) Análisis exploratorio: KPIs y preguntas P1 a P6 del brief.
-- BLOQUE 3) Validación estadística: media, mediana, IQR y correlación.
-- Todas las consultas son de lectura: no modifican ningún dato.
-- ====================================================================

USE RetailPro_DB;
GO

-- ====================================================================
-- BLOQUE 1 — EJERCICIO 1: VENTAS DE LOS ÚLTIMOS 30 DÍAS
-- ====================================================================

-- --------------------------------------------------------------------
-- Consulta 1.1 — Versión sin agrupar (una fila por producto vendido)
-- Devuelve: nombre del cliente, fecha de la compra y total de la venta.
-- Tablas: ventas (fecha y total) y clientes (nombre), unidas por id_cliente.
-- Filtro: los 30 días se cuentan hacia atrás desde la ÚLTIMA venta del
-- dataset y no desde hoy. Los datos terminan en 2017, así que con GETDATE()
-- la consulta devolvería 0 filas. La subconsulta busca esa última fecha.
-- Orden: por fecha de compra descendente (y, dentro del mismo día, de la
-- venta más grande a la más chica para que el orden sea siempre el mismo).
-- --------------------------------------------------------------------
SELECT
    c.nombre       AS nombre_cliente,
    v.fecha_venta  AS fecha_compra,
    v.total_venta  AS total_venta
FROM ventas AS v
INNER JOIN clientes AS c ON v.id_cliente = c.id_cliente
WHERE v.fecha_venta >= DATEADD(DAY, -30, (SELECT MAX(fecha_venta) FROM ventas))
ORDER BY v.fecha_venta DESC, v.total_venta DESC;
-- Hallazgo: 477 filas, del 30/11/2017 al 30/12/2017. La última venta del dataset
--           es del 30/12/2017; la primera fila es Patrick O'Donnell con $323,136.

-- --------------------------------------------------------------------
-- Consulta 1.2 — Control de la consulta anterior
-- Confirma la ventana de fechas y resume qué hay adentro.
-- --------------------------------------------------------------------
SELECT
    MIN(v.fecha_venta)            AS desde,
    MAX(v.fecha_venta)            AS hasta,
    COUNT(*)                      AS lineas_de_venta,
    COUNT(DISTINCT v.id_pedido)   AS pedidos,
    COUNT(DISTINCT v.id_cliente)  AS clientes,
    SUM(v.total_venta)            AS total_vendido
FROM ventas AS v
WHERE v.fecha_venta >= DATEADD(DAY, -30, (SELECT MAX(fecha_venta) FROM ventas));
-- Hallazgo: 477 líneas de venta que corresponden a 235 pedidos de 203 clientes
--           y suman $90.474,60.

-- --------------------------------------------------------------------
-- Consulta 1.3 — EJERCICIO 1 (versión que va en el documento)
-- Cumple la consigna de aprobación: JOIN + GROUP BY + funciones de agregación.
-- En este dataset cada fila de ventas es un producto dentro de un pedido.
-- Si se quiere ver el total de cada compra completa, se suman sus líneas.
-- --------------------------------------------------------------------
SELECT
    c.nombre            AS nombre_cliente,
    v.fecha_venta       AS fecha_compra,
    v.id_pedido,
    COUNT(*)            AS productos_en_el_pedido,
    SUM(v.total_venta)  AS total_pedido
FROM ventas AS v
INNER JOIN clientes AS c ON v.id_cliente = c.id_cliente
WHERE v.fecha_venta >= DATEADD(DAY, -30, (SELECT MAX(fecha_venta) FROM ventas))
GROUP BY c.nombre, v.fecha_venta, v.id_pedido
ORDER BY v.fecha_venta DESC, total_pedido DESC;
-- Hallazgo: 235 pedidos. El más reciente es el de Patrick O'Donnell (30/12/2017),
--           3 productos por $466,842.
GO


-- ====================================================================
-- BLOQUE 2 — ANÁLISIS EXPLORATORIO (EDA) Y PREGUNTAS DEL BRIEF
-- ====================================================================

-- --------------------------------------------------------------------
-- Consulta 2.1 — KPIs generales (los cuatro del brief + contexto)
-- Ticket promedio = total vendido / cantidad de pedidos distintos.
-- 100.0 (con decimal) evita que la división se haga entre enteros.
-- --------------------------------------------------------------------
SELECT
    COUNT(*)                                        AS lineas_de_venta,
    COUNT(DISTINCT id_pedido)                       AS pedidos,
    COUNT(DISTINCT id_cliente)                      AS clientes,
    SUM(cantidad)                                   AS unidades_vendidas,
    SUM(total_venta)                                AS total_ventas,
    SUM(ganancia)                                   AS ganancia,
    SUM(ganancia) * 100.0 / SUM(total_venta)        AS margen_pct,
    SUM(total_venta) / COUNT(DISTINCT id_pedido)    AS ticket_promedio,
    AVG(descuento) * 100.0                          AS descuento_promedio_pct
FROM dbo.vw_ventas_base;
-- Hallazgo: $2.296.919 en 5.009 pedidos de 793 clientes; 37.871 unidades.
--           Ganancia $286.409, margen 12,47 %. Ticket promedio $458,56.
--           Descuento promedio por línea 15,62 %.

-- --------------------------------------------------------------------
-- Consulta 2.2 — P1: evolución anual de ventas, unidades y margen
-- --------------------------------------------------------------------
SELECT
    YEAR(fecha_venta)                               AS anio,
    SUM(total_venta)                                AS total_ventas,
    SUM(cantidad)                                   AS unidades,
    COUNT(DISTINCT id_pedido)                       AS pedidos,
    SUM(ganancia)                                   AS ganancia,
    SUM(ganancia) * 100.0 / SUM(total_venta)        AS margen_pct,
    SUM(total_venta) / COUNT(DISTINCT id_pedido)    AS ticket_promedio
FROM dbo.vw_ventas_base
GROUP BY YEAR(fecha_venta)
ORDER BY anio;
-- Hallazgo: de 2016 a 2017 las ventas crecen 20,4 % ($609.206 -> $733.215) y las
--           unidades 26,8 % (9.837 -> 12.476), pero el margen baja de 13,43 % a
--           12,74 % y el ticket promedio de $463,27 a $434,63.

-- --------------------------------------------------------------------
-- Consulta 2.3 — P1: evolución mensual (fuente del gráfico de línea)
-- Agrupo por año Y mes: si agrupara solo por MONTH() se mezclarían los
-- eneros de los cuatro años (lo que corregí después de la Pre-entrega 9).
-- --------------------------------------------------------------------
SELECT
    YEAR(fecha_venta)                          AS anio,
    MONTH(fecha_venta)                         AS mes,
    SUM(total_venta)                           AS total_ventas,
    SUM(ganancia)                              AS ganancia,
    SUM(ganancia) * 100.0 / SUM(total_venta)   AS margen_pct
FROM dbo.vw_ventas_base
GROUP BY YEAR(fecha_venta), MONTH(fecha_venta)
ORDER BY anio, mes;
-- Hallazgo: 48 meses. Hay estacionalidad: septiembre, noviembre y diciembre son
--           siempre los meses más fuertes. El mes récord es noviembre de 2017
--           ($118.448), con un margen de solo 8,18 %.

-- --------------------------------------------------------------------
-- Consulta 2.4 — P2: margen por categoría, 2016 contra 2017
-- El CASE dentro del SUM deja pasar solo las ventas del año indicado.
-- NULLIF evita dividir por cero si una categoría no vendió ese año.
-- --------------------------------------------------------------------
SELECT
    categoria,
    SUM(CASE WHEN YEAR(fecha_venta) = 2016 THEN total_venta ELSE 0 END)  AS ventas_2016,
    SUM(CASE WHEN YEAR(fecha_venta) = 2017 THEN total_venta ELSE 0 END)  AS ventas_2017,
    SUM(CASE WHEN YEAR(fecha_venta) = 2016 THEN ganancia ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN YEAR(fecha_venta) = 2016 THEN total_venta ELSE 0 END), 0)  AS margen_2016_pct,
    SUM(CASE WHEN YEAR(fecha_venta) = 2017 THEN ganancia ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN YEAR(fecha_venta) = 2017 THEN total_venta ELSE 0 END), 0)  AS margen_2017_pct
FROM dbo.vw_ventas_base
GROUP BY categoria
ORDER BY categoria;
-- Hallazgo: Furniture baja de 3,50 % a 1,40 % y Office Supplies de 19,06 % a 16,15 %.
--           Technology es la única que mejora (17,57 % -> 18,65 %).

-- --------------------------------------------------------------------
-- Consulta 2.5 — P2 y P6: ranking de subcategorías por ganancia
-- --------------------------------------------------------------------
SELECT
    categoria,
    subcategoria,
    SUM(cantidad)                              AS unidades,
    SUM(total_venta)                           AS total_ventas,
    SUM(ganancia)                              AS ganancia,
    SUM(ganancia) * 100.0 / SUM(total_venta)   AS margen_pct,
    AVG(descuento) * 100.0                     AS descuento_promedio_pct
FROM dbo.vw_ventas_base
GROUP BY categoria, subcategoria
ORDER BY ganancia;
-- Hallazgo: de 17 subcategorías, 3 dejan pérdida en el acumulado 2014-2017: Tables
--           (-$17.725), Bookcases (-$3.473) y Supplies (-$1.189). Tables vende
--           $206.966 con un descuento promedio del 26 %.

-- --------------------------------------------------------------------
-- Consulta 2.6 — P3: regiones contra el promedio general
-- La subconsulta trae el margen de toda la empresa para comparar.
-- --------------------------------------------------------------------
SELECT
    region,
    SUM(total_venta)                                AS total_ventas,
    SUM(total_venta) / COUNT(DISTINCT id_pedido)    AS ticket_promedio,
    AVG(descuento) * 100.0                          AS descuento_promedio_pct,
    SUM(ganancia) * 100.0 / SUM(total_venta)        AS margen_pct,
    (SELECT SUM(ganancia) * 100.0 / SUM(total_venta) FROM dbo.vw_ventas_base) AS margen_general_pct
FROM dbo.vw_ventas_base
GROUP BY region
ORDER BY margen_pct;
-- Hallazgo: Central es la región que se desvía: descuento promedio de 24,0 %
--           (el resto está entre 10,9 % y 14,7 %) y margen de 7,92 % contra 12,47 %
--           general. West tiene el menor descuento (10,9 %) y el mejor margen (14,94 %).

-- --------------------------------------------------------------------
-- Consulta 2.7 — P3: estados que dejan pérdida
-- HAVING filtra después de agrupar: me quedo con los estados cuya
-- ganancia total es negativa.
-- --------------------------------------------------------------------
SELECT
    estado,
    region,
    SUM(total_venta)                           AS total_ventas,
    SUM(ganancia)                              AS ganancia,
    SUM(ganancia) * 100.0 / SUM(total_venta)   AS margen_pct,
    AVG(descuento) * 100.0                     AS descuento_promedio_pct
FROM dbo.vw_ventas_base
GROUP BY estado, region
HAVING SUM(ganancia) < 0
ORDER BY ganancia;
-- Hallazgo: 10 de los 49 estados dejan pérdida (-$98.235 en total). Los cuatro
--           primeros son Texas (-$25.729), Ohio (-$16.959), Pennsylvania (-$15.560)
--           e Illinois (-$12.608), todos con descuento promedio superior al 30 %.

-- --------------------------------------------------------------------
-- Consulta 2.8 — El hallazgo central: margen por tramo de descuento
-- CASE arma los tramos. Lo calculo en un CTE para poder agrupar y
-- ordenar por el nombre del tramo sin repetir el CASE.
-- --------------------------------------------------------------------
WITH tramos AS (
    SELECT
        CASE
            WHEN descuento = 0     THEN '1. Sin descuento'
            WHEN descuento <= 0.20 THEN '2. Hasta 20 %'
            WHEN descuento <= 0.40 THEN '3. De 21 % a 40 %'
            ELSE                        '4. Más de 40 %'
        END AS tramo_descuento,
        total_venta,
        ganancia
    FROM dbo.vw_ventas_base
)
SELECT
    tramo_descuento,
    COUNT(*)                                   AS lineas_de_venta,
    SUM(total_venta)                           AS total_ventas,
    SUM(ganancia)                              AS ganancia,
    SUM(ganancia) * 100.0 / SUM(total_venta)   AS margen_pct
FROM tramos
GROUP BY tramo_descuento
ORDER BY tramo_descuento;
-- Hallazgo: sin descuento el margen es 29,51 %; hasta 20 %, 11,91 %. A partir del
--           21 % de descuento la venta deja pérdida: -15,31 % entre 21 % y 40 %, y
--           -77,40 % por encima del 40 %. Esas 1.392 líneas (13,9 % del total)
--           pierden $135.364.

-- --------------------------------------------------------------------
-- Consulta 2.9 — Descuentos mayores al 20 %: evolución por año
-- --------------------------------------------------------------------
SELECT
    YEAR(fecha_venta)   AS anio,
    COUNT(*)            AS lineas_con_descuento_alto,
    SUM(total_venta)    AS total_ventas,
    SUM(ganancia)       AS ganancia
FROM dbo.vw_ventas_base
WHERE descuento > 0.20
GROUP BY YEAR(fecha_venta)
ORDER BY anio;
-- Hallazgo: la pérdida por descuentos altos crece todos los años y pega un salto en
--           2017: -$31.357 en 2016 (363 líneas) contra -$47.570 en 2017 (455 líneas).

-- --------------------------------------------------------------------
-- Consulta 2.10 — P4: los 10 clientes que más facturan y su peso
-- SUM(...) OVER () suma toda la facturación sin colapsar las filas, así
-- cada cliente se puede comparar contra el total en la misma consulta.
-- --------------------------------------------------------------------
SELECT TOP 10
    cliente,
    segmento,
    COUNT(DISTINCT id_pedido)                                   AS pedidos,
    SUM(total_venta)                                            AS total_ventas,
    SUM(ganancia)                                               AS ganancia,
    SUM(total_venta) * 100.0 / SUM(SUM(total_venta)) OVER ()    AS pct_de_la_facturacion
FROM dbo.vw_ventas_base
GROUP BY id_cliente, cliente, segmento
ORDER BY total_ventas DESC;
-- Hallazgo: los 10 principales suman el 6,70 % de la facturación: la cartera está
--           muy atomizada. El primero, Sean Miller, factura $25.043 y deja una
--           pérdida de $1.981.

-- --------------------------------------------------------------------
-- Consulta 2.11 — P5: clientes que compraron en 2016 y no volvieron en 2017
-- NOT EXISTS conserva al cliente solo si no aparece ninguna venta suya en 2017.
-- --------------------------------------------------------------------
SELECT
    COUNT(DISTINCT v.id_cliente)   AS clientes_que_no_volvieron,
    SUM(v.total_venta)             AS facturaban_en_2016
FROM dbo.vw_ventas_base AS v
WHERE YEAR(v.fecha_venta) = 2016
  AND NOT EXISTS (
        SELECT 1
        FROM ventas AS v2
        WHERE v2.id_cliente = v.id_cliente
          AND YEAR(v2.fecha_venta) = 2017
      );
-- Hallazgo: 80 de los 638 clientes de 2016 no compraron en 2017. Ese año habían
--           facturado $104.204, el 17,1 % de las ventas de 2016.

-- --------------------------------------------------------------------
-- Consulta 2.12 — P6: productos de alto volumen que dejan pérdida
-- "Alto volumen" = estar en el 25 % de productos con más unidades vendidas
-- (percentil 75). Primero resumo por producto, después calculo el umbral
-- y al final cruzo los dos resultados con CROSS JOIN.
-- --------------------------------------------------------------------
WITH por_producto AS (
    SELECT
        id_producto,
        producto,
        subcategoria,
        SUM(cantidad)       AS unidades,
        SUM(total_venta)    AS total_ventas,
        SUM(ganancia)       AS ganancia,
        AVG(descuento)      AS descuento_promedio
    FROM dbo.vw_ventas_base
    GROUP BY id_producto, producto, subcategoria
),
umbral AS (
    SELECT DISTINCT
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY unidades) OVER () AS p75_unidades
    FROM por_producto
)
SELECT TOP 10
    p.producto,
    p.subcategoria,
    p.unidades,
    p.total_ventas,
    p.ganancia,
    p.ganancia * 100.0 / p.total_ventas   AS margen_pct,
    p.descuento_promedio * 100.0          AS descuento_promedio_pct
FROM por_producto AS p
CROSS JOIN umbral AS u
WHERE p.unidades >= u.p75_unidades
  AND p.ganancia < 0
ORDER BY p.ganancia;
-- Hallazgo: el umbral es 26 unidades. 81 productos de alto volumen dejan pérdida:
--           venden $216.272 y pierden $21.313. Los dos peores son mesas de
--           conferencia (Chromcraft y Bush), con descuentos promedio de 28 % y 35 %.

-- Conteo que respalda el hallazgo anterior.
WITH por_producto AS (
    SELECT id_producto, SUM(cantidad) AS unidades, SUM(total_venta) AS total_ventas, SUM(ganancia) AS ganancia
    FROM dbo.vw_ventas_base
    GROUP BY id_producto
),
umbral AS (
    SELECT DISTINCT PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY unidades) OVER () AS p75_unidades
    FROM por_producto
)
SELECT
    MAX(u.p75_unidades)   AS umbral_unidades,
    COUNT(*)              AS productos,
    SUM(p.total_ventas)   AS total_ventas,
    SUM(p.ganancia)       AS ganancia
FROM por_producto AS p
CROSS JOIN umbral AS u
WHERE p.unidades >= u.p75_unidades
  AND p.ganancia < 0;
GO


-- ====================================================================
-- BLOQUE 3 — VALIDACIÓN ESTADÍSTICA
-- ====================================================================
-- Mismo método que en la Pre-entrega 10, ahora sobre 9.993 ventas.

-- --------------------------------------------------------------------
-- Consulta 3.1 — Media, mediana y desvío del total de venta
-- PERCENTILE_CONT es una función de ventana en SQL Server: necesita OVER ()
-- y devuelve el mismo valor en todas las filas, por eso va en un CTE con
-- SELECT DISTINCT y después se cruza con el resto de las medidas.
-- --------------------------------------------------------------------
WITH mediana AS (
    SELECT DISTINCT
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_venta) OVER () AS mediana
    FROM ventas
)
SELECT
    COUNT(*)                                AS cantidad_ventas,
    AVG(v.total_venta)                      AS media,
    MAX(m.mediana)                          AS mediana,
    AVG(v.total_venta) - MAX(m.mediana)     AS diferencia_media_mediana,
    STDEV(v.total_venta)                    AS desvio_estandar_muestral,
    MIN(v.total_venta)                      AS minimo,
    MAX(v.total_venta)                      AS maximo
FROM ventas AS v
CROSS JOIN mediana AS m;
-- Hallazgo: media $229,85 y mediana $54,48: la media es 4,2 veces la mediana.
--           El desvío estándar ($623,28) es 2,7 veces la media.

-- --------------------------------------------------------------------
-- Consulta 3.2 — Ventas por debajo de la media
-- --------------------------------------------------------------------
SELECT
    COUNT(*)                                             AS ventas_bajo_la_media,
    COUNT(*) * 100.0 / (SELECT COUNT(*) FROM ventas)     AS pct_del_total
FROM ventas
WHERE total_venta < (SELECT AVG(total_venta) FROM ventas);
-- Hallazgo: 7.634 de 9.993 ventas (76,4 %) están por debajo del promedio.

-- --------------------------------------------------------------------
-- Consulta 3.3 — Cuartiles, IQR y límites para detectar outliers
-- --------------------------------------------------------------------
WITH cuartiles AS (
    SELECT DISTINCT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_venta) OVER () AS q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_venta) OVER () AS q3
    FROM ventas
)
SELECT
    q1,
    q3,
    q3 - q1                     AS iqr,
    q1 - 1.5 * (q3 - q1)        AS limite_inferior,
    q3 + 1.5 * (q3 - q1)        AS limite_superior
FROM cuartiles;
-- Hallazgo: Q1 = $17,28 · Q3 = $209,94 · IQR = $192,66.
--           Límite inferior -$271,71 (no puede haber outliers por abajo: no hay
--           ventas negativas). Límite superior $498,93.

-- --------------------------------------------------------------------
-- Consulta 3.4 — Clasificación de las ventas contra los límites
-- --------------------------------------------------------------------
WITH cuartiles AS (
    SELECT DISTINCT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_venta) OVER () AS q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_venta) OVER () AS q3
    FROM ventas
),
clasificadas AS (
    SELECT
        v.total_venta,
        v.ganancia,
        CASE
            WHEN v.total_venta > c.q3 + 1.5 * (c.q3 - c.q1) THEN 'Outlier superior'
            WHEN v.total_venta < c.q1 - 1.5 * (c.q3 - c.q1) THEN 'Outlier inferior'
            ELSE 'Normal'
        END AS clasificacion
    FROM ventas AS v
    CROSS JOIN cuartiles AS c
)
SELECT
    clasificacion,
    COUNT(*)                                                    AS cantidad_ventas,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER ()                    AS pct_de_las_ventas,
    SUM(total_venta)                                            AS total_ventas,
    SUM(total_venta) * 100.0 / SUM(SUM(total_venta)) OVER ()    AS pct_de_la_facturacion,
    AVG(total_venta)                                            AS media_del_grupo
FROM clasificadas
GROUP BY clasificacion
ORDER BY clasificacion;
-- Hallazgo: 1.167 outliers superiores (11,7 % de las ventas) que concentran el
--           64,3 % de la facturación. No son errores de carga: son los productos
--           caros del catálogo (sillas, teléfonos, mesas, copiadoras).
--           Sin ellos la media baja de $229,85 a $92,84.

-- --------------------------------------------------------------------
-- Consulta 3.5 — Las 5 ventas más grandes (control de outliers)
-- --------------------------------------------------------------------
SELECT TOP 5
    id_venta, fecha_venta, cliente, producto, cantidad, descuento, total_venta, ganancia
FROM dbo.vw_ventas_base
ORDER BY total_venta DESC;
-- Hallazgo: la mayor es de $22.638,48 (6 unidades de un equipo de videoconferencia
--           Cisco con 50 % de descuento, que dejó una pérdida de $1.811). Las cuatro
--           siguientes son copiadoras Canon de entre $10.500 y $17.500.

-- --------------------------------------------------------------------
-- Consulta 3.6 — Correlación entre descuento y margen de cada venta
-- Coeficiente de Pearson calculado con su fórmula:
--   r = ( promedio(x·y) − promedio(x)·promedio(y) ) / ( desvío(x) · desvío(y) )
-- x = descuento · y = margen de la línea (ganancia / total_venta).
-- CAST a FLOAT para trabajar con decimales de precisión completa.
-- STDEVP es el desvío poblacional, que es el que corresponde a esta fórmula.
-- --------------------------------------------------------------------
WITH base AS (
    SELECT
        CAST(descuento AS FLOAT)                                    AS x,
        CAST(ganancia AS FLOAT) / CAST(total_venta AS FLOAT)        AS y
    FROM ventas
)
SELECT
    COUNT(*)                                                                AS n,
    (AVG(x * y) - AVG(x) * AVG(y)) / (STDEVP(x) * STDEVP(y))                AS correlacion_descuento_margen
FROM base;
-- Hallazgo: r = -0,86. Correlación negativa fuerte: cuanto mayor es el descuento,
--           menor es el margen de la venta.

-- --------------------------------------------------------------------
-- Consulta 3.7 — Ticket por pedido: media contra mediana
-- Primero sumo las líneas de cada pedido y después calculo las medidas.
-- --------------------------------------------------------------------
WITH pedidos AS (
    SELECT id_pedido, SUM(total_venta) AS total_pedido
    FROM ventas
    GROUP BY id_pedido
),
mediana AS (
    SELECT DISTINCT
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_pedido) OVER () AS mediana
    FROM pedidos
)
SELECT
    COUNT(*)                AS pedidos,
    AVG(p.total_pedido)     AS ticket_promedio,
    MAX(m.mediana)          AS ticket_mediano
FROM pedidos AS p
CROSS JOIN mediana AS m;
-- Hallazgo: ticket promedio $458,56 y ticket mediano $151,96. El pedido típico
--           es de unos $152, la tercera parte de lo que muestra el promedio.
