library(testthat)

# Source all R files
r_files <- list.files("../../R", pattern = "\\.R$", full.names = TRUE)
invisible(lapply(r_files, source))

test_check("adonis_loop")
