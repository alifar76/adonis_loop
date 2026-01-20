#!/usr/bin/env Rscript

#' Modern CLI for PERMANOVA Analysis
#'
#' Professional command-line interface with proper argument parsing,
#' validation, and help system.

# Load required functions
source_dir <- function(dir_path) {
  r_files <- list.files(dir_path, pattern = "\\.R$", full.names = TRUE)
  invisible(lapply(r_files, source))
}

# Get script directory and source functions
script_dir <- dirname(commandArgs(trailingOnly = FALSE)[4])
package_root <- dirname(script_dir)
source_dir(file.path(package_root, "R"))

#' Parse Command Line Arguments
#'
#' @return List of parsed arguments
parse_arguments <- function() {
  args <- commandArgs(trailingOnly = TRUE)

  # Help system
  if (length(args) == 0 || "--help" %in% args || "-h" %in% args) {
    cat("
╔══════════════════════════════════════════════════════════════════════╗
║                    PERMANOVA Analysis Tool                           ║
║                         adonis_loop v2.0                             ║
╚══════════════════════════════════════════════════════════════════════╝

DESCRIPTION:
  Performs PERMANOVA tests on microbiome OTU tables to assess the impact
  of metadata variables on community composition.

USAGE:
  Rscript adonis_loop_cli.R <otu_table> <mapping_file> <output> <method> [options]

REQUIRED ARGUMENTS:
  otu_table      Path to OTU table (QIIME format, tab-delimited)
  mapping_file   Path to metadata mapping file (tab-delimited)
  output         Path for output results file
  method         Distance/dissimilarity method

OPTIONAL ARGUMENTS:
  --permutations <n>   Number of permutations (default: 999)
  --seed <n>           Random seed for reproducibility (default: 123)
  --quiet              Suppress progress messages

DISTANCE METHODS:
  Common: canberra, bray, jaccard, euclidean, manhattan
  All: manhattan, euclidean, canberra, clark, bray, kulczynski,
       jaccard, gower, altGower, morisita, horn, mountford, raup,
       binomial, chao, cao, mahalanobis, chisq, chord, aitchison,
       robust.aitchison

EXAMPLES:
  # Basic usage with Canberra distance
  Rscript adonis_loop_cli.R otu_table.txt mapping.txt results.txt canberra

  # With custom permutations
  Rscript adonis_loop_cli.R otu_table.txt mapping.txt results.txt bray --permutations 9999

  # Quiet mode
  Rscript adonis_loop_cli.R otu_table.txt mapping.txt results.txt jaccard --quiet

INPUT FILE REQUIREMENTS:
  - OTU table: QIIME-compatible format, tab-delimited, numeric values
  - Mapping file: Tab-delimited with sample IDs in first column
  - Sample IDs must match between files
  - Sample IDs should not be purely numeric (add prefix if needed)

OUTPUT FORMAT:
  Tab-delimited file with columns:
  - parameter: Metadata variable name
  - R2: Proportion of variance explained
  - pvalue: Statistical significance

CITATION:
  If you use this tool, please cite:
  Anderson, M.J. (2001). A new method for non-parametric multivariate
  analysis of variance. Austral Ecology, 26: 32-46.

SUPPORT:
  Report issues at: https://github.com/alifar76/adonis_loop

")
    quit(status = 0)
  }

  # Parse required arguments
  if (length(args) < 4) {
    stop("Error: Missing required arguments. Use --help for usage information.")
  }

  parsed <- list(
    otu_table = args[1],
    mapping_file = args[2],
    output = args[3],
    method = args[4],
    permutations = 999,
    seed = 123,
    verbose = TRUE
  )

  # Parse optional arguments
  i <- 5
  while (i <= length(args)) {
    if (args[i] == "--permutations" && i + 1 <= length(args)) {
      parsed$permutations <- as.integer(args[i + 1])
      if (is.na(parsed$permutations) || parsed$permutations < 1) {
        stop("Error: --permutations must be a positive integer")
      }
      i <- i + 2
    } else if (args[i] == "--seed" && i + 1 <= length(args)) {
      parsed$seed <- as.integer(args[i + 1])
      if (is.na(parsed$seed)) {
        stop("Error: --seed must be an integer")
      }
      i <- i + 2
    } else if (args[i] == "--quiet") {
      parsed$verbose <- FALSE
      i <- i + 1
    } else {
      stop(sprintf("Error: Unknown argument '%s'. Use --help for usage information.", args[i]))
    }
  }

  return(parsed)
}

#' Main Entry Point
main <- function() {
  # Parse arguments
  args <- tryCatch(
    parse_arguments(),
    error = function(e) {
      cat(sprintf("\n%s\n\n", e$message))
      cat("Run with --help for usage information.\n\n")
      quit(status = 1)
    }
  )

  # Run analysis
  tryCatch({
    run_permanova_analysis(
      otu_table_path = args$otu_table,
      mapping_path = args$mapping_file,
      output_path = args$output,
      distance_method = args$method,
      permutations = args$permutations,
      seed = args$seed,
      verbose = args$verbose
    )

    if (args$verbose) {
      cat("\n✓ Success! Analysis completed without errors.\n\n")
    }

    quit(status = 0)

  }, error = function(e) {
    cat(sprintf("\n✗ Error: %s\n\n", e$message))
    quit(status = 1)
  })
}

# Run if called as script
if (!interactive()) {
  main()
}
