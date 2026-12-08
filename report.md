# Do Sportbike Prices Drop When Riding Season Ends? Evidence from Daily eBay Motors Snapshots

*INFO 4617 · Huy Phan · CU Boulder · December 2026*

*Status: written on Dec 7, 2026, from 10 snapshots (Nov 9 – Dec 7). Collection continues through Dec 13. Every number in this report comes from the executed [`analysis.ipynb`](analysis.ipynb) and [`output/cleaning_report.txt`](output/cleaning_report.txt).*

## 1. Introduction

Riders love one piece of used-bike advice: wait until winter, because that is when people dump their bikes. Once it turns cold, a sportbike just sits in a garage costing insurance money, so a seller facing months of storage should take less. Everyone I talked to while building Moto Market, my motorcycle fair-market-value project, believed this. I had never seen anyone check it.

This project tests that claim with real data. My research question was:

> **Do asking prices for used sportbikes on eBay Motors drop as riding season ends (late October to mid-December 2026), and is that drop bigger for sellers in snow states than for sellers in warm states?**

The regional part is what makes the question testable. If the "winter dump" is real, it should show up where winter actually ends riding season, in states like Colorado, Minnesota, and Michigan. It should not show up in Florida, Arizona, or Texas, where people ride all year. In my proposal I predicted that snow-state asking prices would fall about 3–8% by mid-December while warm-state prices stayed flat. I also said that finding no difference, or finding prices going up, would be just as informative.

The audience is budget and first-time buyers. In a survey I ran for Moto Market, first-time buyers in the CU motorcycle club compared the fewest listings and rarely used pricing guides, so knowing *when* to buy could save them money. Sellers would care too: should they cut the price now or store the bike until spring?

In short, **the data cannot yet answer the regional question**, because eBay's API returned far fewer snow-state bikes than I planned for. What it does show clearly is something I didn't expect: sellers relist the same bike under a new listing every few days and trim the price slightly when they do. That changes how "price drops" on eBay have to be measured.

## 2. Data

### 2.1 Source

All data comes from the official **eBay Browse API**, which I accessed with my own registered developer app using the OAuth2 client-credentials flow. I did not scrape eBay's website. eBay's `robots.txt` disallows crawling listing pages, so going through the documented API was the only appropriate option. I used two endpoints:

- `GET /buy/browse/v1/item_summary/search` returns active listings for a keyword. I filtered it to category 6024 (Motorcycles), condition Used, located in the US, with the marketplace header `X-EBAY-C-MARKETPLACE-ID: EBAY_MOTORS_US`.
- `GET /buy/browse/v1/item/{item_id}` returns item details. I called it once per new listing to get the model year and mileage.

I searched for twelve popular sportbike models: the Yamaha R1, R6 and R7; Honda CBR600RR and CBR1000RR; Kawasaki ZX-6R and ZX-10R; Suzuki GSX-R600 and GSX-R750; Ducati Panigale V2; BMW S1000RR; and Aprilia RSV4.

### 2.2 Collection

`collect.py` takes one snapshot of all active listings for those models, and cron runs it every morning. To be a polite API user, it sends a User-Agent naming the project and a contact address, waits at least one second between calls, backs off on HTTP 429/5xx (honoring `Retry-After`), caps each run at 300 calls, and requests details only for new listings. A typical run used 25–50 calls.

The plan was one snapshot per day from Oct 27 to Dec 13, or 48 snapshots. As of Dec 7, I have **10**: Nov 9, Nov 15, Nov 16, and every day from Dec 1 to Dec 7. That is 10 of the 42 days planned so far. The gaps come from three separate problems:

1. **Oct 27 – Nov 8:** the daily schedule was not set up yet. The first snapshot was taken by hand on Nov 9.
2. **Nov 10 – 14 and Nov 17 – 30:** the scheduled job did not run. Because the Browse API only returns listings that are active *right now*, these days can't be recovered afterward. The Nov 16 snapshot was taken 80 minutes after the Nov 15 one and is almost identical to it.
3. **Dec 3, 5 and 6:** the run ended early with HTTP 401 Unauthorized. The script timed its OAuth token with `time.monotonic()`, which pauses while a Mac sleeps, but eBay's two-hour token expires on real time, so a mid-run sleep left the script using an expired token. The searches had already finished, so these snapshots are complete; only some detail lookups were cut short, and they carried over to the next run. The script now uses wall-clock time and refreshes the token once on a 401.

### 2.3 Cleaning

`clean.py` turns the raw daily snapshots into a table with one row per listing per day. It keeps fixed-price US listings in US dollars and drops auctions, since a current bid is not an asking price. It removes parts bikes and salvage listings, requires the title to match the model that was searched, keeps prices between $1,500 and $60,000, and parses model year and mileage. Here is how many rows each step removed:

| Step | Listing-days |
|---|---|
| Raw listing-days loaded | 1,085 |
| After removing duplicates, non-US/non-USD, auctions and non-rideable listings | 1,085 |
| After requiring the title to match the searched model | 988 (−97) |
| After keeping prices from $1,500 to $60,000 | **981** (−7) |

The final table has **981 listing-days**, covering **379 unique eBay listings**. Model year is known for every row, and mileage for all but 2 rows.

### 2.4 Regions

Before collecting any data, I fixed which states count as snow states and which count as warm states in `config.py`, so I couldn't redraw the groups later to fit the results. **Snow states** are AK, CO, ID, IA, ME, MI, MN, MT, NE, NH, NY, ND, SD, VT, WI and WY. **Warm states** are FL, AZ, TX and southern California (ZIP3 900–935). Everything else is "other." The listing's postal code is converted to a state at ingest and then discarded.

### 2.5 Privacy and terms of service

`collect.py` keeps only a whitelist of fields, so seller usernames, feedback, and photos are never written to disk. Because the eBay API License Agreement limits data retention and redistribution of pricing data, the full data is not in the repo. Instead there is a 50-listing de-identified sample (hashed IDs, no titles, region instead of state, rounded prices and mileage). The README explains these choices.

## 3. Methods

All analysis is in `analysis.ipynb`, which runs top to bottom on the cleaned data, or on the sample if the full data isn't present.

**Following bikes instead of listings.** This was the most important method decision. A seller can end a listing and relist the same bike under a new item ID, so tracking IDs made it look like listings vanished within a week and no one cut prices. So the notebook follows a *bike* across snapshots using a fingerprint: model + model year + exact odometer reading + state. If the fingerprint is incomplete, or two listings share one on the same day, it falls back to the item ID. That happened for only 2 listing-days. After matching, the 379 listings turn out to be **150 distinct bikes**.

**Periods.** The proposal grouped data by week. With 10 snapshots across four weeks, the notebook uses weeks starting Nov 9, Nov 16, Nov 30 and Dec 7. The Nov 30 week contains Dec 1–6, and the Dec 7 week so far contains only Dec 7.

I then looked at the data five ways, following the proposal:

1. **Median price by region over time.** Because regions differ in model mix, I also use a **model-adjusted price**: each asking price as a percent above or below its model's median. The test is a difference-in-differences (DiD): the change in the snow-state median minus the change in the warm-state median, first week to last, with 95% intervals from 5,000 bootstrap resamples.
2. **Same-bike price cuts.** For bikes present on both Nov 9 and Dec 7: the dollar and percent change, and whether any step was a cut.
3. **Supply.** Active listings per region per period.
4. **Turnover.** The share of Nov 9 bikes still for sale on Dec 7, by item ID and by bike.
5. **Regression.** OLS of `log(price) ~ model + model_year + log(1 + mileage) + region × period`, warm states and the first week as baselines, standard errors clustered by bike, coefficients reported as exp(β) − 1.

## 4. Results

### 4.1 The market is small and concentrated in Florida

The biggest surprise came before any analysis. My proposal estimated 1,500–3,000 active listings per snapshot. The API actually returned about **100 clean listings per day** (96–101) across all twelve models. Supply was also concentrated geographically:

| Region | Unique listings | Distinct bikes |
|---|---|---|
| Snow | 14 | **7** |
| Warm | 272 | 97 |
| Other | 93 | 46 |

Florida alone accounts for 85 of the 150 bikes, and the top five states (FL, IL, CA, NV, CT) hold 86%. In practice, "warm" mostly means Florida, and the snow-state group, which my question depends on, has only 7 bikes in the whole study. In any single week, there were between 3 and 17 snow-state listing-days. The Aprilia RSV4 contributed nothing: its search returned one listing, and the seller spelled the brand "Aprillia," so the title filter dropped it.

### 4.2 Sellers relist constantly

Of the 101 listings active on Nov 9, **only 1 was still up under the same item ID on Dec 7**. Measured by bike, however, **63 of them (62%) were still for sale**, and 62 of those 63 were on a new listing. When I observed a listing, it was typically only 2–3 days old, and 85–95% of listings on any given day were less than a week old. A small group of sellers, many of them likely dealers, are ending and reposting the same bikes every few days.

By item ID, 99% of listings "disappear" within a month and only 4 listing-days ever show a price cut. By bike, most never left the market, and most got cheaper.

### 4.3 The same bikes did get cheaper, by small amounts

Across the 63 bikes seen on both Nov 9 and Dec 7, **49 had at least one price cut** along the way, with a median cut of **$300**.

| Region | Bikes | Any cut | Median change | Mean change | Median cut |
|---|---|---|---|---|---|
| Snow | 2 | 0 | 0.0% | 0.0% | — |
| Warm | 44 | 40 | −2.2% | −2.8% | $300 |
| Other | 17 | 9 | −3.6% | −3.5% | $500 |

![Same-bike asking price change by region](figures/fig2_same_bike_price_change.png)

*Figure 2. Each dot is one bike listed on both Nov 9 and Dec 7, matched by fingerprint. In warm states, 40 of 44 bikes had at least one cut, and 38 ended below their Nov 9 price; the other 2 cut and then raised it again.*

Warm-state sellers cut often but gently (about 2%, usually at relisting); "other" states cut less often but by more, around $500. In the regression, the overall time effect for the warm baseline was small and not significant: −1.3% by Dec 7 (95% CI −3.5% to +1.0%).

The two snow-state bikes listed all month were never cut. The notebook's same-bike DiD of +2.2 points has a narrow interval (+1.8 to +2.6), but **that interval is misleading**: with two snow bikes both at 0%, every bootstrap resample of that group is identical, so it reflects only warm-group uncertainty. Two bikes can't show what snow-state sellers do.

### 4.4 No reliable regional difference in asking prices

![Model-adjusted asking price by region](figures/fig1_price_by_region.png)

*Figure 1. Each dot is one active listing, as a percent above or below its model's median price; black bars are region medians. The snow-state group has 10 listings in the first week and 3 in the last.*

Median asking prices barely moved over the month. The daily median for all listings stayed between $11,294 and $11,599. On the model-adjusted scale:

| Region | Week of Nov 9 | Week of Dec 7 | Change |
|---|---|---|---|
| Snow | −5.2% (n = 10) | −11.8% (n = 3) | −6.6 pts |
| Warm | +6.3% (n = 131) | +3.0% (n = 67) | −3.3 pts |
| Other | −10.0% (n = 57) | −10.7% (n = 27) | −0.7 pts |

Read literally, snow-state prices fell more, as predicted: the DiD is **−3.2 points**. But the 95% interval runs from **−24.0 to +32.0**, consistent with anything from a big snow-state drop to a big increase. The last-week snow median rests on 3 listings, and its fall reflects *which* bikes were listed, not price cuts; Section 4.3 found no snow-state cuts. The raw-dollar DiD tells the same story: −$3,301, with a 95% CI of −$6,496 to +$5,300.

The regression agrees. After controlling for model, year and mileage:

- **Snow × week of Dec 7:** −11.1%, 95% CI [−29.8%, +12.7%], p = 0.33
- **Snow × week of Nov 30:** −9.6%, 95% CI [−27.7%, +13.0%], p = 0.38
- **Snow vs. warm in the first week:** −5.1%, 95% CI [−11.1%, +1.3%], p = 0.11
- **Other vs. warm in the first week:** −14.5%, 95% CI [−24.3%, −3.4%], p = 0.01

The model fits the price *level* well (R² = 0.79, n = 979 listing-days, 148 bikes). Each newer model year adds about 4.4% to the asking price (p < 0.001), and higher mileage lowers it slightly (−2.4% per log unit, p = 0.09). The interaction terms that answer my question point in the predicted direction, but their intervals are about 40 points wide.

## 5. Discussion

**What I can say.** In late fall 2026, eBay sportbike sellers were lowering asking prices: about three-quarters of bikes that stayed listed all month were cut at least once, usually by a few hundred dollars at relisting. That fits a mild "winter dump," not the dramatic version. Market medians held almost flat, and the typical cut was about 2%.

**What I can't say.** Whether the softening is *bigger* where winter ends riding season. The cuts came almost entirely from Florida and other warm or mixed-climate states. That could mean the pattern is national (for example, dealers clearing inventory before year-end), or just that I saw too few snow-state sellers. With 7 snow-state bikes, I can't tell which.

**What surprised me.** The hard part was measurement, not statistics. Tracking item IDs, as I originally planned, would have concluded that no one cuts prices and bikes sell within days, and both are wrong. Any tool like Moto Market built on eBay data must deduplicate bikes across listings or it will overcount supply and miss most price changes. That may be this project's most useful practical result.

**Comparison with the proposal.** My proposal named "not enough listings" as the biggest risk, and that is what happened. The model-adjusted price plays the role of my planned 600cc/1000cc fallback, but the regional split is still too thin, so the honest result is national: small, frequent same-bike cuts and no detectable regional difference.

## 6. Limitations

- **Missing days.** I have 10 of the 42 planned days through Dec 7, including nothing before Nov 9 and nothing from Nov 17 to 30. The Browse API only shows active listings, so those days are permanently lost. In particular, I have no true "start of the off-season" baseline from late October.
- **Very few snow-state bikes (7).** The regional comparison has almost no statistical power, and in the same-bike analysis it rests on 2 bikes.
- **The API shows a small slice of the market.** About 100 listings a day is far below my 1,500–3,000 estimate, and Craigslist, Facebook Marketplace, and dealer sites aren't included. I didn't change the query mid-study, since that would break comparisons over time.
- **"Warm" mostly means Florida** (85 of 150 bikes are in FL), so a Florida-specific market could look like a "warm-state" effect.
- **The bike fingerprint is a heuristic.** It would wrongly merge two identical bikes with the same mileage in the same state, and split a bike whose seller corrected the mileage. Only 2 listing-days needed the fallback, but neither error can be ruled out.
- **Asking price is not sale price**, and "no longer listed" is not "sold."
- **Dealers vs. private sellers.** I never store seller identity, for privacy reasons, so I can't separate them. The frequent relisting looks like dealer behavior, but I can't confirm it.
- **Title filtering** dropped 97 listing-days whose titles didn't clearly match one model, including the only RSV4 listing ("Aprillia"). That keeps the data clean but loses some real bikes.

## 7. Conclusion

I set out to test whether used sportbike prices drop at the end of riding season, and whether they drop more in snow states. Based on 981 listing-days from 10 daily snapshots of eBay Motors, the answer is **partly yes, but not in the way riders say**. Sellers do lower asking prices in November and December, in small steps of a few hundred dollars, usually when they relist the bike. I found no reliable evidence that this happens more in snow states. The point estimates lean that way, but the snow-state sample is too small to separate any regional effect from noise.

For buyers, the takeaway is modest: the same bike drifts down a couple of percent over a late-fall month, so patience and negotiation help, but the winter fire sale didn't appear. For anyone analyzing listings: track the item, not the listing ID.

**Next steps.** Collection continues through Dec 13, and I will rerun the notebook with the final snapshots. A stronger version of this study would start in early October and run into spring, widen the search to bring in more snow-state bikes, and add a second data source with sold prices, so the analysis is no longer limited to asking prices.

## AI Use Disclosure

I used Claude (Anthropic) as an assistant on this project. In the final week it reran `clean.py` and `analysis.ipynb` on all snapshots, found and fixed the OAuth token-timing bug in `collect.py` (Section 2.2), updated the README's numbers, and drafted this report from my proposal and the notebook output. I chose the research question, set up the eBay developer app, designed the region definitions before collecting data, and reviewed and edited the report. I checked every number in the report against the executed notebook.

## References

- eBay Inc. *Browse API overview.* eBay Developers Program. https://developer.ebay.com/api-docs/buy/browse/overview.html
- eBay Inc. *eBay API License Agreement.* eBay Developers Program. https://developer.ebay.com/join/api-license-agreement
- Phan, H. (2026). *Moto Market* [Source code]. GitHub. https://github.com/phanhuy18/Moto-market
- Phan, H. (2026). *Moto Market Research Proposal: End-of-Season Sportbike Pricing* ([`proposal.md`](proposal.md)).
