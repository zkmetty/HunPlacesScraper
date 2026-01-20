#' Adaptive Google Places API Scraper (Multi-keyword & Vector Support)
#'
#' This function implements an adaptive spatial sampling strategy to exhaustively scrape
#' Google Places data. It accepts vectors for types and keywords, automatically iterating
#' through all combinations. It uses a hexagonal grid system that refines itself (drills down)
#' in areas with high density (where API limits are reached).
#'
#' @param start_shape An \code{sf} object (polygon) defining the area of interest (e.g., country border).
#' @param type A character vector of Google Places types (e.g., \code{c("bar", "restaurant")}).
#'   The function will iterate through each type.
#' @param keyword A character vector of keywords (e.g., \code{c("Tesco", "Lidl")}).
#'   The function will iterate through each keyword.
#' @param api_key A character string containing your valid Google Maps API Key.
#' @param radii_steps A numeric vector of radii (in meters) for the adaptive drill-down.
#'   Default is \code{c(50000, 25000, 10000, 5000, 1000)}.
#' @param output_dir A character string specifying the directory where intermediate \code{.rds} files will be saved.
#'   Files are named automatically based on the search term and radius (e.g., \code{results_Tesco_50000m.rds}).
#'
#' @details
#' The function displays a text-based progress bar for each radius level to monitor the scraping status.
#' It handles "zero results" gracefully and saves data incrementally to prevent loss in case of interruptions.
#'
#' @importFrom utils txtProgressBar setTxtProgressBar
#' @importFrom sf st_transform st_coordinates st_union st_buffer
#' @importFrom dplyr bind_rows
#' @export
fetch_places_adaptive <- function(start_shape, 
                                  type = NULL, 
                                  keyword = NULL, 
                                  api_key, 
                                  radii_steps = c(50000, 25000, 10000, 5000, 1000),
                                  output_dir = "data_output") {
  
  if(!dir.exists(output_dir)) dir.create(output_dir, recursive = TRUE)
  
  # Input normalizálás (hogy az expand.grid ne dobjon hibát, ha NULL)
  if (is.null(keyword)) keyword <- NA
  if (is.null(type)) type <- NA
  
  # Feladat lista generálása (Minden kombináció)
  task_grid <- expand.grid(k = keyword, t = type, stringsAsFactors = FALSE)
  
  # --- 1. Külső Ciklus: Feladatok (Keywords / Types) ---
  for (row_idx in 1:nrow(task_grid)) {
    
    curr_kw <- task_grid$k[row_idx]
    curr_type <- task_grid$t[row_idx]
    
    # NA visszaalakítása NULL-ra az API híváshoz
    api_kw <- if (is.na(curr_kw)) NULL else curr_kw
    api_type <- if (is.na(curr_type)) NULL else curr_type
    
    # Fájlnév slug készítése (tisztított név a fájlmentéshez)
    file_id_parts <- c(api_type, api_kw)
    file_slug <- paste(file_id_parts, collapse = "_")
    file_slug <- iconv(file_slug, to = "ASCII//TRANSLIT") 
    file_slug <- gsub("[^a-zA-Z0-9_]", "", file_slug)
    
    message(paste0("\n=== ÚJ KERESÉS INDÍTÁSA: ", 
                   ifelse(is.null(api_kw), "*", api_kw), " | ", 
                   ifelse(is.null(api_type), "*", api_type), " ==="))
    
    current_shape <- start_shape
    
    # --- 2. Belső Ciklus: Sugarak (Radii) ---
    for (r in radii_steps) {
      
      # Grid generálás a belső (utils.R) függvénnyel
      centers_eov <- .create_hex_grid(current_shape, r)
      centers_wgs <- sf::st_transform(centers_eov, 4326)
      coords <- sf::st_coordinates(centers_wgs)
      
      n_points <- nrow(coords)
      message(paste0("   >> Sugár: ", r, " méter | Pontok száma: ", n_points))
      
      results_list <- list()
      full_capacity_indices <- c()
      
      if (n_points > 0) {
        
        # Progress bar inicializálása
        pb <- utils::txtProgressBar(min = 0, max = n_points, style = 3)
        
        # --- 3. Grid Iteráció ---
        for (i in 1:n_points) {
          
          # API hívás a belső (utils.R) függvénnyel
          res <- .get_google_places(lat = coords[i, "Y"], 
                                    lon = coords[i, "X"], 
                                    radius = r, 
                                    type = api_type, 
                                    keyword = api_kw, 
                                    api_key = api_key)
          
          if (is.data.frame(res) && nrow(res) > 0) {
            # Metaadatok hozzáadása
            res$search_radius <- r
            res$grid_id <- i
            res$search_term <- paste(file_id_parts, collapse = " + ")
            
            results_list[[i]] <- res
            
            # Ha elértük a limitet, megjelöljük finomításra
            if (nrow(res) >= 60) {
              full_capacity_indices <- c(full_capacity_indices, i)
            }
          }
          
          # Progress bar frissítése
          utils::setTxtProgressBar(pb, i)
        }
        
        close(pb)
      }
      
      # Részeredmények mentése
      if (length(results_list) > 0) {
        batch_df <- dplyr::bind_rows(results_list)
        fname <- paste0("results_", file_slug, "_", r, "m.rds")
        saveRDS(batch_df, file = file.path(output_dir, fname))
      }
      
      # Drill-down ellenőrzés (tovább finomítás)
      if (length(full_capacity_indices) == 0) {
        message("   >> Nincs telített cella ezen a szinten (Ready).")
        break
      }
      
      # A következő körhöz csak a sűrű pontok környékét tartjuk meg
      full_points <- centers_eov[full_capacity_indices, ]
      current_shape <- sf::st_union(sf::st_buffer(full_points, dist = r))
    }
  }
  message("\n--- Minden feladat kész. ---")
}