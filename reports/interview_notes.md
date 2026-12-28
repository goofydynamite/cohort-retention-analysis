# Interview notes

Answers to the questions this project usually leads to, using my own numbers.

## Explain cohort analysis to a product manager

We group customers by the month they first bought and follow each group over time to see how many keep buying. It tells us whether newer customers behave differently from older ones, and it stops one big month of new sign-ups from hiding a drop in loyalty.

## What does a 40.7% retention rate at day 90 mean?

Out of every 100 customers who made their first purchase in a given month, about 41 bought again within 90 days. That's the average across the Jan 2010 to Aug 2011 cohorts in this data.

## Which cohort retained best and why?

Jan 2010 is top on paper at 52.4%, but I don't trust it. The data starts in Dec 2009, so regular customers who skipped December get counted as new in January. The same month in 2011 was 40.3%.

Of the cohorts I trust, the summer ones were best: Jul 2011 at 50.5% and Aug 2010 at 49.7%, against a 40.7% average. My hypothesis is the buying season. This shop's customers, many of them small retailers, stock up for Christmas between September and November, and someone who first buys in August has that whole period inside their 90-day window. For the August cohorts, 83% to 90% of their 90-day returns happened in September to November. To confirm it, I'd check whether those second orders are mostly Christmas stock, and whether the gap closes when you look over 180 days instead of 90.

The worst was Dec 2010 at 15.8%. Their 90 days fall in January to March, the quietest months.

## How would you use this for a marketing campaign?

- Nov and Dec customers behave like annual Christmas buyers: 25% of the Nov 2010 cohort came back in Nov 2011, their best month since joining. Contact them in September or October, not January.
- Customers whose first order was under £167 come back at 30%, against 49.5% for orders over £450. A trade or bulk offer in the first month is aimed at the group with the most room to grow.
- Only 25% of returning customers are back by day 30, so a reminder around day 20 to 30 has room to bring some forward.

## Why use window functions here instead of GROUP BY?

GROUP BY gives one row per group, so I lose the individual orders. A window function keeps every row and adds the group figure next to it. `LEAD()` gives each customer's next purchase date on the same row as the first one, which makes days to return a simple subtraction. Doing that with GROUP BY needs a self-join.

## How did you deal with recent cohorts having less time?

A cohort only gets a 90-day number once every customer in it has had 90 full days before the data ends. The data ends on 9 Dec 2011, so Aug 2011 is the last cohort with a 90-day figure, Sep 2011 the last with 60 and Oct 2011 the last with 30. In the monthly grid, months that hadn't happened yet are blank, not 0%.

## What would you add with more data?

Product data, to check whether summer customers' second orders are Christmas stock. A third year, so each calendar month appears three times instead of two. And marketing data, to see whether any of the seasonal pattern comes from campaigns rather than buying habits.

## Common traps I avoided

- Cohort date vs transaction date: each customer has one cohort, their first purchase month. Later orders are measured from it.
- Left-censoring: the first month of any dataset is full of existing customers. Dec 2009 is excluded from comparisons, and Jan to Feb 2010 are flagged.
- Recent cohorts look worse only because they've had less time. I only report an N-day number once the whole cohort has had N days.
- Cancellations, returns, postage lines and duplicate rows are removed before anything is counted.
- Two invoices on the same day are one purchase, not a return visit.
