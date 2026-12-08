source(here::here("analysis", "00_setup.R"))
library(keras3)

scale <- cfg$data$scale
train_cfg <- cfg$bccnn$training
stop_cfg <- cfg$bccnn$stopping
ro_cfg <- cfg$data$rolling_origin

runs <- bccnn_grid_runs(cfg$bccnn$grid, cfg$seed)
c("combinations" = length(runs) / cfg$bccnn$grid$seeds,
  "seeds" = cfg$bccnn$grid$seeds,
  "runs" = length(runs))

main_fit <- readRDS(file.path(paths$processed,
                              "bccnn_fit_rolling_origin_refit.rds"))
fixed <- fixed_steps(main_fit$best_epoch, stop_cfg$round)
c("lowest validation loss of bCCNN fit.R at step" = main_fit$best_epoch,
  "fixed steps" = fixed)

saved <- list.files(paths$processed,
                    pattern = "^bccnn_grid_fit_.*[.]rds$",
                    full.names = TRUE)
stopifnot("saved runs with another fixed number of steps" =
            length(saved) == 0 || identical(readRDS(saved[1])$fixed, fixed))

sets <- readRDS(file.path(paths$interim, "triangles.rds"))
dat_upper <- sets$upper / scale
truth <- sets$test / scale
parts <- rolling_origin(dat_upper,
                        ro_cfg$test_periods,
                        ro_cfg$vali_periods,
                        ro_cfg$exclude)

for (run_name in names(runs)) {
  run_file <- file.path(paths$processed,
                        paste0("bccnn_grid_fit_", run_name, ".rds"))
  if (!claim_run(run_file)) next
  param <- runs[[run_name]]
  t0 <- Sys.time()
  ro_fit <- rolling_origin_rules(parts,
                                 truth,
                                 param,
                                 stop_cfg,
                                 fixed,
                                 train_cfg$final_fit)
  run_time <- as.numeric(Sys.time() - t0, units = "secs")
  ro <- ro_fit$summary
  final <- ro[ro$partition == "final", ]
  steps <- setNames(final$steps, final$rule)
  first_seed <- param$seed == cfg$seed
  save_run(list(run = run_name,
                param = param,
                final_fit = train_cfg$final_fit,
                fixed = fixed,
                run_time = run_time,
                time_fit = ro_fit$time_fit,
                steps = steps,
                rolling_origin = ro,
                mu = ro_fit$mu,
                mu_test = ro_fit$mu_test,
                epoch_blocks = epoch_blocks(ro_fit$epoch_time, 100),
                history = if (first_seed) ro_fit$history,
                epoch_time = if (first_seed) epoch_ms(ro_fit$epoch_time),
                info = run_info()),
           run_file)
  cat(sprintf("%s %s: %.0f s, steps %s\n",
              format(Sys.time(), "%H:%M"),
              run_name,
              run_time,
              paste(names(steps), steps, collapse = ", ")))
}
