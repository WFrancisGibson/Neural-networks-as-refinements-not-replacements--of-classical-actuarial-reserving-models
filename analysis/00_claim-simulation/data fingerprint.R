source(here::here("analysis", "00_setup.R"))

data_dir <- file.path(paths$raw, cfg$data$dir)
fp_file <- here::here("analysis", "00_claim-simulation", "fingerprints",
                      paste0(cfg$dataset, ".csv"))
n <- cfg$data$n_dev

check <- "check" %in% commandArgs(trailingOnly = TRUE)
stopifnot("no fingerprint file of this data set to check against" =
            !check || file.exists(fp_file))

files <- c("claims.csv", "transactions.csv")
features <- c("Legal Representation", "Injury Severity", "Age of Claimant",
              "Vehicle type", "Business use")
claims <- fread(file.path(data_dir, "claims.csv"))
trans <- fread(file.path(data_dir, "transactions.csv"),
               select = c("claim_no", "occurrence_period", "payment_period",
                          "payment_inflated"),
               data.table = FALSE)
sets <- triangle_sets(trans, n)
cell <- paste("AY", row(sets$full), "DY", col(sets$full))
obs <- which(!is.na(sets$train))
by_ay <- claims[, .(claims = .N,
                    reported = sum(occurrence_time + notidel <= n),
                    claim_size = sum(claim_size),
                    notidel = sum(notidel),
                    setldel = sum(setldel)),
                keyby = .(AY = occurrence_period)]
by_ay$AY <- paste("AY", by_ay$AY)
pay <- rowsum(trans$payment_inflated, trans$claim_no)
claims$paid <- pay[match(claims$claim_no, as.integer(rownames(pay))), 1]
by_level <- rbindlist(lapply(features, function(v) {
  claims[, .(claims = .N, paid = sum(paid)),
         keyby = .(level = paste(v, "=", get(v)))]
}))
fp <- rbind(
  fingerprint_rows("portfolio",
                   c("claims", "payments"),
                   c(nrow(claims), nrow(trans)),
                   "count"),
  fingerprint_rows("checksum",
                   c("sum of claim_no x claim_size",
                     "sum of row number x payment_inflated"),
                   c(sum(claims$claim_no * claims$claim_size),
                     sum(seq_len(nrow(trans)) * trans$payment_inflated))),
  fingerprint_rows("incremental payments", cell, as.vector(sets$full)),
  fingerprint_rows("payments after the last development period",
                   paste("AY", 1:n),
                   sets$tail),
  fingerprint_rows("incremental payments of the training half",
                   cell[obs],
                   sets$train[obs]),
  fingerprint_rows("claims by accident period",
                   by_ay$AY,
                   by_ay$claims,
                   "count"),
  fingerprint_rows("claims reported by the valuation date",
                   by_ay$AY,
                   by_ay$reported,
                   "count"),
  fingerprint_rows("claim_size by accident period",
                   by_ay$AY,
                   by_ay$claim_size),
  fingerprint_rows("notidel by accident period", by_ay$AY, by_ay$notidel),
  fingerprint_rows("setldel by accident period", by_ay$AY, by_ay$setldel),
  fingerprint_rows("claims by feature level",
                   by_level$level,
                   by_level$claims,
                   "count"),
  fingerprint_rows("payments by feature level",
                   by_level$level,
                   by_level$paid)
)

fp <- rbind(fp,
            fingerprint_rows("md5 of the file",
                             files,
                             unname(tools::md5sum(file.path(data_dir, files))),
                             "info"))
if (file.exists(fp_file)) {
  old <- fread(fp_file, colClasses = "character", data.table = FALSE)
  differences <- fingerprint_diff(fp, old)
  if (nrow(differences) > 0) print(head(differences, 20))
  stopifnot(nrow(differences) == 0)
  cat("fingerprint of ", cfg$dataset, ": identical (",
      sum(fp$type != "info"), " rows compared)\n", sep = "")
} else {
  dir.create(dirname(fp_file), showWarnings = FALSE)
  fwrite(fp, fp_file)
  cat("fingerprint of ", cfg$dataset, ": written (", nrow(fp), " rows)\n",
      sep = "")
}
