
# --- 1. API Hívó Motor (Internal) ---
.get_google_places <- function(lat, lon, radius, type = NULL, keyword = NULL, api_key) {
  base_url <- "https://maps.googleapis.com/maps/api/place/nearbysearch/json"
  
  query_params <- list(
    location = paste0(lat, ",", lon),
    radius = as.integer(radius),
    key = api_key
  )
  if (!is.null(type)) query_params$type <- type
  if (!is.null(keyword)) query_params$keyword <- keyword
  
  req <- GET(base_url, query = query_params)
  stop_for_status(req)
  
  json <- fromJSON(content(req, as = "text", encoding = "UTF-8"))
  results <- json$results
  
  # --- JAVÍTÁS KEZDETE ---
  # Ha nincs 'results' mező, vagy üres lista, azonnal NULL-t adunk vissza
  if (is.null(results) || length(results) == 0) {
    return(NULL)
  }
  # Ha a results lista (néha előfordul), próbáljuk data.frame-mé alakítani
  if (!is.data.frame(results)) {
    results <- tryCatch(bind_rows(results), error = function(e) NULL)
  }
  # --- JAVÍTÁS VÉGE ---
  
  # Lapozás (Pagination)
  while (!is.null(json$next_page_token)) {
    Sys.sleep(2) 
    req <- GET(base_url, query = list(pagetoken = json$next_page_token, key = api_key))
    json <- fromJSON(content(req, as = "text", encoding = "UTF-8"))
    
    if (length(json$results) > 0) {
      results <- bind_rows(results, json$results)
    }
  }
  
  return(results)
}

# --- 2. Hexagon Rács Generáló (Internal) ---
.create_hex_grid <- function(shape_sf, radius_m) {
  # Biztosítjuk, hogy EOV-ben vagyunk a méter alapú számításhoz
  shape_eov <- st_transform(shape_sf, 23700) 
  
  # Hexagon rács létrehozása
  # A sugarat átváltjuk cella távolságra (approx)
  grid <- st_make_grid(shape_eov, cellsize = radius_m * sqrt(3), square = FALSE, flat_topped = TRUE)
  
  # Csak azok, amik metszik a formát
  grid_sf <- st_sf(geometry = grid)
  intersects <- st_intersects(grid_sf, shape_eov, sparse = FALSE)[,1]
  final_grid <- grid_sf[intersects, ]
  
  # Középpontok visszaadása
  centers <- st_centroid(final_grid)
  return(centers)
}