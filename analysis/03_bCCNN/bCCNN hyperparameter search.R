source(here::here("analysis", "00_setup.R"))
tab_dir <- file.path(paths$tables, "03_bCCNN")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
library(keras3)

scale <- cfg$data$scale
train_cfg <- cfg$bccnn$training
tune_cfg <- cfg$bccnn$tuning
ro_cfg <- cfg$data$rolling_origin
final_fit <- train_cfg$final_fit

param <- list(hidden = cfg$bccnn$model$hidden,
              activation = cfg$bccnn$model$activation,
              dropout = cfg$bccnn$model$dropout,
              trainable = cfg$bccnn$model$trainable_embeddings,
              optimizer = train_cfg$optimizer,
              learning_rate = train_cfg$learning_rate,
              momentum = train_cfg$momentum,
              batch_size = train_cfg$batch_size,
              seed = cfg$seed)

sets <- readRDS(file.path(paths$interim, "triangles.rds"))
dat_upper <- sets$upper / scale
truth <- sets$test / scale
parts <- rolling_origin(dat_upper,
                        ro_cfg$test_periods,
                        ro_cfg$vali_periods,
                        ro_cfg$exclude)

score_set <- function(hp) {
  c(bccnn_tscv_score(parts,
                     hp,
                     param,
                     seeds = unlist(tune_cfg$seeds),
                     max_epochs = train_cfg$max_epochs,
                     final_fit = final_fit),
    list(final_fit = final_fit, info = run_info()))
}

bccnn_final <- function(p) {
  ro <- rolling_origin_fit(parts, truth, p, train_cfg$max_epochs, final_fit)
  epochs <- ro$final$best_epoch
  times <- ro$epoch_time
  seconds <- ro$time_fit
  if (final_fit == "refit") {
    nn <- bccnn_fit(ccodp_fit(dat_upper), epochs, p, track = list())
    mu <- nn$mu
    times <- rbind(times, epoch_time("final", "refit", nn$history))
    seconds <- seconds + nn$time[["fit"]]
  } else {
    mu <- ro$final$mu_path[[epochs + 1]]
  }
  list(scores = c(steps = epochs,
                  test_error = sum(ro$summary$test_loss_bCCNN, na.rm = TRUE) /
                    sum(ro$summary$n_test),
                  reserves = sum(lower_triangle(mu), na.rm = TRUE),
                  out_of_sample_loss = poisson_deviance(truth, mu),
                  seconds = seconds),
       epoch_time = epoch_ms(times))
}

search_file <- file.path(paths$processed, "bccnn_tuning_search.rds")
cache_dir <- file.path(paths$processed, "bccnn_tuning")
search_here <- claim_run(search_file)
if (!search_here && !file.exists(search_file)) quit(save = "no")
if (search_here) {
  t0 <- Sys.time()
  cached <- list.files(cache_dir, pattern = "\\.rds$", full.names = TRUE)
  stopifnot("saved sets of another final_fit" =
              sapply(cached, function(f) readRDS(f)$final_fit) == final_fit)
  tune_order <- unlist(tune_cfg$order)
  search <- tune_search(score_set,
                        candidates = tune_cfg$candidates,
                        method = tune_cfg$method,
                        start = param[tune_order],
                        order = tune_order,
                        cache_dir = cache_dir)
  final <- list("config.yml" = bccnn_final(param),
                "chosen" = bccnn_final(modifyList(param, search$best)))
  ccodp <- ccodp_fit(dat_upper)
  compare <- t(sapply(final, `[[`, "scores"))
  compare <- data.frame(model = rownames(compare), compare,
                        true_reserves = sum(truth, na.rm = TRUE),
                        CL_reserves = sum(ccodp$reserve_o),
                        CL_out_of_sample_loss =
                          poisson_deviance(truth, ccodp$mu),
                        units = scale)
  time_fit <- sapply(search$scored, function(x) {
    sum(x$runs$time_early_stop, x$runs$time_refit, na.rm = TRUE)
  })
  save_run(list(best = search$best,
                table = search$table,
                path = search$path,
                runs = tuning_runs(search),
                final_fit = final_fit,
                run_time = sapply(search$scored, `[[`, "run_time"),
                time_fit = time_fit,
                final = compare,
                final_epoch_time = lapply(final, `[[`, "epoch_time"),
                time = as.numeric(Sys.time() - t0, units = "secs"),
                info = run_info()),
           search_file)
}
search <- readRDS(search_file)
search$table
search$path
tuning_best(search)
search$final

fwrite(search$table, file.path(tab_dir, "bccnn_tuning_table.csv"))
if (!is.null(search$path)) {
  fwrite(search$path, file.path(tab_dir, "bccnn_tuning_path.csv"))
}
fwrite(search$runs, file.path(tab_dir, "bccnn_tuning_runs.csv"))
fwrite(tuning_best(search), file.path(tab_dir, "bccnn_tuning_best.csv"))
fwrite(search$final, file.path(tab_dir, "bccnn_tuning_final.csv"))
