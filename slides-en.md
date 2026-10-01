# Slide 1 - Why discuss structures and operators?

## Before parameter sniffing: how SQL Server reads data

- The same query can have different execution plans.
- The plan depends on data, statistics, and estimated cardinality.
- A plan chooses between seeks, scans, and lookups.
- Goal: understand where SQL Server has to read data.

---

# Slide 2 - Heap

## Heap: a table without a clustered index

- Rows are stored in data pages without a search order.
- A full access typically appears as a `Table Scan`.
- Forwarding pointers may be created when updates move rows.
- Useful mainly for staging and temporary data.

---

# Slide 3 - Clustered index

## Clustered index: data at the leaf level

- B+-tree structure.
- Only one clustered index per table.
- The leaf level contains the table rows.
- Supports seeks and range scans.
- A complete read appears as a `Clustered Index Scan`.

---

# Slide 4 - Nonclustered index

## Nonclustered index: a separate map

- Separate structure, ordered by its key columns.
- The leaf level contains the key and a row locator.
- With a clustered index: the locator is the clustered key.
- With a heap: the locator is a RID.
- `INCLUDE` columns can make the index covering.

```sql
CREATE NONCLUSTERED INDEX IX_Orders_Status
ON dbo.Orders(Status)
INCLUDE (OrderDate, Amount);
```

---

# Slide 5 - Scan and seek

## A scan does not always mean a bad plan

| Operator | What it reads |
|---|---|
| `Table Scan` | All pages of a heap |
| `Clustered Index Scan` | Most or all of a clustered index |
| `Index Scan` | Most or all of a nonclustered index |
| `Index Seek` | A portion identified by the key |

- Count pages and rows, not just the operator name.
- Returning many rows can make a scan more efficient.

---

# Slide 6 - Key Lookup

## The hidden cost after a seek

```text
Index Seek -> Key Lookup -> complete rows
```

- The index finds the rows but does not contain every required column.
- The lookup retrieves the missing data from the clustered index.
- A few rows: usually acceptable.
- Many rows: repeated lookups can cost more than a scan.
- A covering index can be an alternative, with additional maintenance cost.

---

# Slide 7 - The choice changes with cardinality

## Few rows and many rows require different strategies

| Expected cardinality | Plausible plan |
|---|---|
| Few rows | `Index Seek + Key Lookup` |
| Many rows | `Clustered Index Scan` |
| Query covered by the index | `Index Seek` without a lookup |

- The cost depends on the number of pages read.
- Statistics help estimate cardinality.
- A skewed distribution makes the difference more visible.

---

# Slide 8 - Connection with parameter sniffing

## A plan that works for one parameter may fail for another

```text
First compilation: Status = 'Cancelled' (100 rows)
    -> Seek + Key Lookup

Next execution: Status = 'Completed' (45,000 rows)
    -> same plan is reused
    -> repeated lookups and high cost
```

- The initial parameter value is sniffed during compilation.
- The execution plan can be reused.
- Different distributions may require different cardinality estimates and access paths.
- Always compare estimates, actual rows, I/O, and execution time.

---

# Slide 9 - Demo and checklist

## How to read the plan during the demo

1. Is the table a heap or does it have a clustered index?
2. Which index is being used?
3. Do we see a seek or a scan? Why?
4. Is there a Key Lookup, and how many executions does it have?
5. Do estimated rows match actual rows?
6. Did the first parameter influence the plan?
7. What do `STATISTICS IO` and `STATISTICS TIME` show?

## Suggested demo

- Run `09_Parameter_Sniffing.sql` with the actual execution plan enabled.
- Clear the plan cache only in a test environment.
- Compile first for `Cancelled`, then execute for `Completed`.
- Compare the plan, logical reads, and CPU time.
