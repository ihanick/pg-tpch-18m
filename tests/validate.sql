-- validate.sql
-- Basic validation queries for TPC-H database

-- Table row counts
SELECT 'region' AS table_name, COUNT(*) AS row_count FROM region
UNION ALL
SELECT 'nation', COUNT(*) FROM nation
UNION ALL
SELECT 'supplier', COUNT(*) FROM supplier
UNION ALL
SELECT 'part', COUNT(*) FROM part
UNION ALL
SELECT 'partsupp', COUNT(*) FROM partsupp
UNION ALL
SELECT 'customer', COUNT(*) FROM customer
UNION ALL
SELECT 'orders', COUNT(*) FROM orders
UNION ALL
SELECT 'lineitem', COUNT(*) FROM lineitem
ORDER BY table_name;

-- Check for missing foreign key references (if constraints not added yet)
SELECT 'Missing region keys in nation' AS check_type,
       COUNT(*) AS problems
FROM nation n
WHERE NOT EXISTS (SELECT 1 FROM region r WHERE r.r_regionkey = n.n_regionkey)

UNION ALL

SELECT 'Missing nation keys in supplier',
       COUNT(*)
FROM supplier s
WHERE NOT EXISTS (SELECT 1 FROM nation n WHERE n.n_nationkey = s.s_nationkey)

UNION ALL

SELECT 'Missing part keys in partsupp',
       COUNT(*)
FROM partsupp ps
WHERE NOT EXISTS (SELECT 1 FROM part p WHERE p.p_partkey = ps.ps_partkey)

UNION ALL

SELECT 'Missing supplier keys in partsupp',
       COUNT(*)
FROM partsupp ps
WHERE NOT EXISTS (SELECT 1 FROM supplier s WHERE s.s_suppkey = ps.ps_suppkey)

UNION ALL

SELECT 'Missing nation keys in customer',
       COUNT(*)
FROM customer c
WHERE NOT EXISTS (SELECT 1 FROM nation n WHERE n.n_nationkey = c.c_nationkey)

UNION ALL

SELECT 'Missing customer keys in orders',
       COUNT(*)
FROM orders o
WHERE NOT EXISTS (SELECT 1 FROM customer c WHERE c.c_custkey = o.o_custkey)

UNION ALL

SELECT 'Missing order keys in lineitem',
       COUNT(*)
FROM lineitem l
WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.o_orderkey = l.l_orderkey)

UNION ALL

SELECT 'Missing partsupp keys in lineitem',
       COUNT(*)
FROM lineitem l
WHERE NOT EXISTS (
    SELECT 1 FROM partsupp ps 
    WHERE ps.ps_partkey = l.l_partkey AND ps.ps_suppkey = l.l_suppkey
);

-- Sample data quality checks
SELECT 'Lineitem with negative quantity' AS check_type,
       COUNT(*) AS problems
FROM lineitem
WHERE l_quantity < 0

UNION ALL

SELECT 'Lineitem with negative price',
       COUNT(*)
FROM lineitem
WHERE l_extendedprice < 0

UNION ALL

SELECT 'Orders with invalid order status',
       COUNT(*)
FROM orders
WHERE o_orderstatus NOT IN ('F', 'O', 'P')

UNION ALL

SELECT 'Parts with negative size',
       COUNT(*)
FROM part
WHERE p_size < 0;