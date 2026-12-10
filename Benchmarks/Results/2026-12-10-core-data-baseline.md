# Benchmarks: core-data-baseline, 2026-12-10

- Code: b879c5a + uncommitted changes. The app is the Debug configuration built with `-O`, keeping DEBUG for the seeding.
- Run on the iPhone 17 Pro (iOS 27.2) simulator, on a Mac16,8.
- 1 year of synthetic data (`BenchmarkData`): 10 habits, 2,357 check-ins, 5 reminders, 3 time windows.
- 10 years of synthetic data (`BenchmarkData`): 10 habits, 23,592 check-ins, 5 reminders, 3 time windows.

## SQL per action

Each action once, counted from Core Data's SQL log. Reads are SELECTs; writes are INSERTs, UPDATEs and DELETEs. Rows and fetch time are what Core Data reports for its fetches.

| Action | Reads, 1 year | Writes | Rows read | Fetch ms | Reads, 10 years | Writes | Rows read | Fetch ms |
| :-- | --: | --: | --: | --: | --: | --: | --: | --: |
| Launch to the grid | 22 | 0 | 213 | 2.3 | 22 | 0 | 242 | 10.5 |
| Open Current Focus | 12 | 0 | 113 | 1.2 | 12 | 0 | 113 | 3.1 |
| Check in from Current Focus | 12 | 3 | 420 | 0.9 | 12 | 3 | 3,569 | 3.2 |
| Back to All Habits | 2 | 0 | 189 | 1.1 | 2 | 0 | 218 | 8.4 |
| Check in from the grid | 4 | 2 | 195 | 1.2 | 4 | 2 | 224 | 7.4 |
| Open habit details | 3 | 0 | 25 | 1.1 | 3 | 0 | 25 | 3.7 |
| Details: Check-ins tab | 2 | 0 | 355 | 1.2 | 2 | 0 | 3,504 | 2.6 |
| Details: Summary tab | 2 | 0 | 24 | 0.5 | 2 | 0 | 24 | 2.3 |
| Back to the grid | 2 | 0 | 190 | 1.1 | 2 | 0 | 219 | 7.4 |

Reads by table:

| Action | 1 year | 10 years |
| :-- | :-- | :-- |
| Launch to the grid | SQLITE_MASTER 4, ZCHECKIN 2, ZHABIT 1, ZTIMEWINDOW 4, Z_2TIMEWINDOWS 10, Z_METADATA 1 | SQLITE_MASTER 4, ZCHECKIN 2, ZHABIT 1, ZTIMEWINDOW 4, Z_2TIMEWINDOWS 10, Z_METADATA 1 |
| Open Current Focus | ZCHECKIN 3, ZHABIT 1, ZTIMEWINDOW 8 | ZCHECKIN 3, ZHABIT 1, ZTIMEWINDOW 8 |
| Check in from Current Focus | ZCHECKIN 4, ZREMINDER 1, ZTIMEWINDOW 6, Z_PRIMARYKEY 1 | ZCHECKIN 4, ZREMINDER 1, ZTIMEWINDOW 6, Z_PRIMARYKEY 1 |
| Back to All Habits | ZCHECKIN 2 | ZCHECKIN 2 |
| Check in from the grid | ZCHECKIN 3, ZREMINDER 1 | ZCHECKIN 3, ZREMINDER 1 |
| Open habit details | ZCHECKIN 3 | ZCHECKIN 3 |
| Details: Check-ins tab | ZCHECKIN 2 | ZCHECKIN 2 |
| Details: Summary tab | ZCHECKIN 2 | ZCHECKIN 2 |
| Back to the grid | ZCHECKIN 2 | ZCHECKIN 2 |

## CPU time and memory per action

Mean ± standard deviation over the repeats (3 for Current Focus check-ins, 5 for the rest). CPU time and instructions are the app process's; instructions vary least from run to run, so they are the best number to compare. The app also answers the UI test's queries about what is on screen, and that counts in its CPU time: the first row is that cost alone, with no action.

- Launch to a responsive grid, 1 year: 2,309 ± 8 ms.
- Launch to a responsive grid, 10 years: 2,402 ± 35 ms.

| Action | CPU ms, 1 year | Instructions (M) | Peak memory (MB) | CPU ms, 10 years | Instructions (M) | Peak memory (MB) |
| :-- | --: | --: | --: | --: | --: | --: |
| The harness alone, on the grid | 160 ± 4 | 2,355 ± 2 | 70.3 ± 0.6 | 167 ± 3 | 2,355 ± 1 | 63.8 ± 0.1 |
| Current Focus and back | 1,143 ± 20 | 9,541 ± 24 | 74.2 ± 3.8 | 1,101 ± 16 | 10,039 ± 35 | 67.6 ± 0.1 |
| Check in from Current Focus | 643 ± 23 | 3,781 ± 395 | 75.0 ± 0.4 | 777 ± 11 | 3,808 ± 390 | 65.3 ± 0.3 |
| Check in from the grid | 2,287 ± 20 | 28,670 ± 177 | 76.7 ± 4.2 | 2,312 ± 37 | 29,555 ± 190 | 78.3 ± 4.6 |
| Habit details and back | 700 ± 12 | 6,790 ± 55 | 78.8 ± 0.3 | 731 ± 21 | 7,293 ± 47 | 72.0 ± 0.4 |
| Details: Check-ins tab and back | 725 ± 59 | 3,520 ± 24 | 77.2 ± 0.1 | 809 ± 63 | 3,665 ± 9 | 75.7 ± 4.9 |

