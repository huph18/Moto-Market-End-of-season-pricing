# Moto Market Research: End-of-Season Sportbike Pricing

*INFO 4617 · Huy Phan · CU Boulder*

**Written report:** [`report.md`](report.md) · **Proposal:** [`proposal.md`](proposal.md) · **Analysis:** [`analysis.ipynb`](analysis.ipynb)

## Research Question

Do asking prices for used sportbikes on eBay Motors drop as riding season ends (late October to mid-December 2026), and is that drop bigger for sellers in snow states than for sellers in warm states? Riders often say "wait until winter, people dump their bikes," but it's rarely checked against real data. This project tests that claim by collecting a daily snapshot of active eBay Motors listings for about 12 popular sportbike models from Oct 27 to Dec 13, 2026, through the official eBay Browse API. I then compare price trends, same-listing price cuts, supply, and time-to-delisting between a pre-registered set of snow states (e.g., CO, MN, MI, NY) and warm states (e.g., FL, AZ, TX, southern CA). I expect snow-state prices to fall roughly 3–8% by mid-December while warm-state prices hold steady; finding no regional difference, or rising prices, would be just as informative.

## Data

### Source

- **eBay Browse API**, accessed with my own registered developer app (OAuth2 client-credentials flow). No web scraping; eBay's `robots.txt` disallows crawling listing pages, so everything goes through the documented API.
  - `GET /buy/browse/v1/item_summary/search`: active listings per model (category 6024 Motorcycles, condition Used, located in the US)
  - `GET /buy/browse/v1/item/{item_id}`: model year and mileage, called once per new listing
  - Marketplace header `X-EBAY-C-MARKETPLACE-ID: EBAY_MOTORS_US`
- **Models (12):** Yamaha R1, R6, R7; Honda CBR600RR, CBR1000RR; Kawasaki ZX-6R, ZX-10R; Suzuki GSX-R600, GSX-R750; Ducati Panigale V2; BMW S1000RR; Aprilia RSV4

### Collection

- **Window:** Oct 27 – Dec 13, 2026, one snapshot per day (`collect.py`, run daily by cron)
- **Snapshots collected (as of Dec 7):** **10** of the 42 planned days so far: Nov 9, Nov 15, Nov 16, and Dec 1–7. Daily scheduling wasn't set up until Nov 9, and the scheduled job didn't run Nov 10–14 or Nov 17–30, so those days are missing. The Nov 16 snapshot was taken 80 minutes after the Nov 15 one. Collection continues through Dec 13. Missed days are listed in [`output/cleaning_report.txt`](output/cleaning_report.txt) and in `data/logs/runs.csv`.
- **Token bug, fixed Dec 7:** the Dec 3, 5 and 6 runs stopped early with HTTP 401. `collect.py` timed the OAuth token with `time.monotonic()`, which pauses while a Mac sleeps, so a mid-run sleep left it using an expired token. The searches had already finished, so those snapshots are complete; unfinished detail lookups carried over to the next run. The script now uses wall-clock time and refreshes the token once on a 401.
- **Records:**
  - Raw listing-days: **1,085**
  - Clean listing-days: **981**
  - Unique eBay listings: **379** (snow **14**, warm **272**, other **93**)
  - Distinct bikes: **150** (snow **7**, warm **97**, other **46**). Many sellers relist the same bike under a new item ID, so 379 listings are really 150 bikes (see Methods).
- **Polite requests:** a User-Agent naming the project and a contact address; at least 1 second between calls; exponential backoff on HTTP 429/5xx (honoring `Retry-After`); a hard cap of 300 calls per run; detail calls only for listings not seen before.

### Cleaning

`clean.py` turns the daily snapshots into a tidy table with one row per listing per day. It keeps fixed-price US listings in USD, drops parts bikes and salvage, requires the title to match the model searched, keeps prices from $1,500 to $60,000, parses model year and mileage, and computes price changes between snapshots. The row count after each step is written to [`output/cleaning_report.txt`](output/cleaning_report.txt). Every field is defined in [`data/DATA_DICTIONARY.md`](data/DATA_DICTIONARY.md).

### What's in this repo

| Path | What it is |
|---|---|
| `report.md` | Written report (about 2,900 words): question, data, methods, findings, limitations, conclusion |
| `proposal.md` | Original research proposal (Oct 25, 2026) |
| `analysis.ipynb` | Analysis notebook, saved with its outputs. It runs on the full cleaned data when present, otherwise on the sample |
| `collect.py` | Daily collector: eBay Browse API calls, rate limiting, backoff, and the privacy whitelist |
| `clean.py` | Cleaning step: raw snapshots → tidy tables, the de-identified sample, and the cleaning report |
| `config.py`, `geo.py` | Settings, model list, pre-registered region definitions, and postal-code → state lookup |
| `diagnose.py` | Checks which search filter shrinks the listing counts |
| `run_daily.sh` | Wrapper that cron calls once a day |
| `tests/` | Offline tests on a synthetic fixture (no eBay account needed) |
| `figures/` | Figures written by the notebook |
| `data/sample/listing_days_sample.csv` | De-identified sample: every snapshot row for 50 randomly chosen listings (seed 4617), coarsened as described below |
| `data/DATA_DICTIONARY.md` | Each field, its type, and its meaning; the region definitions; the cleaning rules |
| `output/cleaning_report.txt` | Output of the cleaning step, with counts at each stage |

### What isn't in this repo, and why

| Left out | Why |
|---|---|
| **Full raw snapshots** (`data/raw/`) | **Terms of service.** The eBay API License Agreement allows copies of API data only as long as needed and requires deleting data for listings that are no longer public (§3.1(b), §8.1(b)(1)). It also restricts deriving and redistributing pricing data (§8.1(d)(i), §9.3). Redistributing the full dataset would go beyond academic analysis. The raw files are deleted after the analysis is done. |
| **Full cleaned tables** (`data/clean/`) | Same terms-of-service reasons. They also contain eBay item IDs and listing titles, which point back to specific sellers' listings. |
| **Listing titles and eBay item IDs** (also removed from the sample) | **Privacy.** A title or item ID leads straight to a seller's live listing. The sample replaces the ID with a hash keyed by a secret salt, and has no titles. |
| **State, listing date, exact price and exact mileage** (removed from or coarsened in the sample) | **Privacy.** With only about 100 listings on the market, model + year + state + exact price singled out 88% of sample listings. The sample therefore has region instead of state, no listing date, prices and mileage rounded to the nearest $500 / 500 miles, and % changes rounded to 1 decimal. |
| **Seller usernames, feedback, photos, listing URLs, postal codes** | **Privacy.** Never written to disk at all. `collect.py` keeps only a whitelist of fields, and the masked postal code is converted to a state and discarded at ingest. |
| **API keys** (`.env`) | **Security.** Credentials live in a git-ignored `.env`; `.env.example` shows the required variables. |
| Run logs (`data/logs/`) | Operational only; missed days are summarized in the cleaning report instead. |

*Size isn't the main reason for these exclusions. The full data is roughly 70k–140k listing-days, which is only a few MB compressed.*

**Sample caveat:** the proposal said no individual listings would be published. The sample is a compromise required by the assignment: it has no titles, IDs, state, listing date or seller information, its prices and mileage are rounded, and it covers only 50 listings. Because the market is so small, a determined person could still narrow some sample rows down to a few candidate listings. Rounding makes an exact match impossible, but it can't rule out a guess. I asked eBay developer support for written permission for academic use. If they decline, I will remove the sample and keep only aggregates.

## Methods

All analysis is in [`analysis.ipynb`](analysis.ipynb). It reads `data/clean/listing_days.csv` and writes the figures to `figures/`.

**Matching listings to bikes.** On eBay, a seller can end a listing and relist the same bike, and the relisted bike gets a new item ID. Between Nov 9 and Nov 15 this happened to most bikes. So the notebook follows a *bike* across snapshots using a fingerprint: model + model year + exact odometer reading + state. If a fingerprint is incomplete, or two listings share one on the same day, the notebook falls back to the item ID. In the current data that happened 0 times. Methods 2, 4 and 5 use this bike ID.

1. **Median asking price by region over time.** The median asking price for each region (snow / warm / other) in each period. A *model-adjusted* version expresses each price as a % above or below its model's overall median, so regions with different model mixes can be compared. The snow-minus-warm difference-in-differences (DiD) in medians gets a 95% bootstrap interval (5,000 resamples within each region × period cell).
2. **Same-bike price cuts.** For every bike present on both the first and the last snapshot: the % and $ change across that window, and whether any snapshot-to-snapshot step was a cut. Cut rates and median changes are compared by region, with a bootstrap interval for the snow-minus-warm difference in median % change.
3. **Supply over time.** Active listings per region on each snapshot, plus distinct bikes per region and model.
4. **Time until delisting.** For now, the share of bikes on the first snapshot that are still for sale on the latest one. It is computed both by item ID and by bike ID. A survival curve needs more snapshots.
5. **Regression.** OLS of `log(price) ~ model + model_year + log(1 + mileage) + region × period`, with warm states and the first period as baselines. Standard errors are clustered by bike. Coefficients are reported as % effects, exp(β) − 1.

**Deviations from proposal:**
- Raw snapshots are stored as compressed JSON Lines files rather than in PostgreSQL. Anyone can reproduce the pipeline without setting up a database.
- **Period = week.** The notebook groups by snapshot date while there are fewer than 3 weeks of data and switches to weeks automatically after that. With data now spanning four weeks, periods are the weeks starting Nov 9, Nov 16, Nov 30 and Dec 7.
- **Price cuts and delisting are measured per bike, not per eBay listing**, for the relisting reason above. The pipeline's `price_cut` column (item-ID based) is kept but is not used for findings.
- The model-adjusted price and the same-bike DiD were not in the proposal. Both were added because the regions' model mixes differ and because most bikes appear on more than one snapshot.

**Limitations:**
- **Only 10 of the 42 days through Dec 7 have been collected** (48 planned in total). Nothing before Nov 9 and nothing from Nov 17 to 30 exists, and those days can't be recovered, because the API returns only active listings. There is no late-October baseline.
- **Very few snow-state bikes (7).** The region comparison the question depends on has almost no power, and the same-bike comparison rests on 2 snow bikes. Supply is also concentrated: Florida alone has 85 of the 150 bikes, and the top 5 states have 86%. "Warm" is mostly "Florida."
- **The API shows a small slice of the market.** It returns roughly 100 clean fixed-price listings per day across all 12 models, far below the proposal's 1,500–3,000 estimate. The Aprilia RSV4 search returns one listing, titled "Aprillia," which the title filter drops.
- **The bike fingerprint is a heuristic.** It would wrongly merge two identical bikes with the same odometer reading in the same state. It would split one bike whose seller corrected the mileage. Neither case was detected in the current data, but neither can be ruled out.
- **Asking price ≠ sale price**, and "no longer listed" ≠ sold.
- Seller identity is never stored (privacy design), so dealers can't be separated from private sellers. Several patterns below look like dealer behavior, but that can't be confirmed.

## Findings

*10 snapshots (Nov 9 – Dec 7), 981 listing-days, 150 distinct bikes. Every number comes from the executed `analysis.ipynb`. The full write-up is in [`report.md`](report.md).*

**1. Sellers relist constantly.** Of the 101 listings on Nov 9, only 1 was still up under the same item ID on Dec 7. Matched by bike, 63 (62%) were still for sale, and 62 of them were on a new listing. Listings were typically 2–3 days old when observed. Measured by item ID, the data would show almost no price cuts and near-total "delisting," and both are artifacts of relisting.

**2. The same bikes got cheaper, by small amounts.** 49 of the 63 bikes seen on both Nov 9 and Dec 7 had at least one price cut, with a median cut of $300.

| Region | Repeat bikes | Any cut | Median change | Mean change |
|---|---|---|---|---|
| Snow | 2 | 0 | 0.0% | 0.0% |
| Warm | 44 | 40 | −2.2% | −2.8% |
| Other | 17 | 9 | −3.6% | −3.5% |

The notebook's same-bike snow − warm difference (+2.2 points, CI [+1.8, +2.6]) isn't meaningful: both snow bikes are at exactly 0%, so the bootstrap interval only reflects uncertainty in the warm group.

![Same-bike asking price change by region](figures/fig2_same_bike_price_change.png)

*Figure 2. Each dot is one bike listed on both Nov 9 and Dec 7, matched by model, year, mileage and state; 62 of 63 were relisted under a new eBay ID.*

**3. No reliable regional difference.** Model-adjusted medians moved from −5.2% to −11.8% in snow states (n = 10 → 3) and from +6.3% to +3.0% in warm states (n = 131 → 67). The snow − warm DiD is −3.2 points, in the predicted direction, but the 95% CI is [−24.0, +32.0]. The regression agrees:
- Snow × week of Dec 7: −11.1%, 95% CI [−29.8, +12.7], p = 0.33.
- Snow vs. warm in the first week: −5.1%, 95% CI [−11.1, +1.3], p = 0.11.
- Each newer model year adds about 4.4% to the asking price (p < 0.001). R² = 0.79.

![Model-adjusted asking price by region and week](figures/fig1_price_by_region.png)

*Figure 1. Each dot is one active listing; black bars are region medians. With only 7 snow-state bikes, the regional gap is not distinguishable from noise.*

**What this means.** Sellers do trim asking prices in late fall, by about 2% at relisting, but the data can't show whether that happens more in snow states. Any test of the "winter dump" claim on eBay has to follow bikes, not listings.

## AI Use

I used Claude (Anthropic) as an assistant. In the final week it reran the cleaning and analysis on all snapshots, found and fixed the OAuth token bug in `collect.py`, updated this README's numbers, and drafted `report.md` from my proposal and the notebook output. I chose the question, set up the eBay developer app, fixed the region definitions before collecting data, and reviewed every change. All numbers were checked against the executed notebook.

## How to Reproduce

1. **Clone the repo and install dependencies** (Python 3.10+)
   ```bash
   git clone https://github.com/huph18/Moto-Market-End-of-season-pricing.git
   cd Moto-Market-End-of-season-pricing
   python -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   ```
2. **Check the pipeline offline** (no eBay account needed). This builds a small synthetic fixture and tests the privacy filter, regions, cleaning rules, and price-cut logic:
   ```bash
   python tests/make_fixture.py
   python -m pytest -q tests
   ```
3. **Add credentials:** copy `.env.example` to `.env` and fill in your eBay app ID and secret, a contact email, and a random `SAMPLE_SALT`.
4. **Collect daily.** Run once by hand, then schedule it:
   ```bash
   python collect.py
   # cron: 17 6 * * *  /path/to/Moto-Market-End-of-season-pricing/run_daily.sh
   ```
   `run_daily.sh` runs `collect.py` from the repo's `.venv` and appends its output to `data/logs/cron.log`. On macOS, cron needs Full Disk Access to reach folders like Desktop or Documents. Cron also skips runs while the Mac is asleep, and a skipped day can't be collected afterward.
5. **Clean.** This writes `data/clean/`, `data/sample/`, and `output/cleaning_report.txt`:
   ```bash
   python clean.py
   ```
6. **Analyze.** This runs the notebook top to bottom, saves its outputs in place, and rewrites `figures/fig1_price_by_region.png` and `figures/fig2_same_bike_price_change.png`:
   ```bash
   jupyter nbconvert --to notebook --execute --inplace analysis.ipynb
   ```
   Without `data/clean/`, the notebook falls back to `data/sample/` and says so in its first output. Expect different numbers in that case, since the sample covers only 50 listings.

> Because the raw data can't be shared (see "What isn't in this repo"), exact numbers can only be reproduced by collecting your own snapshots over the same window. The code, the cleaning report, and the sample let a reader check every step of the method.
