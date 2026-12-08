source(here::here("analysis", "00_setup.R"))
tag <- cfg$dfnn$coding$tag
out_dir <- file.path("04_DFNN", cfg$dfnn$coding$out_dir)
tab_dir <- file.path(paths$tables, out_dir)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

n_ay <- cfg$data$n_dev
units <- cfg$data$scale
vali_split <- cfg$dfnn$training$validation_split
run_names <- c("variant_4_adam", "variant_4_adam_balance_correction")
fit_file <- function(run) {
  file.path(paths$processed, paste0(tag, "_fit_", run, ".rds"))
}

inits <- dfnn_initialisations(cfg$dfnn)
grid_runs <- dfnn_grid_runs(cfg$dfnn, cfg$seed)
full <- ave(file.exists(fit_file(grid_runs$run)),
            grid_runs$part,
            grid_runs$block,
            FUN = all)
grid_runs <- grid_runs[full]

nag_runs <- grid_runs[, .(seeds = paste(seed[c(1, .N)], collapse = "-")),
                      by = .(part, hidden, optimizer, variant, block)]
nag_runs$run <- paste0("nag_", nag_runs$part, "_", nag_runs$hidden, "_",
                       nag_runs$optimizer, "_", nag_runs$variant, "_b",
                       nag_runs$block)
table(factor(grid_runs$part, levels = names(inits)),
      dnn = "runs of the initialisations")
c("nagging predictors" = nrow(nag_runs))

cells <- readRDS(file.path(paths$interim, "dfnn_cells.rds"))
cum <- as.matrix(cells[, paste0("cum_", 0:(n_ay - 1)), with = FALSE])
inputs <- readRDS(file.path(paths$interim, paste0(tag, "_inputs.rds")))
x_id <- inputs$x_id
learn_rows <- inputs$learn_rows
diag_rows <- inputs$diag_rows
m_diag <- n_ay - cells$i[diag_rows]
rows <- which(cells$i > 1)
homogeneous <- readRDS(file.path(paths$processed, "dfnn_homogeneous.rds"))
zero <- readRDS(file.path(paths$processed, "dfnn_zero_claim_features.rds"))

fits <- list()
f_x <- list()
for (r in c(run_names, grid_runs$run)) {
  run <- readRDS(fit_file(r))
  fits[[r]] <- run$fits
  f_x[[r]] <- run$f_x
}

for (k in seq_len(nrow(nag_runs))) {
  members <- f_x[grid_runs$run[grid_runs$part == nag_runs$part[k] &
                                 grid_runs$hidden == nag_runs$hidden[k] &
                                 grid_runs$optimizer == nag_runs$optimizer[k] &
                                 grid_runs$variant == nag_runs$variant[k] &
                                 grid_runs$block == nag_runs$block[k]]]
  f_nag <- sapply(1:(n_ay - 1), function(j) {
    rowMeans(sapply(members, function(f) f[, j]))
  })
  f_x[[nag_runs$run[k]]] <- f_nag
  fits[[nag_runs$run[k]]] <- lapply(1:(n_ay - 1), function(j) {
    r <- learn_rows[[j]]
    res2 <- (cum[r, j + 1] - f_nag[x_id[r], j] * cum[r, j])^2 / cum[r, j]
    train <- seq_len(floor(length(r) * (1 - vali_split)))
    list(loss = sum(res2), loss_vali = sum(res2[-train]))
  })
}

f_prod <- lapply(f_x, function(f) {
  f_diag <- f[x_id[diag_rows], ]
  exp(rowSums(ifelse(outer(m_diag, 1:(n_ay - 1), "<"), log(f_diag), 0)))
})
reserves <- lapply(f_prod, function(fp) {
  if (!all(is.finite(fp))) return(NULL)
  fp_all <- rep(1, length(rows))
  fp_all[match(diag_rows, rows)] <- fp
  dfnn_reserves(rep(1, length(rows)),
                cells$i[rows],
                cells$c_diag[rows],
                fp_all,
                zero$ult_zero)
})
diverged <- sapply(f_x, function(f) {
  sum(colSums(!is.finite(f[x_id[diag_rows], ])) > 0)
})

cells$true <- cum[, n_ay] - cells$c_diag

tri <- rowsum(cum, cells$i)
dfcl <- dfcl_fit(tri)

true_total <- sum(cells$true[rows])
pooled_ay <- unique(zero$factors$i[zero$factors$pooled])
main_runs <- NULL
for (r in run_names) {
  res <- reserves[[r]]
  main_runs <- rbind(
    main_runs,
    data.table(run = r,
               true = true_total / units,
               CL = sum(dfcl$by_origin$ibnr) / units,
               reserve = sum(res$reserve) / units,
               zero_claim_features = sum(res$part2) / units,
               zero_claim_features_pooled =
                 sum(res$part2[res$i %in% pooled_ay]) / units,
               loss = sum(sapply(fits[[r]], `[[`, "loss")) / units,
               loss_vali = sum(sapply(fits[[r]], `[[`, "loss_vali")) / units,
               epochs = paste(sapply(fits[[r]], function(fit) {
                 paste0(fit$epochs_used, "/", fit$epochs_run)
               }),
               collapse = " "))
  )
}
main_runs$bias_pct <- 100 * (main_runs$reserve / main_runs$true - 1)
main_runs$bias_cl_pct <- 100 * (main_runs$CL / main_runs$true - 1)
round_cols <- setdiff(names(main_runs), c("run", "epochs"))
main_runs[, (round_cols) := lapply(.SD, round, 1), .SDcols = round_cols]
main_runs[, !"epochs"]

fwrite(main_runs, file.path(tab_dir, "dfnn_main_runs.csv"))

development <- sapply(seq_along(learn_rows), function(j) {
  r <- learn_rows[[j]]
  train <- r[seq_len(floor(length(r) * (1 - vali_split)))]
  f <- f_x[[run_names[1]]][x_id[train], j]
  c(observed = sum(cum[train, j + 1] - cum[train, j]),
    fitted = sum((f - 1) * cum[train, j]))
})
reserve <- sapply(reserves[run_names], function(res) sum(res$reserve))
balance_correction <- data.table(
  true_reserve = true_total / units,
  observed_development_training = sum(development["observed", ]) / units,
  fitted_development_before_correction = sum(development["fitted", ]) / units,
  reserve_before_correction = reserve[[1]] / units,
  reserve_after_correction = reserve[[2]] / units,
  bias_pct_before_correction = 100 * (reserve[[1]] / true_total - 1),
  bias_pct_after_correction = 100 * (reserve[[2]] / true_total - 1)
)
balance_correction
fwrite(balance_correction, file.path(tab_dir, "dfnn_balance_correction.csv"))

for (g in unique(grid_runs$part)) {
  grid <- grid_runs[part == g, !"part"]
  nag <- nag_runs[part == g, !"part"]

  grid$parameters <- sapply(fits[grid$run], function(run) run[[1]]$n_par)
  for (k in c("run_time", "epochs_used", "epochs_run", "loss", "loss_vali")) {
    grid[[k]] <- sapply(fits[grid$run], function(run) {
      sum(sapply(run, `[[`, k))
    })
  }
  grid$diverged <- diverged[grid$run]
  grid$loss <- grid$loss / units
  grid$loss_vali <- grid$loss_vali / units
  grid$loss_hom <- sum(homogeneous$loss) / units
  grid$true <- true_total / units
  grid$reserve <- sapply(reserves[grid$run], function(res) {
    if (is.null(res)) NA else sum(res$reserve)
  }) / units
  grid$bias_pct <- 100 * (grid$reserve / grid$true - 1)

  nag$diverged <- diverged[nag$run]
  for (k in c("loss", "loss_vali")) {
    nag[[k]] <- sapply(fits[nag$run], function(run) {
      sum(sapply(run, `[[`, k))
    }) / units
  }
  nag$true <- true_total / units
  nag$reserve <- sapply(reserves[nag$run], function(res) {
    if (is.null(res)) NA else sum(res$reserve)
  }) / units
  nag$bias_pct <- 100 * (nag$reserve / nag$true - 1)

  cl_total <- sum(dfcl$by_origin$ibnr) / units
  seed_spread <- grid[, .(seeds = .N,
                          diverged = sum(diverged > 0),
                          reserve_mean = mean(reserve, na.rm = TRUE),
                          reserve_sd = sd(reserve, na.rm = TRUE),
                          bias_pct_mean = mean(bias_pct, na.rm = TRUE),
                          bias_pct_sd = sd(bias_pct, na.rm = TRUE),
                          bias_pct_min = min(bias_pct, na.rm = TRUE),
                          bias_pct_median = median(bias_pct, na.rm = TRUE),
                          bias_pct_max = max(bias_pct, na.rm = TRUE),
                          closer_than_cl = mean(abs(reserve - true) <
                                                  abs(cl_total - true),
                                                na.rm = TRUE)),
                      by = .(hidden, optimizer, variant)]
  nag_wide <- dcast(nag, hidden + optimizer + variant ~ block,
                    value.var = "bias_pct")
  blocks <- sort(unique(nag$block))
  setnames(nag_wide,
           as.character(blocks),
           paste0("nagging_bias_pct_", blocks))
  seed_spread <- merge(seed_spread, nag_wide, sort = FALSE)
  round_cols <- setdiff(names(seed_spread),
                        c("hidden", "optimizer", "variant", "seeds",
                          "diverged"))
  seed_spread[, (round_cols) := lapply(.SD, round, 2), .SDcols = round_cols]
  print(seed_spread[order(variant)])

  round_cols <- c("loss", "loss_vali", "true", "reserve", "bias_pct")
  nag[, (round_cols) := lapply(.SD, round, 1), .SDcols = round_cols]

  round_cols <- c("run_time", "loss", "loss_vali", "loss_hom", "true",
                  "reserve", "bias_pct")
  grid[, (round_cols) := lapply(.SD, round, 1), .SDcols = round_cols]
  print(grid[seed == cfg$seed, !c("run", "seed", "true", "loss_hom")])
  print(dcast(grid[seed == cfg$seed],
              optimizer ~ variant + hidden,
              value.var = "bias_pct"))

  tab_grid <- file.path(tab_dir, paste0("dfnn_", g))
  fwrite(grid, paste0(tab_grid, "_layers_optimisers.csv"))
  fwrite(seed_spread, paste0(tab_grid, "_seed_spread.csv"))
  fwrite(nag, paste0(tab_grid, "_nagging.csv"))
}
