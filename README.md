
# HunPlacesScraper

**HunPlacesScraper** is an R package designed to overcome the strict
60-result limit of the Google Places API. It implements an **adaptive
hexagonal grid sampling** strategy to exhaustively scrape Points of
Interest (POIs) over large geographic areas (e.g., entire countries).

## The Problem

The Google Places API (`nearbySearch`) truncates results at 60 items per
query, regardless of the search radius. In dense urban areas, a single
API call with a 50km radius will miss the vast majority of POIs.

## The Solution

This package uses a recursive “drill-down” algorithm:

1.  **Adaptive Grid:** It covers the target area with a hexagonal grid.
    If a cell is “saturated” (60 results), it recursively subdivides
    that area into finer grids (smaller radii).
2.  **Multi-Keyword Support:** You can pass vectors of keywords (e.g.,
    `c("Tesco", "Aldi")`), and the scraper will iterate through all
    combinations automatically.
3.  **Robustness:** Data is saved incrementally to prevent loss. The
    package handles API pagination and “zero results” gracefully.

## Installation

You can install the development version from
[GitHub](https://github.com/) with:
devtools::install_github(“\[zkmetty\]/HunPlacesScraper”)

Prerequisites You need a valid Google Maps Platform API Key with the
Places API enabled.

Tip: Never hardcode your API key in scripts. Store it in your .Renviron
file or use an environment variable.

## Usage Example

Here is a complete workflow to scrape multiple supermarket chains in
Hungary.

\#library(HunPlacesScraper) library(sf)

## 1. Load the built-in Hungary boundary data

No need for external map packages!

\#data(“hungary_sf”)

## 2. Run the Adaptive Scraper

We search for “supermarket” type, but filter for specific chains using
keywords. The function will run the adaptive algorithm for EACH keyword
sequentially.

\#fetch_places_adaptive( start_shape = hungary_sf, type = “supermarket”,
keyword = c(“Tesco”, “Aldi”, “Lidl”, “Spar”), \# \<— Vector support!
api_key = “YOUR_GOOGLE_API_KEY”, radii_steps = c(50000, 25000, 10000,
5000), output_dir = “scraped_supermarkets” )

## 3. Process and Visualize Results

This reads the saved RDS files, deduplicates by place_id, and filters
points to ensure they are strictly within the country borders.

\#final_places \<- process_and_plot_places( output_dir =
“scraped_supermarkets”, boundary_sf = hungary_sf )

## View results

head(final_places)

## Key Functions

fetch_places_adaptive(): The main engine. Handles grid generation, API
calls, pagination, and recursive drill-down. Shows a progress bar for
long-running tasks.

process_and_plot_places(): Post-processing tool. Merges intermediate
files, removes duplicates based on place_id, performs spatial subsetting
(keeping points only within the polygon), and generates a diagnostic map
using ggplot2.

data(“hungary_sf”): Built-in dataset containing the boundary of Hungary
(sf polygon), optimized for this package.

# License MIT
