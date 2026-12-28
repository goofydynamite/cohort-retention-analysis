# Cohort retention findings

Data: UCI Online Retail II. A UK online shop selling giftware, many of its customers being small shops that buy to resell. 1 Dec 2009 to 9 Dec 2011. After cleaning: 36,594 orders from 5,852 customers, £17.1M.

A customer's cohort is the month of their first purchase. "Retained at 90 days" means they bought again on a later day within 90 days of that first purchase.

Two cohorts need care:

- Dec 2009 is the first month of data, but the shop was trading long before. Everyone who was already a customer shows up as "new" that month. I treat it as an existing-customer group and leave it out of every comparison.
- The 90-day comparisons use the 20 cohorts from Jan 2010 to Aug 2011, the ones where every customer had a full 90 days before the data ends. That is 4,273 customers.

## The overall picture

| Window | % who bought again |
|---|---|
| within 30 days | 16.3% |
| within 60 days | 30.8% |
| within 90 days | 40.7% |
| ever (up to Dec 2011) | 71.9% |

So out of every 100 new customers, about 41 buy again within three months and 72 buy again at some point.

In the monthly grid, about 21% of a cohort buys in each of months 1, 2 and 3. That drifts down to 13% to 15% by months 9 to 11, then goes back up to 18% at month 12, when the same time of year comes round again.

Of the customers who came back, 25% did so within 30 days and 60% within 90 days. The other 40% took longer than 90 days.

## Which cohorts retained best

On paper, Jan 2010 is top at 52.4%. I don't trust it. The same month a year later retained 40.3%, and Feb 2010 (47.7%) against Feb 2011 (32.0%) has the same gap. My explanation: regular customers who happened not to order in December 2009 show up as "new" in January or February 2010, and they pull those two cohorts up. It's the same problem as the Dec 2009 cohort, just smaller.

Among cohorts I trust, the best were summer ones:

- Jul 2011: 50.5% (101 customers)
- Aug 2010: 49.7% (163 customers)
- Aug 2011: 48.6% (107 customers)

Taking July and August of both years together, 47.5% came back within 90 days, against the 40.7% average.

My hypothesis is the buying season. This shop's busy period is September to November, when its customers stock up for Christmas. In Nov 2010, 1,280 existing customers placed an order, against 632 to 667 in Jan and Feb 2011. Someone who first buys in August has that whole run-up inside their 90-day window. For both August cohorts, 83% and 90% of the people who came back within 90 days did so in September to November.

What I'd test to confirm it: whether summer customers' second orders are mostly Christmas lines, and whether a summer customer retains as well over 180 days as a spring one does (if it's only timing, the gap should close).

## Which cohorts retained worst

- Dec 2010: 15.8%, only 12 of 76 customers. Their 90 days fall in January to March, the shop's quietest months.
- Nov 2010: 30.1%. These customers often buy again quickly (22.1% within 30 days, mostly a December top-up) and then stop. Many come back a year later: 25.2% of the Nov 2010 cohort bought in Nov 2011, their best month since joining. They buy for Christmas and that's it.
- Feb 2011 (32.0%, 125 customers) and May 2010 (33.7%, 255 customers) are also below average, but by less, and the same months in the other year didn't dip (Feb 2010 47.7%, May 2011 39.6%), so I read these as noise rather than a pattern.

A note on noise: from 2011 most cohorts have about 100 customers, so a single month can move by around 5 points either way by chance. That's why I trust patterns that repeat across both years (summer high, Nov and Dec low) more than any single month.

## Other things that go with better retention

First order size matters a lot. Splitting first orders into four equal-sized groups:

| First order | 90-day retention |
|---|---|
| £1 to £167 | 30.0% |
| £167 to £294 | 38.4% |
| £294 to £450 | 44.9% |
| over £450 | 49.5% |

A big first order usually means a shop buying stock to resell. Those customers have a reason to come back. A small first order is more likely a one-off personal purchase.

By country, Germany (53.1%, 81 customers) and France (47.6%, 63 customers) retained better than the UK (40.6%, 3,871 customers). The overseas groups are small, so I wouldn't lean on this much.

## What I would do with this

1. Treat Nov and Dec customers as annual buyers. Don't expect them back in January. A reminder in September or October, before their next Christmas buying, fits how they actually behave.
2. Put more acquisition effort into the summer. A customer won in July or August is about 1.6 times as likely to come back within 90 days as one won in November.
3. Follow up small first orders. Customers who spent under £167 come back at 30%. A trade or bulk-buy offer within the first month is aimed at the group with the most room to improve.
4. Time any re-engagement for days 20 to 30. Only a quarter of returning customers are back by day 30, so there's room to bring more of them forward.

## Limits

- 22.8% of the raw lines have no customer ID and are left out. If those are mostly guest checkouts from one-off buyers, true retention is lower than shown here.
- Only two years of data, so each calendar month appears at most twice.
- I can see when people bought, not why. The season explanation fits the data but would need testing against marketing and product data.
