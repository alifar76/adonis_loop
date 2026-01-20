#' Validate OTU Table File
#'
#' @param file_path Path to OTU table file
#' @return TRUE if valid, stops with error message if invalid
#' @keywords internal
validate_otu_table <- function(file_path) {
  if (!file.exists(file_path)) {
    stop(sprintf("OTU table file not found: %s", file_path))
  }

  if (file.info(file_path)$size == 0) {
    stop(sprintf("OTU table file is empty: %s", file_path))
  }

  # Check if file is readable
  tryCatch({
    test_read <- readLines(file_path, n = 2)
    if (length(test_read) < 2) {
      stop("OTU table must have at least a header and one data row")
    }
  }, error = function(e) {
    stop(sprintf("Cannot read OTU table file: %s", e$message))
  })

  TRUE
}

#' Validate Mapping File
#'
#' @param file_path Path to mapping file
#' @return TRUE if valid, stops with error message if invalid
#' @keywords internal
validate_mapping_file <- function(file_path) {
  if (!file.exists(file_path)) {
    stop(sprintf("Mapping file not found: %s", file_path))
  }

  if (file.info(file_path)$size == 0) {
    stop(sprintf("Mapping file is empty: %s", file_path))
  }

  # Check if file is readable and has required structure
  tryCatch({
    test_read <- read.table(file_path, header = TRUE, sep = "\t",
                           nrows = 1, check.names = FALSE, comment.char = "")
    if (ncol(test_read) < 2) {
      stop("Mapping file must have at least 2 columns (sample ID + metadata)")
    }
  }, error = function(e) {
    stop(sprintf("Cannot read mapping file: %s", e$message))
  })

  TRUE
}

#' Validate Distance Method
#'
#' @param method Distance method name
#' @return TRUE if valid, stops with error message if invalid
#' @keywords internal
validate_distance_method <- function(method) {
  valid_methods <- c("manhattan", "euclidean", "canberra", "clark", "bray",
                    "kulczynski", "jaccard", "gower", "altGower", "morisita",
                    "horn", "mountford", "raup", "binomial", "chao", "cao",
                    "mahalanobis", "chisq", "chord", "aitchison", "robust.aitchison")

  if (!method %in% valid_methods) {
    stop(sprintf(
      "Invalid distance method: %s\nValid methods: %s",
      method,
      paste(valid_methods, collapse = ", ")
    ))
  }

  TRUE
}

#' Load and Validate OTU Table
#'
#' @param file_path Path to OTU table file
#' @return Data frame with OTU table
#' @export
load_otu_table <- function(file_path) {
  validate_otu_table(file_path)

  tryCatch({
    data <- read.table(
      file_path,
      header = TRUE,
      sep = "\t",
      check.names = FALSE,
      row.names = 1,
      comment.char = "",
      skip = 1,
      quote = ""
    )

    # Validate structure
    if (nrow(data) == 0) {
      stop("OTU table contains no data rows")
    }

    if (ncol(data) == 0) {
      stop("OTU table contains no sample columns")
    }

    # Check for numeric data
    if (!all(sapply(data, is.numeric))) {
      stop("OTU table must contain only numeric abundance values")
    }

    message(sprintf("✓ Loaded OTU table: %d OTUs × %d samples",
                   nrow(data), ncol(data)))

    return(data)

  }, error = function(e) {
    stop(sprintf("Failed to load OTU table: %s", e$message))
  })
}

#' Load and Validate Mapping File
#'
#' @param file_path Path to mapping file
#' @return Data frame with metadata
#' @export
load_mapping_file <- function(file_path) {
  validate_mapping_file(file_path)

  tryCatch({
    metadata <- read.table(
      file_path,
      header = TRUE,
      sep = "\t",
      check.names = FALSE,
      comment.char = ""
    )

    # Validate structure
    if (nrow(metadata) == 0) {
      stop("Mapping file contains no data rows")
    }

    if (ncol(metadata) < 2) {
      stop("Mapping file must have at least 2 columns")
    }

    message(sprintf("✓ Loaded mapping file: %d samples × %d metadata variables",
                   nrow(metadata), ncol(metadata) - 1))

    return(metadata)

  }, error = function(e) {
    stop(sprintf("Failed to load mapping file: %s", e$message))
  })
}

#' Run PERMANOVA Test for Single Variable
#'
#' @param otu_data OTU table data frame
#' @param metadata Metadata data frame
#' @param var_index Index of metadata variable to test
#' @param method Distance method
#' @param permutations Number of permutations (default: 999)
#' @param seed Random seed for reproducibility (default: 123)
#' @return List with variable name, R2, and p-value
#' @keywords internal
run_single_permanova <- function(otu_data, metadata, var_index, method,
                                permutations = 999, seed = 123) {

  var_name <- colnames(metadata)[var_index]

  # Get samples without NAs for this variable
  valid_samples <- metadata[[1]][!is.na(metadata[[var_index]])]

  if (length(valid_samples) < 3) {
    warning(sprintf("Variable '%s' has fewer than 3 valid samples, skipping", var_name))
    return(list(
      variable = var_name,
      r2 = NA,
      pvalue = NA,
      error = "Insufficient samples"
    ))
  }

  # Subset OTU data
  subset_data <- otu_data[, colnames(otu_data) %in% valid_samples, drop = FALSE]

  if (ncol(subset_data) == 0) {
    warning(sprintf("No matching samples found for variable '%s'", var_name))
    return(list(
      variable = var_name,
      r2 = NA,
      pvalue = NA,
      error = "No matching samples"
    ))
  }

  # Transpose for adonis
  transposed_data <- t(subset_data)

  # Run PERMANOVA
  set.seed(seed)
  result <- tryCatch({
    if (!requireNamespace("vegan", quietly = TRUE)) {
      stop("Package 'vegan' is required. Install it with: install.packages('vegan')")
    }

    adonis_result <- vegan::adonis(
      transposed_data ~ metadata[[var_index]],
      data = metadata,
      method = method,
      permutations = permutations,
      autotransform = TRUE
    )

    aov_table <- adonis_result$aov.tab

    list(
      variable = var_name,
      r2 = aov_table[1, 5],
      pvalue = aov_table[1, 6],
      error = NA
    )

  }, error = function(e) {
    warning(sprintf("PERMANOVA failed for variable '%s': %s", var_name, e$message))
    list(
      variable = var_name,
      r2 = NA,
      pvalue = NA,
      error = e$message
    )
  })

  return(result)
}

#' Run PERMANOVA Analysis on All Metadata Variables
#'
#' @param otu_table_path Path to OTU table file
#' @param mapping_path Path to mapping file
#' @param output_path Path for output file
#' @param distance_method Distance/dissimilarity method
#' @param permutations Number of permutations (default: 999)
#' @param seed Random seed for reproducibility (default: 123)
#' @param verbose Print progress messages (default: TRUE)
#' @return Data frame with results (invisibly)
#' @export
run_permanova_analysis <- function(otu_table_path, mapping_path, output_path,
                                   distance_method, permutations = 999,
                                   seed = 123, verbose = TRUE) {

  start_time <- Sys.time()

  if (verbose) {
    message("\n=== PERMANOVA Analysis ===")
    message(sprintf("Distance method: %s", distance_method))
    message(sprintf("Permutations: %d", permutations))
    message(sprintf("Random seed: %d\n", seed))
  }

  # Validate inputs
  validate_distance_method(distance_method)

  # Load data
  otu_data <- load_otu_table(otu_table_path)
  metadata <- load_mapping_file(mapping_path)

  # Check sample ID overlap
  otu_samples <- colnames(otu_data)
  meta_samples <- as.character(metadata[[1]])

  overlap <- intersect(otu_samples, meta_samples)
  if (length(overlap) == 0) {
    stop("No overlapping sample IDs between OTU table and mapping file")
  }

  if (length(overlap) < length(otu_samples) || length(overlap) < length(meta_samples)) {
    warning(sprintf(
      "Sample ID mismatch: OTU table has %d samples, mapping file has %d, overlap is %d",
      length(otu_samples), length(meta_samples), length(overlap)
    ))
  }

  # Run PERMANOVA for each metadata variable
  num_vars <- ncol(metadata) - 1
  if (verbose) {
    message(sprintf("\nTesting %d metadata variables...\n", num_vars))
  }

  results <- lapply(2:ncol(metadata), function(i) {
    var_name <- colnames(metadata)[i]
    if (verbose) {
      message(sprintf("  [%d/%d] Testing: %s", i - 1, num_vars, var_name))
    }
    run_single_permanova(otu_data, metadata, i, distance_method, permutations, seed)
  })

  # Combine results
  results_df <- do.call(rbind, lapply(results, function(x) {
    data.frame(
      parameter = x$variable,
      R2 = x$r2,
      pvalue = x$pvalue,
      stringsAsFactors = FALSE
    )
  }))

  # Write output
  tryCatch({
    write.table(
      results_df,
      file = output_path,
      sep = "\t",
      col.names = TRUE,
      row.names = FALSE,
      quote = FALSE
    )
    if (verbose) {
      message(sprintf("\n✓ Results written to: %s", output_path))
    }
  }, error = function(e) {
    stop(sprintf("Failed to write output file: %s", e$message))
  })

  # Print summary
  if (verbose) {
    elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
    message(sprintf("\n✓ Analysis completed in %.2f seconds", elapsed))

    sig_results <- sum(results_df$pvalue < 0.05, na.rm = TRUE)
    message(sprintf("✓ Significant results (p < 0.05): %d/%d", sig_results, num_vars))
  }

  invisible(results_df)
}
