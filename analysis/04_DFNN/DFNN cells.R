source(here::here("analysis", "00_setup.R"))

n_ay <- cfg$data$n_dev
units <- cfg$data$scale
features <- c("Legal Representation", "Injury Severity", "Age of Claimant",
              "Vehicle type", "Business use")
age <- cfg$dfnn$coding$age
tag <- cfg$dfnn$coding$tag

claims <- fread(file.path(paths$raw, cfg$data$dir, "claims.csv"),
                select = c("claim_no", "occurrence_period", "occurrence_time",
                           "notidel", features))
trans <- fread(file.path(paths$raw, cfg$data$dir, "transactions.csv"),
               select = c("claim_no", "occurrence_period", "payment_period",
                          "payment_inflated"))
claims$i <- claims$occurrence_period
claims$reported <- claims$occurrence_time + claims$notidel <= n_ay

cells <- claims[, .(n_claims = .N, n_reported = sum(reported)),
                keyby = c("i", features)]
claims$cell <- cells[claims, on = c("i", features), which = TRUE]
trans$cell <- claims$cell[match(trans$claim_no, claims$claim_no)]
trans$j <- trans$payment_period - trans$occurrence_period

paid <- trans[j < n_ay, .(paid = sum(payment_inflated)), by = .(cell, j)]
cum <- matrix(0,
              nrow(cells),
              n_ay,
              dimnames = list(NULL, paste0("cum_", 0:(n_ay - 1))))
cum[cbind(paid$cell, paid$j + 1)] <- paid$paid
for (j in 2:n_ay) cum[, j] <- cum[, j - 1] + cum[, j]
cells <- cbind(cells, cum)
cells$c_diag <- cum[cbind(seq_len(nrow(cum)), n_ay - cells$i + 1)]
observed <- outer(cells$i, 0:(n_ay - 1), "+") <= n_ay
save_run(cells, file.path(paths$interim, "dfnn_cells.rds"))

stopifnot(isTRUE(all.equal(unname(rowsum(cum, cells$i)),
                           unname(t(apply(claims_triangle(trans, n_ay),
                                          1,
                                          cumsum))))))

c("cells" = nrow(cells),
  "feature values x" = uniqueN(cells[, features, with = FALSE]),
  "observed cells with C < 0" = sum(cum < 0 & observed),
  "diagonal cells with C = 0" = sum(cells$c_diag == 0),
  "claims of these cells" = sum(cells$n_claims[cells$c_diag == 0]),
  "payments after development year J" =
    round(sum(trans$payment_inflated[trans$j >= n_ay]) / units))
round(c("claims not reported at the end of year I (%)" =
          100 * mean(!claims$reported)), 1)
rm(claims, trans, paid)

x_cells <- NULL
for (v in features) {
  if (v == "Age of Claimant" && age == "numeric_coding") {
    x_v <- unlist(cfg$dfnn$coding$age_midpoints)[cells[[v]]]
    x_v <- 2 * (x_v - min(x_v)) / (max(x_v) - min(x_v)) - 1
    cat(v, ": numeric, scaled midpoints ",
        paste(round(sort(unique(x_v)), 3), collapse = " "), "\n", sep = "")
    x_cells <- cbind(x_cells, unname(x_v))
  } else {
    n_lab <- cells[, .(n = sum(n_reported)), by = v]
    ref <- n_lab[[v]][which.max(n_lab$n)]
    cat(v, ": ", nrow(n_lab), " labels, reference label ", ref, "\n", sep = "")
    lab <- relevel(factor(cells[[v]]), ref = as.character(ref))
    x_cells <- cbind(x_cells, model.matrix(~lab)[, -1])
  }
}
d <- ncol(x_cells)
d

values <- unique(cells[, features, with = FALSE])
x_id <- values[cells, on = features, which = TRUE]
x <- x_cells[match(seq_len(nrow(values)), x_id), ]
stopifnot(all(x[x_id, ] == x_cells))

learn_rows <- lapply(1:(n_ay - 1), function(j) {
  which(cells$i <= n_ay - j & cum[, j] > 0)
})
diag_rows <- which(cells$i > 1 & cells$c_diag > 0)
save_run(list(x = x,
              x_id = x_id,
              learn_rows = learn_rows,
              diag_rows = diag_rows),
         file.path(paths$interim, paste0(tag, "_inputs.rds")))

vali_split <- cfg$dfnn$training$validation_split
homogeneous <- data.frame(j = 1:(n_ay - 1), n_cells = lengths(learn_rows))
homogeneous$steps <- ceiling(floor(homogeneous$n_cells * (1 - vali_split)) /
                               cfg$dfnn$training$batch_size)
homogeneous$f_hom <- sapply(1:(n_ay - 1), function(j) {
  r <- learn_rows[[j]]
  sum(cum[r, j + 1]) / sum(cum[r, j])
})
homogeneous$loss <- sapply(1:(n_ay - 1), function(j) {
  r <- learn_rows[[j]]
  sum((cum[r, j + 1] - homogeneous$f_hom[j] * cum[r, j])^2 / cum[r, j])
})
save_run(homogeneous,
         file.path(paths$processed, "dfnn_homogeneous.rds"))
cbind(homogeneous[, 1:3],
      f_hom = round(homogeneous$f_hom, 4),
      loss_millions = round(homogeneous$loss / units, 1))

r <- learn_rows[[1]]
c("feature values x with C_{i,0}(x) > 0" = uniqueN(x_id[r]),
  "learning cells j = 1" = length(r))
range(cells$i[r[-seq_len(floor(length(r) * (1 - vali_split)))]])

zero <- dfnn_zero_claim_features(ifelse(observed, cum, NA),
                                 cells$i,
                                 rep(1, nrow(cells)))
stopifnot(all(is.finite(zero$ult_zero)))
save_run(zero, file.path(paths$processed, "dfnn_zero_claim_features.rds"))

pooled <- zero$factors[zero$factors$pooled, ]
pooled$g_first <- zero$factors$g[match(paste(pooled$i, n_ay - pooled$i),
                                       paste(zero$factors$i, zero$factors$j))]
pooled

round(zero$ult_zero / units, 1)
c("zero claim feature factors" = nrow(zero$factors),
  "pooled" = nrow(pooled),
  "pooled, g_first > 0" = sum(pooled$g_first > 0))
round(c("reserve of the zero claim features" = sum(zero$ult_zero),
        "of the accident years with a pooled factor" =
          sum(zero$ult_zero[1, unique(pooled$i)])) / units, 1)
