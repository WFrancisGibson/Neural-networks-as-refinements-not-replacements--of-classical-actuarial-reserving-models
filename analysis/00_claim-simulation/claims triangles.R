source(here::here("analysis", "00_setup.R"))

n <- cfg$data$n_dev

trans <- fread(file.path(paths$raw, cfg$data$dir, "transactions.csv"),
               select = c("claim_no", "occurrence_period", "payment_period",
                          "payment_inflated"), data.table = FALSE)
sets <- triangle_sets(trans, n)
saveRDS(sets, file.path(paths$interim, "triangles.rds"))
round(c("observed" = sum(sets$upper, na.rm = TRUE),
        "true outstanding" = sum(sets$test, na.rm = TRUE),
        "after the last development period" = sum(sets$tail),
        "training half" = sum(sets$train, na.rm = TRUE),
        "validation half" = sum(sets$vali, na.rm = TRUE)) / cfg$data$scale,
      1)
