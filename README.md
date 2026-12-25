# Loan process mining in SQL

**Business question:** where does a loan application wait at a Dutch lender, and does that waiting cost customers?

## Answer: 99.9% of the time, no work is logged on the application

An average application takes 21.9 days and gets 47 minutes of logged work. 83% of the waiting is for the customer, 17% for the bank (3.7 days). A slow offer goes with only slightly more cancellations: 35.1% for the slowest fifth, 32.5% for the fastest.

![Average days per application in each stage](docs/stages.png)

## What I would recommend

1. **Follow up in the second week after the offer, not at the end.** 67% of all replies arrive within 10 days. After 14 silent days 32% of customers still come back, after 21 days 16%. Test it on half of the customers first: this data cannot show that a call changes the decision.
2. **Ask for the right documents the first time.** 69% of checked files are sent back at least once, and the first round costs about 4 days of waiting.
3. **Do not sell a faster intake as a way to keep customers.** It shortens the process, but the link with cancellations is small.

## The trap in this data

Cancelled applications last 30 days on average, granted ones 18. It is tempting to say "waiting drives customers away". But 7,156 of 10,431 cancellations fall on day 30 after the offer: silent files are closed by the calendar. The long duration is a result of the silence, not its cause. So I only compare the wait **before** the offer, among similar applications.

## Data model

```
event log ─► stg_events ─┬─► fct_status_period   one row per period between two status changes
                         ├─► fct_work_interval   when somebody was working, overlaps merged
                         └─► dim_application     product, channel, amount, outcome, key dates
application_status.csv ──► which stage each status belongs to, and who the file is waiting for
```

No process mining tool was used: paths, loops and waiting times are plain SQL.

## Three queries worth opening

- [`fct_work_interval.sql`](models/marts/fct_work_interval.sql): merges overlapping work so no minute is counted twice (gaps and islands).
- [`silence_after_offer.sql`](models/analysis/silence_after_offer.sql): for each day of silence, how many customers still come back?
- [`early_delay_and_cancellation.sql`](models/analysis/early_delay_and_cancellation.sql): compares slow and fast offers within the same product, channel and amount.

## How it was checked

| Check | Result |
|---|---|
| Published size of the log (31,509 applications, 1,202,267 events, 42,995 offers) | 31,509 / 1,202,267 / 42,995 |
| Median days in the [winning academic report](https://www.win.tue.nl/bpi/2017/bpi2017_winner_academic.pdf): all 19.1, granted 14.8, denied 14.1, cancelled 31.6 | 19.1 / 14.8 / 14.1 / 31.6 |
| Open work items in the [winning professional report](https://www.win.tue.nl/bpi/2017/bpi2017_winner_professional.pdf): calls after offers 13.98 days, validation 1.63 | 13.99 / 1.64 |
| Speed groups assigned at random, 200 times | gap stays between -1.4 and +1.8 points in 95% of cases; the real gap is 2.6 |
| 1% of events repeated on purpose | the totals test fails, as it should (`scripts/negative_control.sh`) |

The professional report says about half of the time is work. It counts a work item as busy from start to end, pauses included. I count only the minutes between start or resume and the next pause, which is why my waiting share is higher.

## Limits

- Nights and weekends count as waiting. Against a 40-hour week, waiting is still 99.4%.
- Work done outside the system is invisible, and so is the moment a document arrives. Part of the "customer" time may be files already waiting at the bank.
- Who the file waits for is my reading of each status, listed in [`application_status.csv`](seeds/application_status.csv).
- Files sent back twice are granted more often (88%) than files never sent back (67%). That is no reason to ask twice: many denied files are rejected before anyone asks for documents.
- A slow offer can also mean a customer who was hard to reach. These are associations, not causes.

## Run it

```bash
pip install -r requirements.txt
python scripts/download.py && dbt build --profiles-dir .
python scripts/report.py
```

## Data and licence

van Dongen, Boudewijn (2017): *BPI Challenge 2017*. Eindhoven University of Technology. [doi.org/10.4121/uuid:5f3067df-f10b-45da-b98b-86ae4c7a310b](https://doi.org/10.4121/uuid:5f3067df-f10b-45da-b98b-86ae4c7a310b). Used under the [4TU General Terms of Use](https://doi.org/10.4121/resource:terms_of_use), which allow non-commercial use with attribution. The full log is not stored here; `data/sample` holds 300 applications with replaced ids. Code: MIT (the data is not).

Independent, non-commercial portfolio project. It does not use any employer's data or systems.
