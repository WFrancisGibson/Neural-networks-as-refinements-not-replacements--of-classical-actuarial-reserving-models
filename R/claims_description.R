synthetic_portfolio <- function(dir, n) {
  claims <- fread(file.path(dir, "claims.csv"))
  trans <- fread(file.path(dir, "transactions.csv"),
                 select = c("claim_no", "occurrence_period", "occurrence_time",
                            "payment_time", "payment_period", "payment_size",
                            "payment_inflated"))
  factors <- readRDS(file.path(dir, "covariates_5factor.rds"))$factors
  for (v in names(factors)) {
    claims[[v]] <- factor(claims[[v]], levels = factors[[v]])
  }
  trans$dev <- trans$payment_period - trans$occurrence_period + 1
  trans$paid <- ifelse(trans$payment_period <= n, trans$payment_inflated, 0)
  trans$lag_paid <- trans$payment_inflated *
    (trans$payment_time - trans$occurrence_time)
  pay <- trans[, .(ultimate = sum(payment_inflated),
                   paid = sum(paid),
                   lag_paid = sum(lag_paid)),
               keyby = claim_no]
  claims <- merge(claims, pay, by = "claim_no")
  claims$outstanding <- claims$ultimate - claims$paid
  noti <- claims$occurrence_time + claims$notidel
  claims$rep_delay <- ceiling(noti) - claims$occurrence_period
  claims$status <- factor(ifelse(noti > n,
                                 "unreported",
                                 ifelse(noti + claims$setldel > n,
                                        "open",
                                        "closed")),
                          levels = c("closed", "open", "unreported"))
  list(claims = claims, trans = trans, features = names(factors))
}

combo_relativity <- function(combos, rel) {
  out <- rep(1, nrow(combos))
  pairs <- unique(paste(rel$factor_i, rel$factor_j, sep = "|"))
  for (p in pairs) {
    r <- rel[which(paste(rel$factor_i, rel$factor_j, sep = "|") == p), ]
    key <- paste(combos[[r$factor_i[1]]], combos[[r$factor_j[1]]])
    out <- out * r$relativity[match(key, paste(r$level_ik, r$level_jl))]
  }
  out
}
