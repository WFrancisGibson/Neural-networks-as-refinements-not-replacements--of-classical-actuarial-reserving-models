source(here::here("analysis", "00_setup.R"))
tab_dir <- file.path(paths$tables, "03_bCCNN")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

scale <- cfg$data$scale
train_cfg <- cfg$bccnn$training
ro_cfg <- cfg$data$rolling_origin

grid_cfg <- cfg$bccnn$grid
rules <- unlist(cfg$bccnn$stopping$rules)
seeds <- cfg$seed + seq_len(grid_cfg$seeds) - 1
settings <- c("hidden", "activation", "dropout", "optimizer", "batch_size")
runs <- bccnn_grid_runs(grid_cfg, cfg$seed)
run_tab <- rbindlist(lapply(runs, function(p) {
  data.table(hidden = paste(p$hidden, collapse = "-"),
             activation = p$activation,
             dropout = p$dropout,
             optimizer = p$optimizer,
             batch_size = if (is.null(p$batch_size)) "full" else
               as.character(p$batch_size),
             seed = p$seed,
             learning_rate = p$learning_rate)
}))
run_tab$combo <- paste0(run_tab$hidden, "_", run_tab$activation,
                        "_d", run_tab$dropout, "_", run_tab$optimizer,
                        "_b", run_tab$batch_size)
run_tab$run <- names(runs)
run_tab$parameters <- sapply(strsplit(run_tab$hidden, "-"), function(q) {
  q <- c(2, as.numeric(q))
  sum((q[-length(q)] + 1) * q[-1]) + q[length(q)] + 2
})
established <- paste0(paste(cfg$bccnn$model$hidden, collapse = "-"),
                      "_", cfg$bccnn$model$activation,
                      "_d", cfg$bccnn$model$dropout,
                      "_", train_cfg$optimizer,
                      "_b", if (is.null(train_cfg$batch_size)) "full" else
                        train_cfg$batch_size)

sets <- readRDS(file.path(paths$interim, "triangles.rds"))
dat_upper <- sets$upper / scale
truth <- sets$test / scale
true_total <- sum(truth, na.rm = TRUE)
parts <- rolling_origin(dat_upper,
                        ro_cfg$test_periods,
                        ro_cfg$vali_periods,
                        ro_cfg$exclude)
fits <- lapply(setNames(nm = run_tab$run), function(r) {
  readRDS(file.path(paths$processed, paste0("bccnn_grid_fit_", r, ".rds")))
})
stopifnot("runs of another final_fit" =
            length(unique(sapply(fits, `[[`, "final_fit"))) == 1,
          "runs with another fixed number of steps" =
            length(unique(sapply(fits, `[[`, "fixed"))) == 1)
fixed <- fits[[1]]$fixed
c("final fit" = fits[[1]]$final_fit, "fixed steps" = fixed)

grid <- rbindlist(lapply(seq_along(fits), function(i) {
  fit <- fits[[i]]
  rbindlist(lapply(rules, function(r) {
    data.table(run_tab[i],
               rule = r,
               steps = fit$steps[[r]],
               bccnn_scores(fit$mu[[r]],
                            fit$mu_test[[r]],
                            dat_upper,
                            truth,
                            parts),
               run_time = fit$run_time,
               time_fit = fit$time_fit)
  }))
}))
grid$rule <- factor(grid$rule, levels = rules)
grid$true <- true_total
grid$bias_pct <- 100 * (grid$reserve / true_total - 1)

ccodp <- ccodp_fit(dat_upper)
cl <- bccnn_scores(ccodp$mu,
                   lapply(parts[-length(parts)], function(part) {
                     ccodp_fit(part$y)$mu
                   }),
                   dat_upper,
                   truth,
                   parts)
cl$bias_pct <- 100 * (cl$reserve / true_total - 1)
round(cl, 4)

mean_mu <- function(m) Reduce(`+`, m) / length(m)
combos <- unique(run_tab[, c("combo", settings), with = FALSE])
nag <- NULL
for (size in grid_cfg$nagging) {
  blocks <- split(seeds, ceiling(seq_along(seeds) / size))
  for (k in seq_len(nrow(combos))) {
    for (b in seq_along(blocks)) {
      members <- fits[run_tab$run[run_tab$combo == combos$combo[k] &
                                    run_tab$seed %in% blocks[[b]]]]
      for (r in rules) {
        mu <- mean_mu(lapply(members, function(fit) fit$mu[[r]]))
        mu_test <- lapply(seq_along(members[[1]]$mu_test[[r]]), function(j) {
          mean_mu(lapply(members, function(fit) fit$mu_test[[r]][[j]]))
        })
        nag <- rbind(nag,
                     data.table(combos[k],
                                rule = r,
                                networks = size,
                                block = b,
                                seeds = paste(range(blocks[[b]]),
                                              collapse = "-"),
                                bccnn_scores(mu,
                                             mu_test,
                                             dat_upper,
                                             truth,
                                             parts)))
      }
    }
  }
}
nag$rule <- factor(nag$rule, levels = rules)
nag$true <- true_total
nag$bias_pct <- 100 * (nag$reserve / true_total - 1)
nag$predictor <- paste0("nag", nag$networks, "_b", nag$block)

seed_spread <- grid[, .(parameters = parameters[1],
                        seeds = .N,
                        diverged = sum(!is.finite(reserve)),
                        steps_mean = mean(steps),
                        time_fit_mean = mean(time_fit),
                        test_loss_mean = mean(test_loss_per_cell, na.rm = TRUE),
                        test_loss_sd = sd(test_loss_per_cell, na.rm = TRUE),
                        loss_out_mean = mean(loss_out, na.rm = TRUE),
                        loss_out_sd = sd(loss_out, na.rm = TRUE),
                        bias_pct_mean = mean(bias_pct, na.rm = TRUE),
                        bias_pct_sd = sd(bias_pct, na.rm = TRUE),
                        bias_pct_min = min(bias_pct, na.rm = TRUE),
                        bias_pct_median = median(bias_pct, na.rm = TRUE),
                        bias_pct_max = max(bias_pct, na.rm = TRUE),
                        closer_than_cl = mean(abs(reserve - true) <
                                                abs(cl$reserve - true),
                                              na.rm = TRUE)),
                    by = c(settings, "rule")]
nag_wide <- dcast(nag,
                  hidden + activation + dropout + optimizer + batch_size +
                    rule ~ predictor,
                  value.var = c("test_loss_per_cell", "bias_pct"))
seed_spread <- merge(seed_spread,
                     nag_wide,
                     by = c(settings, "rule"),
                     sort = FALSE)
seed_spread <- seed_spread[order(test_loss_mean)]
round_cols <- setdiff(names(seed_spread),
                      c(settings, "rule", "parameters", "seeds", "diverged"))
seed_spread[, (round_cols) := lapply(.SD, round, 4), .SDcols = round_cols]
seed_spread[, c(settings, "rule", "steps_mean", "test_loss_mean",
                "test_loss_sd", "bias_pct_mean", "bias_pct_sd",
                "closer_than_cl"), with = FALSE]

main_effects <- rbindlist(lapply(c("rule", settings), function(v) {
  grid[, .(setting = v,
           runs = .N,
           diverged = sum(!is.finite(reserve)),
           steps = mean(steps),
           test_loss_per_cell = mean(test_loss_per_cell, na.rm = TRUE),
           loss_out = mean(loss_out, na.rm = TRUE),
           bias_pct = mean(bias_pct, na.rm = TRUE),
           abs_bias_pct = mean(abs(bias_pct), na.rm = TRUE)),
       by = .(rule, level = as.character(get(v)))]
}))
setcolorder(main_effects, c("setting", "level", "rule"))
cbind(main_effects[, 1:5], round(main_effects[, -(1:5)], 4))

by_rule <- rbindlist(list("all combinations" = grid,
                          "established bCCNN" = grid[combo == established]),
                     idcol = "scope")
by_rule$scope <- factor(by_rule$scope, levels = unique(by_rule$scope))
rule_tab <- by_rule[, .(fixed = fixed,
                        runs = .N,
                        diverged = sum(!is.finite(reserve)),
                        steps_mean = mean(steps),
                        steps_sd = sd(steps),
                        steps_min = min(steps),
                        steps_median = median(steps),
                        steps_max = max(steps),
                        true = true[1],
                        reserve_mean = mean(reserve, na.rm = TRUE),
                        bias_pct_mean = mean(bias_pct, na.rm = TRUE),
                        bias_pct_sd = sd(bias_pct, na.rm = TRUE),
                        abs_bias_pct_mean = mean(abs(bias_pct), na.rm = TRUE),
                        closer_than_cl = mean(abs(reserve - true) <
                                                abs(cl$reserve - true),
                                              na.rm = TRUE),
                        test_loss_mean = mean(test_loss_per_cell, na.rm = TRUE),
                        test_loss_sd = sd(test_loss_per_cell, na.rm = TRUE),
                        loss_out_mean = mean(loss_out, na.rm = TRUE),
                        loss_out_sd = sd(loss_out, na.rm = TRUE)),
                    keyby = .(scope, rule)]
cbind(rule_tab[, 1:5], round(rule_tab[, -(1:5)], 4))

fwrite(grid, file.path(tab_dir, "bccnn_grid_runs.csv"))
fwrite(seed_spread, file.path(tab_dir, "bccnn_grid_seed_spread.csv"))
fwrite(nag, file.path(tab_dir, "bccnn_grid_nagging.csv"))
fwrite(main_effects, file.path(tab_dir, "bccnn_grid_main_effects.csv"))
fwrite(rule_tab, file.path(tab_dir, "bccnn_grid_rules.csv"))
